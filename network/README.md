# Network

The physical and Layer 2 side of the lab: how traffic gets from devices to pfSense, and how it's separated into VLANs before the firewall ever sees it.

## Topology

Spectrum modem
│
pfSense (VM on Proxmox, Beelink EQI12)
│ 802.1Q trunk
Cisco Catalyst 3750 stack (LAB-STACK01)
├── UniFi U6+ access point (trunk)
├── Admin PCs (VLAN 5, wired only)
├── Camera hub (VLAN 20)
└── Unused ports → VLAN 999, shut down

## VLANs

| VLAN | Name | Subnet | Purpose |
|---|---|---|---|
| untagged | Management LAN | 10.0.0.0/24 | Infrastructure: switch, Proxmox, UniFi controller |
| 5 | TRUSTED | 10.0.5.0/24 | Wired admin devices |
| 10 | DEVICES | 10.0.10.0/24 | Family Wi-Fi (phones, laptops) + AP management |
| 20 | CAMERAS | 10.0.20.0/24 | Camera hub, isolated |
| 999 | UNUSED-BLACKHOLE | none | Parking VLAN for unused, shut-down ports |

| Topic | What's Covered | Status |
|---|---|---|
| [VLANs](vlans.md) | Creating VLANs on the switch and pfSense, trunks, access ports | Done |
| [Wireless](vlans.md#wireless-unifi) | UniFi VLAN network, SSID mapping, DHCP Guarding | Done |

## Design Decisions

- **Admin is wired-only.** No SSID maps to TRUSTED, so administering the network requires a physical cable on an approved port (or the WireGuard admin peer).
- **One SSID.** All wireless clients land on DEVICES. Fewer SSIDs means less airtime overhead and a smaller attack surface.
- **Management rides untagged.** The infrastructure network (switch, Proxmox, UniFi controller) is on 10.0.0.0/24 and is no longer a dedicated VLAN; it travels untagged on the trunk.
- **Unused ports are dead.** Every unused switch port sits in VLAN 999 and is shut down, so plugging in an unknown device gets it nothing.
- **DHCP Guarding on Wi-Fi.** Only pfSense is trusted to hand out addresses, which blocks rogue DHCP servers.

## What I Learned

- **Check Layer 2 first.** Most of my "firewall" problems were really tagging problems: an SSID on the wrong network, or a VLAN missing from a trunk.
- **`show interfaces trunk` is the truth.** If a VLAN isn't listed as allowed on the trunk, nothing on that VLAN reaches pfSense.
- **Don't reconfigure the port you're connected through.** Make changes from a second device, then `write memory`.