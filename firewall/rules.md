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

![LAN-firewall-rules](image.png)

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

![trusted-firewall-rules](image-1.png)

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

### Step 2: Lock it down

| # | Action | Source | Destination | Port | Purpose |
|---|--------|--------|-------------|------|---------|
| 1 | Pass | DEVICES subnets | This Firewall | 53 | DNS through pfSense |
| 2 | Block | DEVICES subnets | This Firewall | Any | No access to the firewall itself |
| 3 | Block | DEVICES subnets | Private_Nets | Any | No access to any internal network |
| 4 | Pass | DEVICES subnets | Any | Any | Internet access |

The temporary allow-all rule was replaced with these. Rule 1 has to come first: devices use pfSense for DNS, and without it rule 2 would block lookups and nothing would load. Rule 2 covers every pfSense address, not just the DEVICES gateway, because "This Firewall" includes all of the firewall's interface IPs. A single block rule using the Private_Nets alias covers every internal network at once, including any VLANs added later, so a compromised family device can reach the internet but nothing inside the house.

![device-firewall-rules](image-1.png)

### Testing the DEVICES Rules

Tested from a phone on the DEVICES Wi-Fi:

| Test | Destination | Expected | Result |
|------|-------------|----------|--------|
| Internet | Public website | Allowed (rule 4) | Loads |
| Firewall GUI | 10.0.10.1:443 | Blocked (rule 2) | Blocked and logged |
| Other VLAN gateways | 10.0.5.1 / 10.0.0.1 | Blocked (rule 2) | Blocked and logged |
| Internal device | 10.0.0.6 (access point) | Blocked (rule 3) | Blocked and logged |

Blocked connections time out instead of being refused. pfSense's Block action silently drops packets, so a device on DEVICES gets no response confirming anything exists at those addresses.

![Blocked attempts in the firewall log](image.png)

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

**Mistakes**
![mistake(s) 1 the rules mixup](image.png) ---> Correctred, switched the rules so I can't get locked out


Next: [Snort IDS/IPS](snort.md)