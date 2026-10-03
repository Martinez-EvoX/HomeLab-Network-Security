# HomeLab-Network-Security

I built this lab to put what I'm learning from my CIS coursework and certification studies into practice. I learn best hands-on, so every concept I study, from VLANs to firewall rules to intrusion detection, gets built, broken, and fixed here.

## Hardware

| Device | Model | Role |
|--------|-------|------|
| Hypervisor | Beelink SER5 Mini PC: AMD Ryzen 5 5500U (6C/12T), 16 GB DDR4, 480 GB NVMe | Proxmox VE host |
| Switch | Cisco Catalyst 3750 (stack) | Core switching, VLAN trunking |
| Firewall | pfSense (VM) | Edge firewall, IDS/IPS |
| Wireless | Ubiquiti U6 AP | Wi-Fi |
| Cameras | Reolink Argus 4 Pro (Wi-Fi) | Surveillance, isolated on VLAN 20 |

## Software & Services

- **Proxmox VE:** Runs on the Beelink SER5 and hosts the lab's VMs and LXC containers, including the UniFi controller
- **pfSense + Snort:** Edge firewall handling routing between VLANs; Snort IDS/IPS monitors traffic, and I review alerts for suspicious activity
- **Remote access:** WireGuard VPN on pfSense, so there are no exposed ports and all remote access goes through an encrypted tunnel
- **UniFi Network controller:** Self-hosted in an LXC container on Proxmox to manage the U6 AP; cloud access disabled to keep management local-only
- **Pentest VMs:** Kali Linux VM on Hyper-V, used for discovering vulnerabilities and practicing offensive security

## Network Layout (Planned)

| VLAN | Name | Subnet | Purpose |
|------|------|--------|---------|
| 5 | TRUSTED | 10.0.5.0/24 | Admin workstations; management access to pfSense, Proxmox, switch, and AP |
| 10 | DEVICES | 10.0.10.0/24 | Phones, laptops, and other personal devices |
| 20 | CAMERAS | 10.0.20.0/24 | Isolated IP cameras, no internet access |

## Repository Layout

- `network/`: VLAN plan, switch configuration, and Catalyst 3750 hardening notes
- `firewall/`: pfSense firewall rules, Snort IDS/IPS setup, and WireGuard VPN
- `proxmox/`: Host setup, VM and LXC container builds (including the UniFi controller)
- `pentest-lab/`: Kali setup, tools, and notes from testing my own network
- `diagrams/`: Network topology diagrams and screenshots

## Skills Practiced

- Network segmentation with VLANs and 802.1Q trunking
- Firewall rule design and intrusion detection (pfSense and Snort)
- Virtualization with Proxmox (VMs and LXC containers)
- Cisco switch configuration and hardening
- Linux administration and command-line tools
