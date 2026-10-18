# Firewall Rules

pfSense controls what each VLAN is allowed to reach. Every new VLAN interface blocks all traffic by default, so nothing gets through until I add a rule allowing it. This page documents the rules for each VLAN and the reasoning behind them.

## How pfSense Evaluates Rules

Rules apply to traffic as it **enters** an interface, so each VLAN has its own rule list. They're checked **top to bottom**, and the **first match wins**. Once traffic matches a rule, pfSense stops checking. This means block rules for internal networks must sit **above** the general "allow internet" rule, or they'll never be reached.

My general pattern for each interface:
1. Allow the specific things that are needed (DNS, admin access)
2. Block what should never happen (access to the firewall, access to other VLANs)
3. Allow general internet access
4. Everything else falls to the default deny

## Aliases

Aliases are named lists of IPs or ports. Rules point to the alias, so when something changes I update one list instead of several rules.

| Alias | Contents | Used for |
|-------|----------|----------|
| Trusted_Admins | 10.0.5.10, 10.0.5.11 | The only devices allowed to manage pfSense |
| Private_Nets | 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 | All private (RFC 1918) ranges, used to block access to internal networks |

## LAN (VLAN 1)

LAN is the original network and now holds only infrastructure: the switch, access point, and Proxmox management. Instead of allowing everything out, LAN uses **egress filtering**: only known ports are allowed out, and everything else is blocked and logged.

| # | Action | Source | Destination | Port | Purpose |
|---|--------|--------|-------------|------|---------|
| 1 | Pass | LAN subnets | Any | CF_Alt_Ports | Discord/Cloudflare fallback ports |
| 2 | Block | LAN subnets | This Firewall | 80-443 | No web GUI access from LAN |
| 3 | Pass | LAN subnets | This Firewall | 53 | DNS through pfSense |
| 4 | Pass | LAN subnets | Any | Web_Ports | Web browsing |
| 5 | Pass | LAN subnets | Any | UDP 1024-65535 | Voice and gaming traffic |
| 6 | Pass | LAN subnets | Any | UDP 123 | Time sync (NTP) for the access point |
| 7 | Pass | LAN subnets | Any | ICMP echo | Access point connectivity check |
| 8 | Block | LAN subnets | Any | Any | Default deny (logged) |

LAN used to have a rule letting my main PC reach the web GUI. After the main PC moved to TRUSTED, I disabled that rule and removed its LAN address from Trusted_Admins, so admin access now comes **only** from TRUSTED.

![firewall-LAN-rules](firewall-LAN-rules.png)

## TRUSTED (VLAN 5)

| # | Action | Source | Destination | Port | Purpose |
|---|--------|--------|-------------|------|---------|
| 1 | Pass | Trusted_Admins | This Firewall | 443 | Admin access to the web GUI |
| 2 | Block | TRUSTED subnets | This Firewall | 80-443 | Non-admin devices blocked from the web GUI |
| 3 | Pass | TRUSTED subnets | This Firewall | 53 | DNS through pfSense |
| 4 | Pass | TRUSTED subnets | Any | Any | Full outbound access for lab management |

TRUSTED is my admin network, so it has broader access than any other VLAN: it can reach the switch, Proxmox, and the access point for management. Even here, only devices in the Trusted_Admins alias can reach the pfSense web GUI.

Rule 4 allows any destination, which technically includes the firewall. Because pfSense stops at the first match, a non-admin device trying to reach the GUI hits rule 2 first and is blocked before rule 4 is evaluated.

TRUSTED is wired-only. There's no Wi-Fi network for it, and admin work is done with Wi-Fi turned off so the admin laptop is never on two networks at once.

![firewall-trusted-rules](firewall-trusted-rules.png)

### Testing the Admin Rule

| Test | ThinkPad IP | Result |
|------|-------------|--------|
| Before static mapping | 10.0.5.100 | GUI blocked (not in Trusted_Admins) |
| After static mapping | 10.0.5.10 | GUI loads (matches rule 1) |

