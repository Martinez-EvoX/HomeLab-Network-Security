# Core Switch Migration — Catalyst 3750 Stack → Catalyst 3850-24P

Live migration of the network's core switch, done over console with the whole
network depending on it — segmentation preserved, zero lasting outage.

## Why
The old core was a stacked pair of **Catalyst 3750s**: FastEthernet-only copper
(100 Mbps), so gigabit meant burning SFP ports with GLC-T modules, and one SFP
latch was physically broken. Replaced with a **Catalyst WS-C3850-24P-E**
(dual 715W PSUs, NM-2-10G module = 2x1G + 2x10G, IOS-XE 16.6, IP Services):
gigabit on all 24 copper ports and 10G uplinks for the main PC and a future host.

## Approach — build on the bench, then swap
The config was **built and verified on the bench via console before the switch
ever replaced the 3750.** You do not hot-swap a core switch and hope. The live
3750 running-config was pulled and translated to the 3850.

Key translation points (3750 IOS → 3850 IOS-XE, two members → one switch):
- `2/0/x` ports collapse to `1/0/x`; 10G uplinks are `Te1/1/3` / `Te1/1/4`
- Dropped `switchport trunk encapsulation dot1q` — IOS-XE is dot1q-only
- Removed stack provisioning; added `service unsupported-transceiver` for
  third-party optics
- **`no ip routing`** — the security-critical line. Keeps the 3850 a pure
  Layer-2 switch so **all** inter-VLAN traffic is forced up to pfSense, where the
  firewall rules live. A routing switch would silently bypass every segmentation
  rule.

## Hardening applied during the build
- `no vstack` — disabled Smart Install (a known remote-exploit vector)
- `switchport nonegotiate` on trunks — disabled DTP (closes VLAN-hopping)
- Unused ports parked in a dead VLAN (999) and `shutdown`
- Admin account set to `privilege 1` so login lands at read-only `>` and
  `enable` is a real second gate (defense in depth)

## Port map
| Port | Device |
| --- | --- |
| Gi1/0/1 | pfSense / Proxmox trunk (VLANs 1,5,10,20) |
| Gi1/0/2 | UniFi U6 AP (trunk) |
| Gi1/0/13 | Open testing port (VLAN 5) |
| Gi1/0/14 | Reolink hub (VLAN 20) |
| Te1/1/3 | Main PC (10G) |
| Te1/1/4 | Reserved (future Proxmox host) |
| all others | Parked in VLAN 999, shut down |

## The swap
Console cable stayed connected throughout. Powered off the old switch, racked the
3850, connected the **pfSense trunk first** and verified it before plugging in
anything else. Escape hatch the whole time: power off the new switch, power on the
old one, restored in two minutes.

## Problems & Fixes
| Problem | Cause | Fix |
| --- | --- | --- |
| Booted to factory-default config | `config-register` still had the "ignore startup-config" bit (`0x142`) from a prior password-recovery state, so it skipped the saved config on power-up | `copy startup-config running-config` to restore live, then `config-register 0x2102` + `write memory` so it loads cleanly every boot |
| Locked out of the new switch | Password-set commands were pasted with the example placeholder text instead of real values; a `?` in a password is read by IOS as the help key and never stored | Logged in with the literal placeholder, reset to real passwords with no `?` |
| Main PC lost internet after swap | PC moved from flat default VLAN 1 to its real VLAN 5, still holding the old IP | `ipconfig /release` + `/renew` to pull a VLAN 5 lease |
| Wi-Fi down | AP cable landed in the wrong port | Moved AP to `Gi1/0/2` |

## Verification
- `show interfaces trunk` → `Gi1/0/1` trunking VLANs 1,5,10,20
- Main PC up on `Te1/1/3` at 10G on VLAN 5; Reolink on VLAN 20; Wi-Fi restored
- Segmentation intact — switch stays L2, pfSense remains the only router/enforcer

## Outcome
Core switch migrated live with no lasting outage, full VLAN segmentation preserved,
10G to the main PC, and the switch hardened in the same pass.