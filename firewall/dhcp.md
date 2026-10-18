# DHCP

pfSense runs a DHCP server on each VLAN, so every device that joins a network automatically gets an IP address, a gateway, and a DNS server. Each VLAN has its own server and its own address range.

**How DHCP picks the DNS server:** With the DNS Resolver enabled, DHCP gives devices pfSense's own interface IP  as their DNS server, so every lookup goes through the firewall. I tested disabling the resolver: devices still had internet, but DHCP switched to handing out the upstream server from System → General Setup (1.1.1.1), so lookups bypassed pfSense entirely. I keep the resolver enabled so DNS stays visible and controllable at the firewall.

**Devices connected but showed "Connected without internet"**
- Symptom: Devices got an IP address and gateway but couldn't load any websites.
- Cause (most likely): The DNS Resolver was disabled with no fallback DNS server configured, so DHCP had no DNS server to give out. When I later tested with a fallback (1.1.1.1) set in System → General Setup, devices still worked, but their DNS went straight to Cloudflare and bypassed pfSense.
- Fix: Re-enabled the DNS Resolver, so DHCP hands out pfSense as the DNS server on every VLAN.
- Lesson: DHCP can only hand out a DNS server that exists. A device with a correct IP and gateway still has "no internet" if it has nobody to ask for names.

## DNS

DHCP gives every device pfSense as its DNS server. pfSense forwards lookups to Cloudflare (1.1.1.1 / 1.0.0.1) over TLS on port 853, so DNS is encrypted between the firewall and the internet:

Devices → pfSense (DNS Resolver) → Cloudflare over TLS → Internet

Static mappings are registered in the resolver, so devices can be reached by name instead of IP.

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

![DHCP-DEVICES-pool](dhcp-devices-pool.png)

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

![Devices-static-mappings](devices-static-mappings.png)

## Setting Up a DHCP Server

Each VLAN interface needs its own DHCP server. Without one, devices on that VLAN connect but never get an address.

1. Go to **Services → DHCP Server** and select the VLAN's tab (e.g., **DEVICES**).
2. Check **Enable DHCP server on DEVICES interface**.
3. Under **Address Pool Range**, set the pool following the layout above: **10.0.x.100** to **10.0.x.200**.
4. Leave **DNS servers** and **Gateway** blank. When they're empty, pfSense hands out its own interface IP for both, which is what I want.
5. Click **Save**.

To confirm it works, connect a device to the VLAN and check **Status → DHCP Leases**. It should show the device with an address from the pool.

## Creating a Static Mapping

1. Find the device's **MAC address**. The easiest way is **Status → DHCP Leases**, since the device already appears there with a pool address. Copy the MAC from there instead of typing it.
2. Go to **Services → DHCP Server**, select the VLAN tab, and scroll to **DHCP Static Mappings**. Click **Add Static Mapping**.
3. Paste the **MAC address**, enter an **IP address** outside the pool, and add a **hostname** and **description**.
4. Click **Save**, then **Apply Changes**.
5. Delete the device's old lease under **Status → DHCP Leases**, then reconnect the device (or run `ipconfig /release` and `ipconfig /renew` on Windows). It should come back with its new address.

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