This confirms the alias controls admin access, not just which network a device is on.

## DEVICES (VLAN 10)

### Step 1: Temporary allow-all (testing)

| Action | Source | Destination | Description |
|--------|--------|-------------|-------------|
| Pass | DEVICES subnets | Any | Allow DEVICES outbound (temp) |

After creating VLAN 10, devices received an IP address from DHCP but had no internet access, because new interfaces block everything by default. I added a temporary rule allowing all traffic from the DEVICES subnet so I could confirm the VLAN worked end to end: DHCP lease, gateway, DNS, and internet.

This rule is intentionally too permissive. It also lets DEVICES reach other VLANs, which will defeats the purpose of segmentation. It was only used for testing.

![firewall-vlan-rules](firewall-vlan-rules.png)

### Step 2: Lock it down

| # | Action | Source | Destination | Port | Purpose |
|---|--------|--------|-------------|------|---------|
| 1 | Pass | DEVICES subnets | This Firewall | 53 | DNS through pfSense |
| 2 | Block | DEVICES subnets | This Firewall | Any | No access to the firewall itself |
| 3 | Block | DEVICES subnets | Private_Nets | Any | No access to any internal network |
| 4 | Pass | DEVICES subnets | Any | Any | Internet access |

The temporary allow-all rule was replaced with these. Rule 1 has to come first: devices use pfSense for DNS, and without it rule 2 would block lookups and nothing would load. Rule 2 covers every pfSense address, not just the DEVICES gateway, because "This Firewall" includes all of the firewall's interface IPs. A single block rule using the Private_Nets alias covers every internal network at once, including any VLANs added later, so a compromised family device can reach the internet but nothing inside the house.

![firewall-device-rules](firewall-device-rules.png)

### Testing the DEVICES Rules

Tested from a phone on the DEVICES Wi-Fi:

| Test | Destination | Expected | Result |
|------|-------------|----------|--------|
| Internet | Public website | Allowed (rule 4) | Loads |
| Firewall GUI | 10.0.10.1:443 | Blocked (rule 2) | Blocked and logged |
| Other VLAN gateways | 10.0.5.1 / 10.0.0.1 | Blocked (rule 2) | Blocked and logged |
| Internal device | 10.0.0.6 (access point) | Blocked (rule 3) | Blocked and logged |

Blocked connections time out instead of being refused. pfSense's Block action silently drops packets, so a device on DEVICES gets no response confirming anything exists at those addresses.

![firewall-blocked-attempts-logs](firewall-blocked-attempts-logs.png)

## CAMERAS (VLAN 20)

The camera hub (10.0.20.5) is the least trusted device on the network, so it gets the tightest rules: it can use pfSense for DNS and time, and reach the internet, but it can't touch the firewall or any other VLAN.

| # | Action | Protocol | Source | Destination | Port | Purpose |
|---|---|---|---|---|---|---|
| 1 | Pass | TCP/UDP | CAMERAS subnets | This Firewall | 53 | DNS |
| 2 | Pass | UDP | CAMERAS subnets | This Firewall | 123 | NTP (correct timestamps on recordings) |
| 3 | Block (logged) | Any | CAMERAS subnets | This Firewall | Any | No access to pfSense |
| 4 | Block (logged) | Any | CAMERAS subnets | Private_Nets | Any | No access to other VLANs |
| 5 | Pass | Any | CAMERAS subnets | Any | Any | Internet (vendor cloud for push alerts) |

**Why internet access stays on:** The cameras exist to alert me when someone approaches the house. The vendor's push notifications go through its cloud, so fully blocking the internet would kill the alerts. I accepted that trade-off and focused on the bigger risk: a compromised camera reaching my other devices. Rules 3–4 prevent that.

**Hardening on the hub itself:** I disabled unused services (RTMP, HTTP, HTTPS, RTSP), leaving only port 9000 for app access. UPnP is disabled on pfSense, so no device can open inbound ports on its own.

