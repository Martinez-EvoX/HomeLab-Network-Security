

# Firewall Rules

pfSense controls what each VLAN is allowed to reach. Every new VLAN interface blocks all traffic by default, so nothing gets through until I add a rule allowing it. This page documents the rules for each VLAN and the reasoning behind them.

## How pfSense Evaluates Rules

Rules are checked **top to bottom**, and the **first match wins**. Once traffic matches a rule, pfSense stops checking. This means block rules for internal networks must sit **above** the general "allow internet" rule, or they'll never be reached.

## TRUSTED (VLAN 5)

| # | Action | Source | Destination | Port | Purpose |
|---|--------|--------|-------------|------|---------|
| 1 | Pass | Trusted_Admins | This Firewall | 443 | Admin access to the web GUI |
| 2 | Block | TRUSTED subnets | This Firewall | 80–443 | Non-admin devices blocked from the web GUI |
| 3 | Pass | TRUSTED subnets | This Firewall | 53 | DNS through pfSense |
| 4 | Pass | TRUSTED subnets | Any | Any | Full outbound access for lab management |

TRUSTED is my admin network, so it has broader access than any other VLAN: it can reach the switch, Proxmox, and the access point for management. Even here, only devices in the Trusted_Admins alias can reach the pfSense web GUI.

Rule 4 allows any destination, which technically includes the firewall. Because pfSense stops at the first match, a non-admin device trying to reach the GUI hits rule 2 first and is blocked before rule 4 is evaluated.

![trusted-firewall-rules](image-1.png)

## DEVICES (VLAN 10)

### Step 1: Temporary allow-all (testing)

| Action | Source | Destination | Description |
|--------|--------|-------------|-------------|
| Pass | DEVICES subnets | Any | Allow DEVICES outbound (temp) |

After creating VLAN 10, devices received an IP address from DHCP but had no internet access, because new interfaces block everything by default. I added a temporary rule allowing all traffic from the DEVICES subnet so I could confirm the VLAN worked end to end: DHCP lease, gateway, DNS, and internet.

This rule is intentionally too permissive. It also lets DEVICES reach my other VLANs, which defeats the purpose of segmentation. It was only used for testing.

![vlan-firewall-rules](image-3.png)

### Step 2: Lock it down

| # | Action | Source | Destination | Port | Purpose |
|---|--------|--------|-------------|------|---------|
| 1 | Pass | DEVICES subnets | This Firewall | 53 | DNS through pfSense |
| 2 | Block | DEVICES subnets | This Firewall | Any | No access to the firewall itself |
| 3 | Block | DEVICES subnets | Private_Nets | Any | No access to any internal network |
| 4 | Pass | DEVICES subnets | Any | Any | Internet access |

The temporary allow-all rule was replaced with these. A single block rule using the Private_Nets alias (10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16) covers every internal network at once, including any VLANs added later, so a compromised family device can reach the internet but nothing inside the house.

![device-firewall-rules](image-1.png)












![mistake(s) 1 the rules mixup](image.png) ---> Correctred, switched the rules so I can't get locked out
![mistake(s) 2 gabbing the wrong IP address](image.png)  ---> Corrected and grabbed the correct IP Address