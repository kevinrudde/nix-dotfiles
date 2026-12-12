set -l hub 100.108.173.118
set -l folder wow-wtf
set -l timeout 300
set -l st_config ~/.local/state/wow-syncthing/config.xml
set -l api http://127.0.0.1:8384/rest

if pgrep -f 'Wow(Classic)?\.exe' >/dev/null
    echo "WoW is running. Quit it first so SavedVariables are written." >&2
    return 1
end

wow-addons-lock export; or echo "Addon list export failed, continuing." >&2

set -l previous (tailscale switch --list | string match -r --groups-only '^(\S+)\s.*\*$')
if test -z "$previous"
    echo "Cannot determine the active tailscale account." >&2
    return 1
end

set -l previous_state (tailscale status --json | jq -r .BackendState)

set -l synced 0
set -l changes
if tailscale switch $homelab_tailnet
    # A switch keeps the target profile's state, and a profile left stopped
    # stays stopped, so bring the tunnel up explicitly.
    if test (tailscale status --json | jq -r .BackendState) != Running
        timeout 30 tailscale up
    end

    set -l reachable 0
    for i in (seq 30)
        if timeout 2 bash -c "echo > /dev/tcp/$hub/22000" 2>/dev/null
            set reachable 1
            break
        end
        sleep 1
    end

    if test $reachable -eq 1
        systemctl --user start wow-syncthing.service
        for i in (seq 30)
            grep -qs '<apikey>' $st_config; and break
            sleep 1
        end
        set -l api_key (string match -r --groups-only '<apikey>(.*)</apikey>' < $st_config)

        echo "Syncing $folder ..."
        set -l deadline (math (date +%s) + $timeout)
        while test (date +%s) -lt $deadline
            set -l db (curl -fsS -H "X-API-Key: $api_key" "$api/db/status?folder=$folder" 2>/dev/null)
            set -l completion (curl -fsS -H "X-API-Key: $api_key" "$api/db/completion?folder=$folder" 2>/dev/null)
            if test -n "$db" -a -n "$completion"
                set -l state (echo $db | jq -r .state)
                set -l need (echo $db | jq -r .needTotalItems)
                set -l remote (echo $completion | jq -r .completion)
                if test "$state" = idle -a "$need" = 0 -a "$remote" = 100
                    set synced 1
                    break
                end
            end
            sleep 3
        end
        # The service starts fresh on every run, so its event buffers hold
        # exactly this run. An `events=` filter would create a new, empty
        # subscription per request, so filter with jq instead. Local changes
        # are on their own endpoint.
        set -l received (curl -fsS -H "X-API-Key: $api_key" "$api/events?since=0&timeout=1" 2>/dev/null | jq -r '
            .[] | select(.type == "ItemFinished" and .data.type == "file" and .data.error == null)
                | "  received  \(.data.action)  \(.data.item)"')
        set -l sent (curl -fsS -H "X-API-Key: $api_key" "$api/events/disk?since=0&timeout=1" 2>/dev/null | jq -r '
            .[] | select(.type == "LocalChangeDetected" and .data.type == "file")
                | "  sent      \(.data.action)  \(.data.path)"')
        set changes $received $sent
        systemctl --user stop wow-syncthing.service
    else
        echo "Hub $hub:22000 not reachable on $homelab_tailnet." >&2
    end

    tailscale switch $previous
    # Leave the previous profile as it was: up if it was up, down if it was down.
    set -l now (tailscale status --json | jq -r .BackendState)
    if test "$previous_state" = Running -a "$now" != Running
        timeout 30 tailscale up
    else if test "$previous_state" != Running -a "$now" = Running
        tailscale down
    end
end

if test $synced -ne 1
    echo "Sync did not finish. Check Syncthing manually." >&2
    return 1
end
echo "In sync."
if test (count $changes) -gt 0
    printf '%s\n' $changes
else
    echo "No file changes."
end
wow-addons-lock diff
