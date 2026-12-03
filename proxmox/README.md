# Proxmox VE

## What It Is

Proxmox Virtual Environment (VE) is a free, open-source hypervisor. It turns one physical computer into a host that can run several virtual machines (VMs) and containers at the same time. Instead of buying a separate box for my firewall and another for my Wi-Fi controller, I run both on one Beelink mini PC.

I'm still learning Proxmox. Most of what I know so far came from setting up this lab, breaking things, and fixing them. This page documents what I built and what I learned along the way.

## Host Hardware

<<<<<<< HEAD
| Component | Spec |
| --- | --- |
| Model | Beelink EQI12 Mini PC |
| CPU | Intel Core i5-1235U (10 cores / 12 threads) |
| RAM | 32 GB DDR4 |
| Storage | 1 TB NVMe M.2 SSD |
| Network | Dual RJ45 LAN (WAN + LAN trunk) + Wi-Fi 6 (disabled) |
| PSU | Built-in |
| Hypervisor | Proxmox VE (wiped the stock Windows 11 Pro) |
| Node / Mgmt | `pve01` · 10.0.0.3 |
=======
| Item | Details |
|---|---|
| Host | Beelink EQI12 mini PC |
| CPU | Intel Core i5-1235U (10 cores / 12 threads) |
| Proxmox version | 9.2.21 (standalone node `pve01`, no cluster) |
| RAM | 32 GB DDR4 |
| Storage | 1 TB NVMe M.2 SSD |
| Network ports | Dual LAN (WAN + LAN trunk) + Wi-Fi 6 (Wi-Fi disabled) |
| Management address | 10.0.0.3:8006 (LAN, infrastructure VLAN) |
| Subscription | None (free no-subscription repository) |
>>>>>>> 23f2f657b3d7f4275ba20e6d19572b0e36562167

The host is barely working: about 1% CPU, 15% RAM and 3% storage in use. There's plenty of room for a pentest lab VM later.

![Proxmox datacenter summary](proxmox-datacenter-summary.png)

## What Runs on It

| Guest | Type | Resources | Purpose |
|---|---|---|---|
| pfSense (VM 100) | Full VM | 2 vCPU, 4 GB RAM, 8 GB disk | Firewall, router, DHCP, DNS, WireGuard VPN, Snort IDS |
| UniFi controller (CT 101) | LXC container | 2 cores, 2 GB RAM, 512 MB swap, 8 GB disk | Manages my U6+ access point |

Raised pfSense RAM from 2 to 4 GB, removed installer ISO, set start-at-boot order; Both guests start automatically at boot. pfSense starts first (order 1) so the network, DHCP and DNS are up before the UniFi controller (order 2) starts.

![pfSense VM hardware](proxmox-pfsense-hardware.png)

![UniFi container resources](proxmox-unifi-resources.png)

### VM vs. LXC Container

- **VM (virtual machine):** a full computer with its own kernel. pfSense runs on FreeBSD, not Linux, so it has to be a VM.
- **LXC container:** shares the Proxmox host's Linux kernel. It's lighter and faster to start, which works well for a Linux app like the UniFi controller.

## Networking

| Bridge | Physical port | IP on host | Role |
|---|---|---|---|
| vmbr0 | nic0 | **None** | WAN: the modem plugs in here. Only pfSense (net0) is attached. |
| vmbr1 | nic1 | 10.0.0.3/24 (gateway 10.0.0.1) | LAN trunk to switch port Fa2/0/1. pfSense (net1) handles the VLAN tags. |
| — | nic2 | — | Spare, inactive |
| — | wlp172s0 | — | Wi-Fi, inactive |

The Proxmox host has no IP address on the WAN bridge. Only the pfSense VM touches the internet-facing side, so the hypervisor's web interface can't be reached from outside. I manage Proxmox only on vmbr1 (10.0.0.3), behind pfSense, from a wired admin machine or over WireGuard from my ThinkPad.

![Proxmox network bridges](proxmox-network.png)

## Two-Factor Authentication

I turned on TOTP two-factor authentication for `root@pam`, so logging into the web interface takes my password plus a 6-digit code from an authenticator app on my phone.

| If I lose... | How I get back in |
|---|---|
| My phone | Recovery keys (stored in my password manager, never in this repo) |
| Phone and recovery keys | Local console: 2FA only applies to the web interface, so I can log in at the Beelink with a monitor and keyboard |

![Proxmox two-factor authentication](proxmox-2fa.png)

## Backups

- **pfSense config:** I export an encrypted config file from Diagnostics → Backup & Restore and store it off the Beelink. That one file holds every rule, VLAN, alias, DHCP mapping, WireGuard peer and Snort setting. It never goes in this repo, because it contains keys and password hashes.
- **Before risky changes:** I take a Proxmox snapshot of the VM so I can roll back with one click.

## Problems & Fixes

### QR code showed up as stripes when setting up 2FA
- **Problem:** The 2FA QR code rendered as stripes in LibreWolf.
- **Cause:** LibreWolf's fingerprinting protection blocks the canvas element that draws the QR code.
- **Fix:** I typed the secret into my authenticator app manually instead of scanning.

### Node showed the wrong IP address
- **Problem:** The Datacenter summary showed my node at 192.168.10.10, but I manage Proxmox at 10.0.0.3.
- **Cause:** The `/etc/hosts` entry was left over from the original install, before pfSense took over addressing. My first edit in the web interface didn't save, which I caught by checking the file with `cat`.
- **Fix:** I updated the entry from the shell with `sed`, confirmed it with `hostname --ip-address`, and restarted `pve-cluster` so the change showed up without rebooting the host.

![Hosts file fix](proxmox-hosts-fix.png)

### Locked myself out while upgrading pfSense memory
- **Problem:** After I shut down the pfSense VM to raise its memory from 2 GB to 4 GB, I lost access to everything, including the WireGuard tunnel.
- **Cause:** pfSense is my router, DHCP server, DNS server and VPN endpoint. With it off, nothing could route to the Proxmox web interface, and the tunnel had nothing to connect to.
- **Fix:** I started the VM again locally and set pfSense to start at boot. Now I only make changes that need the firewall VM shut down while I'm physically home with console access.
- **Note:** Proxmox reports about 100% memory use for pfSense no matter how much it gets, because there's no guest agent and FreeBSD uses free RAM for cache. I check real usage on the pfSense dashboard instead.
