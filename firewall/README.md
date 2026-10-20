# pfSense Firewall

pfSense is the router and firewall for the whole lab. It runs as a VM on Proxmox and handles routing between VLANs, DHCP, DNS, intrusion detection, and remote access.

| Topic | What's Covered | Status |
|-------|----------------|--------|
| [VLANs](../network/vlans.md) | Creating VLAN interfaces and gateways | Done |
| [DHCP](dhcp.md) | DHCP servers, address pools, static mappings, DNS over TLS | Done |
| [Firewall Rules](rules.md) | What each VLAN (and VPN peer) can and can't reach | Done |
| [WireGuard VPN](wireguard.md) | Dynamic DNS, remote access, role-based VPN rules | Done |
| [Snort IDS/IPS](snort.md) | Intrusion detection setup and alerts | In progress |

## Security Design at a Glance

| Zone | Who's there | Can reach |
|---|---|---|
| TRUSTED (VLAN 5) | Wired admin PCs only | Everything; firewall GUI limited to approved devices |
| DEVICES (VLAN 10) | Family phones and laptops (Wi-Fi) | Internet only |
| CAMERAS (VLAN 20) | Camera hub | DNS/NTP from pfSense + internet; isolated from every other VLAN |
| LAN (VLAN 1) | Infrastructure (switch, AP, Proxmox) | Limited to what management needs |
| WireGuard | Remote peers | Viewers: cameras only · Admins: cameras + management interfaces |

The only port open to the internet is UDP 51820 (WireGuard), which silently ignores anyone without a valid key. There are no port forwards, and UPnP is disabled.

## Admin Account Hardening

pfSense ships with a default `admin` account. Since every attacker knows that username, password-guessing only requires guessing one value.

1. Created a named admin account with a non-obvious username and a strong, unique password, in the **admins** group.
2. Logged in with the new account in a private window and confirmed full admin access before touching the old one.
3. Disabled the default `admin` account (pfSense allows disabling it, not deleting it).

**Recovery:** if I'm ever locked out, the pfSense console (via the Proxmox VM console) has option 3, "Reset webConfigurator password", which re-enables the default account.

This is defense in depth: the web GUI is already restricted to approved wired admin PCs and one VPN admin peer, so a stolen password alone isn't enough to reach it.

## What I Learned

Building this out taught me more than reading about it did. The biggest lessons:

- **Rule order is everything.** pfSense uses first match wins, so a correct rule in the wrong spot does nothing. I had block rules sitting above allow rules, and new rules landing below the default deny, more than once. Now I check the order every time I add a rule.

- **Zero hits means the traffic never arrived.** When a phone on the new VLAN had no internet, the firewall rule counters showed nothing at all. The rules weren't the problem: the Wi-Fi network wasn't tagged for that VLAN. Checking Layer 2 (tagging, trunks, SSID mapping) before the firewall saves a lot of guessing.

- **Being on the admin network isn't enough.** Only specific devices in the Trusted_Admins alias can reach the firewall's web GUI, and the admin network is wired-only. I tested this by confirming the GUI was blocked before the device's address was approved and allowed after.

- **Small details break things.** A DHCP reservation failed because I used the Wi-Fi MAC instead of the Ethernet MAC, then again because of a one-character typo. Comparing against the lease table found it.

- **Save the config.** A switch port reverted to its old VLAN because a change was never written to memory. I also cut off my own SSH session by changing the port I was connected through. Now I make port changes from a second device and run `write memory` every time.

- **Test, then lock down.** I brought each new VLAN and the VPN up with a temporary allow-all rule to prove they worked end to end, then replaced it with restrictive rules and tested each one from a real device, with the blocks confirmed in the firewall log.

- **Least privilege applies to people's devices too.** My phone can only view cameras over the VPN, while one laptop holds admin access. The device most likely to be lost shouldn't have the keys to the network.

- **A VPN doesn't close every path.** The cameras were still reachable through the vendor's cloud relay even with no port forwards. Isolating the camera VLAN from my other networks mattered more than blocking the cloud, which I kept for motion alerts.

- **Treat exposed secrets as compromised.** When a token was shared during troubleshooting, I rotated it and verified the old one stopped working.

- **Investigate before assuming an attack.** Traffic from the camera hub to my own public IP looked suspicious in the logs, but it turned out to be a harmless NAT hairpin from the vendor's P2P feature.