![firewall-cameras-rules](firewall-cameras-rules.png)  

## Problems & Fixes

**Block rule placed above the admin allow rule**
- Symptom: My admin device couldn't reach the GUI after I created the TRUSTED rules.
- Cause: The block rule sat above the allow rule, so it matched first.
- Fix: Moved the Trusted_Admins allow rule to the top.
- Lesson: First match wins. Specific allow rules go above broader block rules.

**Wrong source on the admin rule**
- Cause: I used "TRUSTED address" as the source, which is the firewall's own IP on that interface, not the devices on the network.
- Fix: Changed the source to the Trusted_Admins alias.
- Lesson: "address" is the firewall's own IP; "subnets" is the whole network.

**Private_Nets alias didn't exist yet**
- Symptom: Couldn't select Private_Nets when building DEVICES rule 3.
- Fix: Created it under Firewall → Aliases → IP with the three RFC 1918 ranges.

**NTP and ping rules added below the default deny**
- Symptom: The access point kept getting blocked on UDP 123 and ICMP even after I added rules for them. Both rules showed 0 states.
- Cause: New rules are added at the bottom, below the default deny, so they never matched.
- Fix: Moved both rules above the default deny.
- Lesson: Check rule order every time a rule is added.

## Firewall Rules for WireGuard

WireGuard needs two rules: one on WAN to let the encrypted packets in, and one on the WireGuard interface to decide what a connected peer can reach once it's inside.

### Rule 1: WAN (Let the Tunnel In)

**Firewall → Rules → WAN → Add**

| Field | Value |
|---|---|
| Action | Pass |
| Protocol | UDP |
| Source | Any |
| Destination | WAN address |
| Destination Port | 51820 |
| Log | Enabled |
| Description | WireGuard remote access |

The source has to be "Any" because my phone's IP changes every time it moves between cell towers. That's still safe: WireGuard silently drops any packet that isn't signed by a known peer key, so scanners hitting 51820 get no response. To them the port looks closed.

![firewall-WAN-rule](firewall-WAN-rule.png)

### Rule 2: WireGuard Interface (What the Phone Can Reach)

**Firewall → Rules → WireGuard → Add**

| Field | Value |
|---|---|
| Action | Pass |
| Protocol | Any |
| Source | 10.0.99.2 (Admin-Phone) |
| Destination | Any |
| Description | Admin-Phone full access (TEMP) |

This rule is intentionally wide open. I'm following the same "test first, then lock down" approach I used for the DEVICES VLAN, so I could confirm the tunnel itself works before narrowing what the phone is allowed to reach.

![firewall-wireguard-rule](firewall-wireguard-rule.png)

## WireGuard (Remote Access Peers)

Each VPN device gets only what it needs. I split peers into two groups using aliases: **who** is connecting (source) and **where** they're allowed to go (destination).

### Aliases

| Alias | Type | Members | Purpose |
|---|---|---|---|
| VPN_Admins | Host | 10.0.99.3 (ThinkPad) | Devices allowed to manage the network |
| VPN_Viewers | Host | 10.0.99.2 (phone) | Devices that can only view cameras |
| Camera_Hosts | Host | 10.0.20.5 (camera hub) | Camera destination |
| Mgmt_Hosts | Host | Switch, Proxmox, UniFi controller | Management destinations |
| Mgmt_Ports | Port | 22, 8006, 8443 | SSH, Proxmox, UniFi |

### Rules

| # | Action | Protocol | Source | Destination | Port | Purpose |
|---|---|---|---|---|---|---|
| 1 | Pass | TCP/UDP | 10.0.99.0/24 | This Firewall | 53 | DNS for all VPN peers |
| 2 | Pass | Any | 10.0.99.0/24 | Camera_Hosts | Any | Cameras for all VPN peers |
| 3 | Pass | TCP | VPN_Admins | This Firewall | 443 | pfSense admin |
| 4 | Pass (logged) | TCP | VPN_Admins | Mgmt_Hosts | Mgmt_Ports | Switch, Proxmox, UniFi admin |
| 5 | Block (logged) | Any | Any | Any | Any | Everything else |

