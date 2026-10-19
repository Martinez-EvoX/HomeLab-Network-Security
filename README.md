# HomeLab-Network-Security

I built this lab to put what I'm learning from my CIS coursework and certification studies into practice. I learn best hands-on, so I build, break, and fix every concept I study here, from VLANs to firewall rules to intrusion detection.

## About This Lab

This is my first hands-on lab, and I'm still new to networking and security. I've made plenty of mistakes along the way: misconfigured rules, wrong IP addresses, locking myself out of a switch. I haven't hidden any of them. Every section has a **Problems & Fixes** log showing what went wrong, how I tracked it down, and what I learned. I won't always get things right the first time, but I'm always willing to dig in, test, and figure it out. That process is the point of this lab.

## Hardware

| Device | Model | Role |
|--------|-------|------|
| Hypervisor | Beelink SER5 Mini PC: AMD Ryzen 5 5500U (6C/12T), 16 GB DDR4, 480 GB NVMe | Proxmox VE host |
| Switch | Cisco Catalyst 3750 (stack) | Core switching, VLAN trunking |
| Firewall | pfSense (VM) | Routing, firewall, DHCP, DNS, IDS, VPN |
| Wireless | Ubiquiti UniFi U6+ AP | Wi-Fi, VLAN-tagged |
| Cameras | Reolink Argus 4 Pro (Wi-Fi) + Reolink Home Hub | Surveillance, isolated on VLAN 20 |

## Software & Services

- **Proxmox VE:** runs on the Beelink SER5 and hosts the lab's VMs and LXC containers, including the UniFi controller. Web login protected with two-factor authentication (TOTP).
- **pfSense:** routes between VLANs, enforces firewall rules, and runs DHCP and DNS (forwarded to Cloudflare over TLS). The default admin account is disabled in favor of a named admin account.
- **Snort IDS:** monitors LAN and CAMERAS traffic using paid Snort Subscriber (Talos) rules, ET Open, and Feodo Tracker botnet rules. It runs in alert mode, and I review and investigate alerts.
- **WireGuard VPN:** the only remote access path. The only port open to the internet is UDP 51820, and it silently ignores anyone without a valid key. Peers get role-based access: viewers can only see cameras, and one admin device can reach management interfaces.
- **Dynamic DNS:** a scheduled job keeps a DDNS hostname pointed at my home IP, so VPN clients always find it.
- **UniFi Network controller:** self-hosted in an LXC container on Proxmox to manage the AP, with cloud access disabled to keep management local-only.
- **Pentest VM:** Kali Linux on Hyper-V, used for finding vulnerabilities and practicing offensive security against my own network.

## Network Layout

| VLAN | Name | Subnet | Purpose |
|------|------|--------|---------|
| 1 | LAN | 10.0.0.0/24 | Infrastructure: switch, AP, Proxmox, UniFi controller |
| 5 | TRUSTED | 10.0.5.0/24 | Wired-only admin workstations; management access to pfSense |
| 10 | DEVICES | 10.0.10.0/24 | Family phones, laptops, and personal devices (Wi-Fi) |
| 20 | CAMERAS | 10.0.20.0/24 | Camera hub. Blocked from every other VLAN; internet allowed only for motion alerts |
| 999 | UNUSED-BLACKHOLE | none | Unused switch ports, shut down |
| WireGuard | VPN | 10.0.99.0/24 | Remote access peers |

## Security Highlights

- **Segmentation:** each VLAN can only reach what it needs, enforced by tested firewall rules and confirmed in the firewall logs.
- **Least privilege:** firewall admin access is limited to specific wired devices; my phone can only view cameras over the VPN.
- **No port forwards, UPnP disabled:** nothing on the network can open inbound ports on its own.
- **Intrusion detection:** paid Talos rules updated every 12 hours, with alerts investigated and documented.
- **Hardened access:** 2FA on Proxmox, default pfSense admin disabled, exposed secrets rotated immediately.

## Documentation

| Topic | What's Covered | Status |
|---|---|---|
| [Network & VLANs](network/README.md) | Switch config, VLANs, trunks, wireless | Done |
| [Firewall](firewall/README.md) | pfSense overview and lessons learned | Done |
| [DHCP & DNS](firewall/dhcp.md) | Address pools, static mappings, DNS over TLS | Done |
| [Firewall Rules](firewall/rules.md) | What each VLAN and VPN peer can reach | Done |
| [WireGuard VPN](firewall/wireguard.md) | DDNS, remote access, role-based rules, risk assessment | Done |
| [Snort IDS](firewall/snort.md) | Rule sets, configuration, alert investigation | Done |
| [Proxmox](proxmox/) | Host setup, containers, 2FA | In progress |
| [Pentest Lab](pentest-lab/) | Kali setup and testing my own network | Planned |
| [Diagrams](diagrams/) | Network topology | Planned |

## Skills Practiced

- Network segmentation with VLANs and 802.1Q trunking
- Firewall rule design, rule ordering, and least-privilege access
- Remote access VPN (WireGuard) with role-based access control
- Intrusion detection with Snort: rule selection, tuning, and alert investigation
- Log analysis and troubleshooting (Layer 2 through application)
- DHCP, DNS, and DNS over TLS
- Virtualization with Proxmox (VMs and LXC containers)
- Cisco switch configuration and hardening
- Security hardening: MFA, admin account management, secrets rotation
- Risk assessment and documenting security trade-offs
- Linux administration and command-line tools