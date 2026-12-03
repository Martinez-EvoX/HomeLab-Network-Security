# Monitoring — IDS Alert Pipeline

## Why This Exists

By this point I had the firewall locked down, VLANs segmented, rules in place, and Snort running as an IDS. That got me **detection**, but it exposed the next problem: **a detection nobody sees is useless.** Snort was flagging things, but the alerts just sat in a log until I remembered to go look. And realistically, one person can't sit and watch logs all day.

So this is the natural next step after the firewall and Snort setup: taking the detection I already had and making it **come to me automatically.** The goal was simple, when Snort catches something, my phone should buzz, so I find out the moment it happens instead of hours later.

This is my first hands-on build of this kind. I'm new to it, so I made plenty of mistakes along the way, and the **Problems & Fixes** section below is the honest record of that. Working out *why* each thing broke was most of the learning.

## How It Works

The chain, start to finish:
Snort (on pfSense) detects a threat
→ writes the alert to pfSense’s system log
→ pfSense ships its logs over the network (syslog)
→ a dedicated logging container receives them (rsyslog)
→ a watcher script spots the real alerts
→ sends a push notification (ntfy)
→ my phone buzzes
![Snort alert delivered to my phone — note it's a single notification](ntfy-alert.png)


| Component | Role |
|---|---|
| **Snort** (pfSense) | Detects suspicious traffic |
| **Remote syslog** | Ships the alerts off the firewall |
| **Logging container** (Debian LXC, 10.0.0.4) | Receives and stores the logs |
| **Watcher script** (systemd service) | Filters for real alerts, pushes them |
| **ntfy** | Delivers the push to my phone |

## Design Decision: Why a Separate Box

The collector and notifier run on their own lightweight container, **not** on pfSense. Three reasons:

- **Separation of duties** — a firewall should stay a firewall. I don't bolt extra services onto the one box my whole network depends on.
- **Fault isolation** — if the logging box crashes, my internet and firewall keep running.
- **Smaller attack surface** — fewer services on pfSense means fewer ways in.

## The Build

**The logging container** — an unprivileged Debian 12 LXC on Proxmox: 1 core, 512 MB RAM, 10 GB disk, static IP 10.0.0.4 on the LAN, DNS pointed at pfSense. Unprivileged so that if it were ever compromised, a breakout lands on the host as a powerless user, not as root.

**Receiving logs (rsyslog)** — configured to listen on UDP port 514 and route everything coming from pfSense into its own file (`/var/log/pfsense.log`), kept separate from the container's own logs.

**Sending logs from pfSense** — enabled remote logging to `10.0.0.4:514`, forwarding **System Events** and **General Authentication Events**, then turned on "Send Alerts to System Log" for Snort on both the LAN and CAMERAS interfaces.

**The push (ntfy)** — using ntfy to deliver notifications to a phone app, over a long random secret topic, sent at high priority so alerts cut through.

**The watcher (systemd service)** — a script that continuously watches the log, filters for genuine alerts, and fires the notification. Running it as a systemd service means it starts on boot, runs 24/7, and restarts itself if it ever crashes.

The full script is in [`snort-notify.sh`](snort-notify.sh) and the systemd unit in [`snort-notify.service`](snort-notify.service). 
![snort-notify running 24/7 as a systemd service](service-status.png)

## Tuning — Cutting the Noise

An alert system you mute is worthless, so getting the signal-to-noise right was half the work:

- **Signature filtering** — the watcher only forwards lines carrying a real Snort rule signature (`[gid:sid:rev]`), so the engine's startup chatter never reaches my phone.
- **Deduplication** — it remembers each alert (by rule + source IP) and stays quiet if the same one fires again within a cooldown window, so a single event doesn't buzz me four times.

## Problems & Fixes

### Snort couldn't "see" my test
- **Problem:** I ran a test lookup that should have tripped a rule, but Snort never caught it.
- **Cause:** I ran it from pfSense's own shell, so the traffic went to loopback (127.0.0.1) and never crossed the LAN interface Snort watches.
- **Fix:** I triggered it from a real client on the LAN instead. **Lesson: an IDS only sees traffic that crosses the interface it's monitoring.**

### Alerts were detected but never shipped
- **Problem:** Snort was logging alerts, but they weren't reaching my logging box.
- **Cause:** Snort tags its alerts with the "authentication" syslog facility, but I'd only told pfSense to forward "System Events."
- **Fix:** Added "General Authentication Events" to the remote logging config so the alerts were actually included.

### A Snort restart flooded my phone
- **Problem:** Restarting Snort buzzed my phone 30+ times in seconds and genuinely made me think I was under attack.
- **Cause:** My filter matched any line containing "snort," including all of Snort's boot-up status messages.
- **Fix:** Tightened the filter to require a real rule signature, so startup noise is ignored.

### One lookup, four notifications
- **Problem:** A single DNS lookup produced four near-identical alerts (the IPv4 and IPv6 queries).
- **Fix:** Added deduplication with a cooldown, keyed on rule + source IP.

### The dedup script silently did nothing
- **Problem:** After adding deduplication, alerts stopped coming through entirely, even though Snort was detecting and the service was running.
- **Cause:** The script's "memory" lived inside a subshell created by a pipe, so it got mangled and the send step never ran.
- **Fix:** Restructured it so the loop runs in the main shell, where the memory persists.

## Future Improvements

- **Escalation ladder** — push notifications for normal alerts, reserve an actual phone call for a small set of critical, high-confidence signatures.
- **Self-host ntfy** — run my own ntfy server so alerts don't pass through a public service.
- **Add investigation capability** — stand up Security Onion (Suricata + Zeek + full packet capture + SIEM) so I can reconstruct *how* an attack happened, not just know that one fired.
- **Rule tuning** — decide which Snort rules are worth alerting on versus just logging.