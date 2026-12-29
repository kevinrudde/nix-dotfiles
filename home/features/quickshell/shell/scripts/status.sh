#!/usr/bin/env bash
set -uo pipefail

# Reports what is carrying traffic, not how to draw it: the shell owns the
# icons, and which codepoint means "three bars of signal" is not something a
# shell script should have an opinion about.
network_json() {
  local line device type state connection signal tooltip

  line="$(nmcli -t -f DEVICE,TYPE,STATE,CONNECTION dev status 2>/dev/null | awk -F: '$3 == "connected" && ($2 == "wifi" || $2 == "ethernet") { print; exit }')"

  if [[ -z "$line" ]]; then
    jq -n '{type: "", signal: 0, tooltip: "Disconnected", connected: false}'
    return 0
  fi

  IFS=: read -r device type state connection <<< "$line"
  signal=0

  case "$type" in
    wifi)
      signal="$(nmcli -t -f IN-USE,SIGNAL dev wifi 2>/dev/null | awk -F: '$1 == "*" { print $2; exit }')"
      signal="${signal:-0}"
      tooltip="${connection:-$device} (${signal}%)"
      ;;
    *)
      tooltip="${device}: ${connection:-connected}"
      ;;
  esac

  jq -n --arg type "$type" --argjson signal "$signal" --arg tooltip "$tooltip" \
    '{type: $type, signal: $signal, tooltip: $tooltip, connected: true}'
}

vpn_json() {
  local mode="off" warp=false airvpn=false

  [[ -e "${XDG_CONFIG_HOME:-$HOME/.config}/sops-nix/secrets/airvpn.conf" ]] && airvpn=true

  if command -v warp-cli >/dev/null 2>&1; then
    warp=true
    warp-cli status 2>/dev/null | grep -qE 'Status update: Connect(ed|ing)' && mode=warp
  fi

  nmcli -t -f NAME connection show --active 2>/dev/null | grep -qx airvpn && mode=airvpn

  jq -n --arg mode "$mode" --argjson warp "$warp" --argjson airvpn "$airvpn" \
    '{mode: $mode, warp: $warp, airvpn: $airvpn}'
}

jq -n \
  --argjson network "$(network_json)" \
  --argjson vpn "$(vpn_json)" \
  '{
    network: $network,
    vpn: $vpn
  }'
