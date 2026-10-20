# HomeLab-Network-Security

## About This Lab

This is my home network security lab, built to put into practice what I'm learning in my CIS coursework and on my own. I'm a hands-on learner, so instead of only reading about firewalls, VLANs and intrusion detection, I built a real segmented network and secured it piece by piece.

This is my first hands-on lab of this kind. I'm new to a lot of this, so I'm bound to make mistakes and misconfigure things along the way. Even when I get something right, I know there's more to learn. What this repo shows is a willingness to try, break things, figure out why, and document the fix. The **Problems & Fixes** sections in each folder are the honest record of that.

## Hardware

| Device | Role |
|---|---|
| Beelink SER5 (Ryzen 5 5500U, 32 GB RAM, 480 GB NVMe) | Proxmox host |
| Cisco Catalyst 3750 stack | 802.1Q VLAN trunking |
| UniFi U6+ access point | Wi-Fi |
| Reolink Argus 4 Pro + Home Hub | Security cameras |

## Software & Services

- **Proxmox VE** — hypervisor running the firewall and controller
- **pfSense** — firewall, router, DHCP, DNS
- **Snort** — intrusion detection (IDS mode)
- **WireGuard** — remote access VPN
- **UniFi Network** — Wi-Fi management

## Network Layout

| Network | Subnet | Purpose |
|---|---|---|
| Management LAN (untagged) | 10.0.0.0/24 | Switch, Proxmox, UniFi controller |
| VLAN 5 — TRUSTED | 10.0.5.0/24 | Wired admin PCs |
| VLAN 10 — DEVICES | 10.0.10.0/24 | Household Wi-Fi + AP management |
| VLAN 20 — CAMERAS | 10.0.20.0/24 | Reolink cameras, internet-only |
| VLAN 999 | — | Unused switch ports (no connectivity) |
| WireGuard | 10.0.99.0/24 | Remote VPN peers |

## Security Highlights

- **Segmented VLANs** with default-deny firewall rules between them
- **Cameras isolated** from all private networks; internet access only for push alerts
- **Snort IDS** monitoring LAN and CAMERAS, verified by triggering real alerts
- **WireGuard VPN** with role-based access: admin device gets management, phone gets cameras only
- **2FA** on Proxmox, **default admin accounts disabled** on pfSense
- **Encrypted config backups** stored off the host

## Documentation

| Section | Status |
|---|---|
| [Firewall](firewall/) — rules, WireGuard, Snort | Done |
| [Network](network/) — VLANs, switch, Wi-Fi | Done |
| [Proxmox](proxmox/) — hypervisor, VMs, 2FA, backups | Done |
| [Diagrams](diagrams/) — network topology | Done |
| [Pentest Lab](pentest-lab/) — ethical hacking practice | Planned |

## Skills Practiced

- Network segmentation with VLANs and 802.1Q trunking
- Firewall rule design (default-deny, least privilege)
- Intrusion detection with Snort
- VPN setup and role-based remote access
- Virtualization with Proxmox (VMs and LXC containers)
- Troubleshooting and documenting real failures