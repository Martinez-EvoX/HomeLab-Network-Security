#!/bin/bash
# snort-notify.sh
# Watches the pfSense/Snort log, filters for real IDS alerts, and pushes
# them to my phone via ntfy. Runs 24/7 as a systemd service.
#
# Flow: tail the log -> keep only lines with a real Snort rule signature
#       -> dedupe (same rule + source within COOLDOWN is ignored)
#       -> send a high-priority push via ntfy.

TOPIC="REPLACE_WITH_YOUR_SECRET_NTFY_TOPIC"    # keep the real topic OUT of the repo
COOLDOWN=120                                    # seconds before the same alert can notify again
declare -A LAST_SENT                            # remembers when each alert was last sent

while read -r line; do
    sid=$(echo "$line" | grep -oE '\[[0-9]+:[0-9]+:[0-9]+\]' | head -1)    # the rule signature
    src=$(echo "$line" | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -1)  # the source IP
    key=$(echo "${sid}_${src}" | tr -cd '[:alnum:]_')                       # unique id for this alert
    now=$(date +%s)
    last=${LAST_SENT[$key]:-0}
    if (( now - last >= COOLDOWN )); then
        LAST_SENT[$key]=$now
        msg=$(echo "$line" | sed -E 's/.*snort\[[0-9]+\]: //')              # strip the log prefix
        curl -s -H "Priority: high" -H "Title: Snort IDS Alert" -d "$msg" "ntfy.sh/$TOPIC" >/dev/null
    fi
done < <(tail -Fn0 /var/log/pfsense.log | grep --line-buffered -E 'snort.*\[[0-9]+:[0-9]+:[0-9]+\]')