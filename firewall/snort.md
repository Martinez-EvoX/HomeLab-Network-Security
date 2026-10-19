# Snort IDS/IPS

Snort is an intrusion detection system: it inspects traffic passing through pfSense and compares it against thousands of signatures for known attacks, malware, and suspicious behavior. When traffic matches a rule, Snort logs an alert, and if blocking is enabled, it can block the offending IP.

The firewall rules decide **who can talk to whom**. Snort watches **what they're actually saying**.

## Installation

1. **System → Package Manager → Available Packages**, search `snort`, click **Install**.
2. After install, Snort appears under **Services → Snort**.

## Getting an Oinkcode

Snort's official rules require a free account. The account gives you an **Oinkcode**, a personal key pfSense uses to download rules.

1. Create an account at snort.org.
2. Sign in, go to your account page, and copy the **Oinkcode**.
3. In pfSense: **Services → Snort → Global Settings**, paste it into the Oinkcode field.

The Oinkcode is a credential tied to my account, so it never goes in this repo or in screenshots.

## Rule Sets: Free vs. Paid

| Rule set | Cost | What you get |
|---|---|---|
| **Snort Community** | Free, no account | Small, community-maintained rule set |
| **Snort Registered (VRT)** | Free with an Oinkcode | Cisco Talos rules, released about 30 days after paying subscribers get them |
| **Snort Subscriber** | Paid | Same Talos rules with no delay, so new threats are covered right away |
| **ET Open (Emerging Threats)** | Free | Large community rule set, strong on malware, DNS, and policy rules |
| **ET Pro** | Paid | Expanded commercial version of ET |

**What I chose:** a **Snort Personal Subscription** (about $30/year), plus [ET Open, if enabled]. The free Registered rules arrive about 30 days after subscribers get them, and new threats are most dangerous in those first weeks. For the price, getting Cisco Talos rules on release day was worth it. The personal subscription is licensed for home, non-commercial use, which fits a home lab.

## Configuration

### Global Settings
| Setting | Value | Why |
|---|---|---|
| Rule sets enabled | [fill in] | |
| Update interval | [e.g., 12 hours] | Rules are only useful if they're current |
| Remove blocked hosts after | [fill in, or N/A] | Prevents permanent blocks from a false positive |

![snort-global-settings](snort-global-settings.png)

### Interfaces
Snort runs on **LAN** and **CAMERAS**.
- **LAN** is the physical parent interface that carries the VLAN trunk, so Snort on LAN also sees tagged traffic from TRUSTED and DEVICES. That's why alerts from DEVICES hosts (10.0.10.x) show up under the LAN interface.
- **CAMERAS** gets its own instance because IoT cameras are the most likely devices to be compromised.

![snort-interfaces](snort-interfaces.png)

| Setting | Value |
|---|---|
| Mode | [IDS (alert only) / IPS (block)] |
| Block offenders | [On / Off] |
| IPS policy | [Connectivity / Balanced / Security] |
| Categories enabled | [fill in] |

**IDS vs. IPS:** In IDS mode, Snort only alerts, so nothing breaks if a rule misfires. In IPS (blocking) mode, it can stop an attack automatically, but a false positive can also block a legitimate device. I started in [IDS] mode to learn what normal traffic looks like before turning on blocking.

## What Snort Caught

| Date | Source | Alert | Investigation | Verdict |
|---|---|---|---|---|
| Oct 15 | 10.0.10.21 (DEVICES) | ET POLICY External IP Lookup (ipapi.co) | A device asked a public service for its own external IP, which is common for apps, games, and VPN clients | Likely benign. Device not yet identified. |
| Oct 15 | 10.0.10.21 (DEVICES) | ET DNS Query for .cc TLD (many hits) | DNS lookups for a .cc domain. Cheap TLDs are popular with malware, which is why the rule exists, but many legitimate services use them too. | Pending. The original alert log was cleared by a package reinstall before I recorded the exact domain. |
| Oct 18 | 10.0.5.11 (TRUSTED) | ET POLICY External IP Lookup (ipapi.co), SID 1:2024527 | Deliberate test: I ran `nslookup ipapi.co` to confirm Snort was inspecting traffic | Expected. Verification test. |

![snort-alert-verification](snort-alert-verification.png)

### How I Investigate an Alert
1. **Identify the device:** match the source IP to the DHCP static mappings.
2. **Find the exact domain or destination:** open the alert details in Services → Snort → Alerts.
3. **Look it up:** is the domain tied to a known app, or flagged by threat intel?
4. **Decide:** if it's benign, add a **suppress** entry so it stops cluttering the alerts. If it's suspicious, isolate the device and dig deeper.

### Rule Selection
- **IPS Policy: Balanced** (Snort Subscriber rules). Good coverage of current threats with few false positives, which suits a home network better than the stricter Security policy.
- **ET Open categories** enabled for areas the policy doesn't cover well: attack responses, DNS, exploits, compromised hosts, known-bad IP lists (CI Army, DShield, Spamhaus DROP), and current events.
- **Feodo Tracker Botnet C2 IP rules**: alerts on connections to known botnet command-and-control servers.
- **Automatic flowbit resolution** on, so rules that depend on other rules are enabled automatically.

![snort-categories](snort-categories.png)
The Snort Subscriber categories are greyed out because the IPS Policy selects those rules automatically. Only the ET Open categories are chosen by hand.

## Maintenance

**Rule updates restart Snort.** During an update and package reinstall, both instances stopped for about 90 seconds. Because Snort runs in IDS mode (not inline), traffic kept flowing, but it wasn't being inspected during that gap. To handle that:
- Rule updates are scheduled for overnight hours.
- After any update, I confirm both instances (LAN and CAMERAS) show as running.
- [Service Watchdog monitors Snort and restarts it automatically if it stops.]
- Update every 12 hours at an off-peak time, and Snort's start/stop events are logged, so any monitoring gap during an update is recorded with exact timestamps.

![snort-updates](snort-updates.png)

## Problems & Fixes

**Package update cleared the alert log**
Updating Snort to 4.1.10 reinstalled the package, which started a fresh alert log. The Oct 15 alert details, including the exact .cc domain, were lost before I'd investigated them. Lesson: download or screenshot alert details as soon as something looks worth investigating, using the Download button on the Alerts tab.

**Monitoring gap during updates**
Both Snort instances stopped for about 90 seconds during the reinstall. Because Snort runs in IDS mode, traffic kept flowing, but it wasn't inspected. I moved rule updates to off-peak hours, turned on start/stop logging, and now confirm both instances are running after every update.

**IDS test site no longer exists**
The commonly recommended test page (testmynids.org) returned NXDOMAIN. I confirmed my own DNS was healthy by resolving another domain, then reproduced a real alert instead (see Verification).

