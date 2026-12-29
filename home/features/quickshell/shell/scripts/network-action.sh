#!/usr/bin/env bash
set -euo pipefail

action="${1:-}"

airvpn_config="${XDG_CONFIG_HOME:-$HOME/.config}/sops-nix/secrets/airvpn.conf"

airvpn_down() {
  nmcli connection delete airvpn >/dev/null 2>&1 || true
}

# The profile only lives in /run, so the private key stays in sops and a
# rotated secret applies on the next switch.
airvpn_up() {
  nmcli connection import --temporary type wireguard file "$airvpn_config" &&
    nmcli connection modify --temporary airvpn \
      connection.autoconnect no ipv4.dns-search "~." ipv4.dns-priority -50 &&
    nmcli connection up airvpn
}

warp() {
  command -v warp-cli >/dev/null 2>&1 || return 0
  warp-cli "$1"
}

case "$action" in
  scan)
    nmcli dev wifi rescan
    ;;
  connect)
    ssid="${2:-}"
    connection="${3:-}"
    security="${4:-}"
    password="${5:-}"

    [[ -n "$ssid" ]] || exit 2

    if [[ -n "$connection" ]]; then
      nmcli connection up id "$connection"
    elif [[ -z "$security" ]]; then
      nmcli device wifi connect "$ssid"
    elif [[ -n "$password" ]]; then
      nmcli device wifi connect "$ssid" password "$password"
    else
      notify-send "Wi-Fi" "Password required for ${ssid}"
      exit 2
    fi
    ;;
  wifi-power)
    state="${2:-}"
    [[ "$state" == "on" || "$state" == "off" ]] || exit 2
    nmcli radio wifi "$state"
    ;;
  vpn)
    mode="${2:-}"
    [[ "$mode" == "off" || "$mode" == "warp" || "$mode" == "airvpn" ]] || exit 2

    airvpn_down

    case "$mode" in
      off) warp disconnect ;;
      warp) warp connect ;;
      airvpn)
        # WARP's policy route outranks WireGuard's, so both cannot be up.
        warp disconnect
        if ! airvpn_up; then
          airvpn_down
          notify-send "VPN" "AirVPN failed to connect"
          exit 1
        fi
        ;;
    esac
    ;;
  set-dns)
    connection="${2:-}"
    provider="${3:-}"
    custom="${4:-}"

    [[ -n "$connection" ]] || exit 2

    case "$provider" in
      dhcp)
        nmcli connection modify "$connection" \
          ipv4.ignore-auto-dns no ipv4.dns "" \
          ipv6.ignore-auto-dns no ipv6.dns ""
        ;;
      cloudflare)
        nmcli connection modify "$connection" \
          ipv4.ignore-auto-dns yes ipv4.dns "1.1.1.1 1.0.0.1" \
          ipv6.ignore-auto-dns yes ipv6.dns "2606:4700:4700::1111 2606:4700:4700::1001"
        ;;
      google)
        nmcli connection modify "$connection" \
          ipv4.ignore-auto-dns yes ipv4.dns "8.8.8.8 8.8.4.4" \
          ipv6.ignore-auto-dns yes ipv6.dns "2001:4860:4860::8888 2001:4860:4860::8844"
        ;;
      custom)
        [[ -n "$custom" ]] || exit 2
        nmcli connection modify "$connection" \
          ipv4.ignore-auto-dns yes ipv4.dns "$custom" \
          ipv6.ignore-auto-dns yes ipv6.dns ""
        ;;
      *)
        exit 2
        ;;
    esac

    # ipv4.dns only takes effect on the running connection after a
    # reactivation — a brief link blip, the same tradeoff a forced Wi-Fi band
    # would have.
    nmcli connection up "$connection"
    ;;
  *)
    exit 2
    ;;
esac
