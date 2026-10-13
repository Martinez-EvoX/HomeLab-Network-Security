# DHCP

pfSense runs a DHCP server on each VLAN, so every device that joins a network automatically gets an IP address, a gateway, and a DNS server. Each VLAN has its own server and its own address range.

## Address Layout

Every VLAN follows the same plan, so an address tells me what kind of device it is at a glance:

| Range | Use |
|-------|-----|
| .1 | Gateway (pfSense) |
| .2–.99 | Static mappings (devices that always get the same IP) |
| .100–.200 | DHCP pool (new or unknown devices) |
| .201–.254 | Spare |

| VLAN | Subnet | Gateway / DNS | Pool |
|------|--------|---------------|------|
| TRUSTED (5) | 10.0.5.0/24 | 10.0.5.1 | .100–.200 |
| DEVICES (10) | 10.0.10.0/24 | 10.0.10.1 | .100–.200 |

The gateway and DNS are both pfSense. Devices send DNS lookups to the firewall instead of an outside server, so lookups stay visible in pfSense and follow the firewall rules.

![DEVICES DHCP pool](dhcp-devices-pool.png)

## Static Mappings

A static mapping ties a device's MAC address to a specific IP. The device still uses DHCP, but pfSense always gives it the same address. I use mappings for two reasons:

- **Firewall rules:** The Trusted_Admins alias allows specific IPs to manage pfSense, so admin devices need addresses that never change.
- **Readable logs:** When every known device has a fixed IP, the firewall log shows which device did what without looking up leases.

| VLAN | Mapped devices |
|------|----------------|
| TRUSTED | Admin laptop (.10), main PC (.11) |
| DEVICES | Family phones, laptops, and TV (.11–.21) |

Mappings sit below the pool (.2–.99), and the pool starts at .100, so the two ranges never overlap.

**A note on phones:** Most phones use a private (randomized) MAC address per Wi-Fi network. Mappings still work as long as the phone's private address is set to *fixed* rather than *rotating*. Otherwise the MAC changes and the phone falls back to a pool address.

![TRUSTED static mappings](dhcp-trusted-mappings.png)

## Problems & Fixes

**DHCP pool overlapped a static mapping**
- Symptom: pfSense wouldn't save the static mapping for 10.0.5.10.
- Cause: The pool was set to .5–.15, which included .10. pfSense doesn't allow a mapping inside the pool.
- Fix: Moved the pool to .100 and up, leaving .2–.99 for mappings.
- Lesson: Plan the address layout before creating mappings.

**Mapping used the Wi-Fi MAC instead of the Ethernet MAC**
- Symptom: The admin laptop kept getting a pool address (.100) instead of .10 when plugged in.
- Cause: I copied the MAC from the Wi-Fi adapter. A mapping only matches the adapter that's actually connected.
- Fix: Replaced it with the Ethernet adapter's MAC.

**One-character typo in the MAC**
- Symptom: Still on .100 after fixing the adapter.
- Cause: Typed `ef` instead of `e7` in the MAC address.
- Fix: Compared the mapping against the DHCP lease table, corrected it, deleted the old lease, and ran `ipconfig /release` and `ipconfig /renew`.
- Lesson: Copy MACs from the lease table instead of typing them, and clear the old lease after any change.

## Future Improvements

- **Migrate to Kea DHCP.** pfSense's current DHCP server (ISC) is deprecated, and Kea is its replacement.