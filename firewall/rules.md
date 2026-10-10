

# Firewall Rules

pfSense controls what each VLAN is allowed to reach. Every new VLAN interface blocks all traffic by default, so nothing gets through until I add a rule allowing it. This page documents the rules for each VLAN and the reasoning behind them.

## How pfSense Evaluates Rules

Rules are checked **top to bottom**, and the **first match wins**. Once traffic matches a rule, pfSense stops checking. This means block rules for internal networks must sit **above** the general "allow internet" rule, or they'll never be reached.

## DEVICES (VLAN 10)

### Step 1: Temporary allow-all (testing)

| Action | Source | Destination | Description |
|--------|--------|-------------|-------------|
| Pass | DEVICES subnets | Any | Allow DEVICES outbound (temp) |

After creating VLAN 10, devices received an IP address from DHCP but had no internet access, because new interfaces block everything by default. I added a temporary rule allowing all traffic from the DEVICES subnet so I could confirm the VLAN worked end to end: DHCP lease, gateway, DNS, and internet.

This rule is intentionally too permissive. It also lets DEVICES reach my other VLANs, which defeats the purpose of segmentation. It was only used for testing.

![vlan-firewall-rules](image-3.png)

### Step 2: Lock it down

<!-- Block rules added above the allow rule: DEVICES → TRUSTED, DEVICES → CAMERAS -->

## LAN (Main Network)

| # | Action | Source | Destination | Port | Purpose |
|---|--------|--------|-------------|------|---------|
| 1 | Pass | LAN subnets | Any | CF_Alt_Ports | Discord/Cloudflare fallback ports |
| 2 | Pass | Trusted_Admins | This Firewall | 443 | Admin access to the web GUI |
| 3 | Block | LAN subnets | This Firewall | 80–443 | Everyone else blocked from the web GUI |
| 4 | Pass | LAN subnets | This Firewall | 53 | DNS through pfSense |
| 5 | Pass | LAN subnets | Any | Web_Ports | Web browsing |
| 6 | Pass | LAN subnets | Any | 1024–65535 (UDP) | Voice chat, gaming |
| 7 | Block | LAN subnets | Any | Any | Default deny (logged) |

Instead of allowing all outbound traffic, the LAN uses **egress filtering**: only the traffic devices actually need is allowed out, and everything else hits a logged default-deny rule at the bottom. If a device is compromised, this limits what it can connect to, and the logs show what it tried to reach.

Management access is restricted with the **Trusted_Admins** alias. Only devices in that alias can reach the pfSense web GUI. Rule 3 blocks everyone else, and because rules are evaluated top to bottom, the admin allow rule must sit above it.

![LAN firewall rules](images/rules-lan.png)