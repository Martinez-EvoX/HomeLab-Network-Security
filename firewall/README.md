# pfSense Firewall

pfSense is the router and firewall for the whole lab. It runs as a VM on Proxmox and handles routing between VLANs, DHCP, intrusion detection, and remote access.

| Topic | What's Covered | Status |
|-------|----------------|--------|
| [VLANs](../network/vlans.md) | Creating VLAN interfaces and gateways | Done |
| [DHCP](dhcp.md) | DHCP servers, address pools, and static mappings | In progress |
| [Firewall Rules](rules.md) | What each VLAN can and can't reach | Done |
| [Snort IDS/IPS](snort.md) | Intrusion detection setup and alerts | Planned |
| [WireGuard VPN](wireguard.md) | Secure remote access | Planned |

## What I Learned

Building this out taught me more than reading about it did. The biggest lessons:

- **Rule order is everything.** pfSense uses first match wins, so a correct rule in the wrong spot does nothing. I had block rules sitting above allow rules, and new rules landing below the default deny, more than once. Now I check the order every time I add a rule.
- **Zero hits means the traffic never arrived.** When a phone on the new VLAN had no internet, the firewall rule counters showed nothing at all. The rules weren't the problem: the Wi-Fi network wasn't tagged for that VLAN. Checking Layer 2 (tagging, trunks, SSID mapping) before the firewall saved a lot of guessing.
- **Being on the admin network isn't enough.** Only specific devices in the Trusted_Admins alias can reach the firewall's web GUI, and the admin network is wired-only. I tested this by confirming the GUI was blocked before the device's address was approved and allowed after.
- **Small details break things.** A DHCP reservation failed because I used the Wi-Fi MAC instead of the Ethernet MAC, then again because of a one-character typo. Comparing against the lease table found it.
- **Save the config.** A switch port reverted to its old VLAN because a change was never written to memory. I also cut off my own SSH session by changing the port I was connected through. Now I make port changes from a second device and run `write memory` every time.
- **Test, then lock down.** I brought each new VLAN up with a temporary allow-all rule to prove it worked end to end, then replaced it with restrictive rules and tested each one from a real device, with the blocks confirmed in the firewall log.