Rule 1 is required. The VPN tells devices to use pfSense for DNS, so without it they lose internet the moment the tunnel connects.

The original "full access (TEMP)" rule was disabled after testing and then deleted. It was only there to confirm the tunnel worked before I locked it down.

## Testing

I turned off Wi-Fi so the phone was only on cellular (5G) and outside my network, then turned the tunnel on. Testing on home Wi-Fi would prove nothing, because the phone is already inside the network.

| Test | Result |
|---|---|
| WAN firewall log | Green pass entry from my cellular IP → WAN:51820 (UDP), matched by "WireGuard remote access" |
| Phone: Latest handshake | A few seconds ago ✅ |
| Phone: Transfer | rx ~10.9 KiB / tx ~10.2 KiB, so traffic is flowing both ways ✅ |
| Browse to `https://10.0.99.1` | pfSense login page loaded over 5G ✅ |

The firewall log also showed why this is safer than a port forward. In the same minute my tunnel connected, the default deny rule dropped scans from multiple internet hosts against Telnet (23), 8081, and random high ports. 51820 was the only port that passed, and only my phone's key could use it.

![firewall-WAN-log](firewall-WAN-log.png)

![wireguard-handshake](wireguard-handshake.png)

> **Update:** After testing, this rule was disabled and replaced with role-based least-privilege rules. See [Locking It Down](wireguard.md#locking-it-down-least-privilege).

### Problems & Fixes (Testing)

**pfSense didn't load in the DuckDuckGo browser**
With a working handshake, the pfSense page still wouldn't load. The handshake and transfer counters proved the tunnel was fine, so the problem was the app, not the network. The DuckDuckGo browser is strict with private IPs and self-signed certificates. The same address loaded in a standard browser.
Note: DuckDuckGo's App Tracking Protection runs as an Android VPN, and Android only allows one VPN at a time. If it's on, it will knock WireGuard off.

**Lesson:** Check each layer in order. A logged WAN pass means the packet arrived. A handshake means the keys match. Transfer in both directions means routing works. Only after all three pass is it time to blame the application.

### Verification (Firewall Logs)

I confirmed the roles with real traffic from cellular, using the log filtered to the tunnel interface:

| Source | Destination | Rule | Result |
|---|---|---|---|
| 10.0.99.3 (ThinkPad) | 10.0.0.5:8443 (UniFi) | VPN → management | ✅ Allowed and logged |
| 10.0.99.2 (phone) | 10.0.99.1:443 (pfSense) | Block all other VPN traffic | ❌ Blocked |
| 10.0.99.2 (phone) | 10.0.0.3:8006 (Proxmox) | Block all other VPN traffic | ❌ Blocked |

The phone's blocked attempts repeat every second because a Block rule drops packets silently. The phone never gets a rejection, so it keeps retrying until it times out.

![firewall-log-wireguard-allowed](firewall-log-wireguard-allowed.png)
![firewall-log-wireguard-blocked](firewall-log-wireguard-blocked.png)

### Investigating Unexpected Traffic

After isolating the camera VLAN, the logs showed the camera hub sending UDP to my own public IP, blocked by "Block access to firewall". It wasn't an attack. The vendor's cloud was trying to set up a direct P2P connection to my phone, which was on home Wi-Fi behind the same public IP (a NAT hairpin). pfSense treats its WAN address as part of "This Firewall", so the rule dropped it, and the app fell back to the vendor's relay. I left it blocked.

**Mistakes**
Fix: I reordered the rules so the admin allow rule sits above the block rule, which keeps me from locking myself out of the web GUI.


Next: [Snort IDS/IPS](snort.md)