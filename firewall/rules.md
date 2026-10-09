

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