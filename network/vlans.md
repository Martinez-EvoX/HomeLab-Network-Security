# VLANs

This page covers how I split my home network into separate VLANs in pfSense, each with its own subnet, gateway, and firewall rules.

## Why Segment the Network?

Originally, every device in the house shared one flat network: family phones, a smart TV, IP cameras, and my lab servers. On a flat network, if one device is compromised (for example, a smart TV running outdated firmware), an attacker can reach every other device from it. This is called **lateral movement**.

Segmentation reduces that risk:

- **Containment:** Each group of devices lives on its own VLAN. Firewall rules between VLANs block traffic by default, so a compromised device can't reach the others.

- **Least privilege:** Each VLAN gets only the access it needs. Cameras don't need the internet, and family devices don't need access to lab management.

- **Protecting management access:** The firewall, switch, hypervisor, and access point can only be managed from the TRUSTED VLAN.

- **Visibility:** Traffic between VLANs passes through pfSense, where Snort can inspect it.

### 1. Create the VLAN

Interfaces → VLANs → Add. Parent interface: vtnet1 (LAN), tag 10, description DEVICES.

pfSense is the router for every VLAN, so each VLAN has to exist here first. The switch only separates traffic. pfSense is what routes between VLANs and enforces the firewall rules that decide what each one can reach. I created VLAN 10 on the LAN interface (vtnet1) because that's the link carrying tagged traffic to the switch.

![vlan10-creation](vlan10-creation.png)     

### 2. Assign and configure the interface

Interfaces → Assignments → add VLAN 10 as DEVICES, enable it, and set a static IPv4 address of 10.0.x.x/24.

Creating the VLAN only defines the tag. Assigning it turns it into a usable interface. The address 10.0.x.x becomes the default gateway for every device on VLAN 10. I left the upstream gateway set to None because this is an internal network; setting one would make pfSense treat it like an internet connection.

![vlan10-assign](vlan10-assign.png)

### 3. Enable DHCP

Services → DHCP Server → DEVICES. Enabled DHCP with an address pool of 10.0.x.x – 10.0.x.x.

I kept the pool in the middle of the subnet on purpose. Addresses .2 – .99 are reserved for static mappings (devices that should always get the same IP), and .201 – .254 are left free for future use. Keeping reservations outside the dynamic pool prevents two devices from being assigned the same address, and makes it easy to tell at a glance which devices were placed deliberately and which connected on their own. DNS and gateway were left blank so pfSense hands out its own address for both.

![vlan-dhcp-pool](vlan-dhcp-pool.png)

## Firewall Behavior

Creating a VLAN doesn't open any access on its own. pfSense uses a **default deny** policy: every new interface blocks all traffic until a firewall rule explicitly allows it. A device that joins VLAN 10 will receive an IP address from DHCP, but it can't reach the internet or any other VLAN until I add rules permitting that traffic.

This is what makes segmentation effective. The VLANs separate the traffic, and the firewall rules decide what each VLAN is allowed to reach.

See [Firewall Rules](../firewall/rules.md) for the rules applied to each VLAN.

# Switch VLANs

This page covers the switch side of my VLAN setup on a Cisco Catalyst 3750 stack. pfSense routes between VLANs and enforces the firewall rules, but the switch decides which VLAN each device lands on.

The switch uses two types of ports:

- **Access ports** carry one VLAN and connect to a single device, like a PC or the camera hub. The device doesn't know VLANs exist; the switch assigns it based on the port.
- **Trunk ports** carry multiple VLANs over one cable, tagging each frame (802.1Q) so the other end knows which VLAN it belongs to. My trunks connect the switch to pfSense and to the U6 access point.

Unused ports are placed in a dead VLAN (999, UNUSED-BLACKHOLE) and shut down, so plugging an unknown device into an empty port gives it no network access.

## Starting Point

Before adding the new VLANs, I checked the switch's current state with `show interfaces trunk` and `show interfaces status`.

![vlan-999](vlan-999.png)

- **Fa2/0/1** is the 802.1Q trunk to pfSense. It only allowed VLANs 1 and 20, so the new VLANs (5 and 10) couldn't reach the switch yet.
- **Fa1/0/2** connects the U6 access point as an access port on VLAN 1. Every wireless device landed on the main LAN regardless of which Wi-Fi network it joined.
- **Fa1/0/14** connects the Reolink camera hub as an access port on VLAN 20.
- **All unused ports** are shut down and assigned to VLAN 999 (UNUSED-BLACKHOLE), so an unknown device plugged into an empty port gets no network access.

The switch runs IOS 12.2(55)SE12, the final release for the Catalyst 3750.

## Configuration Changes

### 1. Create VLANs 5 and 10

```
vlan 5
 name TRUSTED
vlan 10
 name DEVICES
```

The switch needs to know a VLAN exists before it can carry its traffic. The names match the pfSense interfaces, so it's clear which VLAN is which on both devices.

### 2. Allow the new VLANs on the pfSense trunk

```
interface Fa2/0/1
 description TRUNK-TO-PFSENSE
 switchport trunk allowed vlan add 5,10
```

The trunk to pfSense only allowed VLANs 1 and 20. I used `add` instead of replacing the list, because `switchport trunk allowed vlan 5,10` would have removed VLANs 1 and 20 and cut off both the main LAN and the cameras.

### 3. Convert the access point port to a trunk

```
interface Fa1/0/2
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 1
 switchport trunk allowed vlan 1,5,10,20
```

The U6 AP was on an access port, so every wireless device landed on VLAN 1 no matter which Wi-Fi network it joined. As a trunk, the AP can place each Wi-Fi network (SSID) on its own VLAN. The native VLAN stays at 1 so the AP's own management traffic remains untagged and reachable during the transition.

![vlan-switch-cmds](vlan-switch-cmds.png)

# Wireless (UniFi)

The Ubiquiti U6+ access point extends the VLANs to Wi-Fi. The AP doesn't route anything; it tags each SSID's traffic with a VLAN ID and sends it to the switch, and pfSense handles routing, DHCP, and firewall rules.

## Network to SSID Mapping

| SSID | Network | VLAN | Security |
|---|---|---|---|
| Main SSID (name hidden) | DEVICES | 10 | WPA2/WPA3 |

All wireless clients land on DEVICES. Admin access is wired-only (TRUSTED, VLAN 5), so no SSID maps to TRUSTED or LAN. I retired my second SSID after migrating everyone to DEVICES. Fewer SSIDs means less airtime overhead and a smaller attack surface.

![unifi-ssid-mapping](unifi-ssid-mapping.png)

## Creating a VLAN Network in UniFi
1. Settings → Networks → New Virtual Network
2. Router: **Third-party Gateway** (pfSense is the router)
3. VLAN ID: **10**
4. **DHCP Guarding:** enabled, with 10.0.10.1 (pfSense) as the only trusted DHCP server. This blocks rogue DHCP servers on the VLAN. If a device starts handing out addresses, the AP drops those replies, so clients can't be pointed at a fake gateway or DNS server.

![UniFi-DEVICES-network](UniFi-DEVICES-network.png)

## Creating the SSID
1. Settings → WiFi → Create New
2. Network: **DEVICES**
3. Security: WPA2/WPA3

## Problems & Fixes

![phone-connected-without-internet](phone-connected-without-internet.png)
![mistake(s) 2 grabbing the wrong IP address](ip-address-mistake.png)  ---> Corrected and grabbed the correct IP Address

- Symptom: Phone on 10.0.10.11 showed "Connected without internet."
- First issue: the phone had a leftover static gateway of 10.0.0.1 (LAN), which isn't reachable from the 10.0.10.0/24 subnet. Fixing it didn't restore internet.
- Root cause: No SSID was mapped to VLAN 10. The only Wi-Fi network was on UniFi's untagged Default network (LAN), so the phone's traffic landed on the LAN segment instead of VLAN 10 and never reached pfSense's DEVICES interface. This is why the DEVICES rules showed 0/0 B and nothing from 10.0.10.x appeared in the firewall log.
- Moved the main PC's port (Fa1/0/1) to VLAN 5 over an SSH session from that same PC. The session dropped mid-change, so `write memory` had to be run again after reconnecting.
- Lesson: Make port changes from a device on a different port (the ThinkPad on Fa1/0/13 was the backup), and always confirm the change was saved.

## Checkpoint

At this stage, the following was verified:

- [x] **pfSense** lists TRUSTED and DEVICES under Interfaces → Assignments, each with its own gateway (10.0.5.1 and 10.0.10.1).
- [x] **The switch** carries the new VLANs on both trunks. `show interfaces trunk` shows VLANs 1, 5, 10, and 20 allowed on Fa2/0/1 (pfSense) and Fa1/0/2 (access point).
- [x] **A device on VLAN 10** receives an address in 10.0.10.x with 10.0.10.1 as its gateway. Wi-Fi clients only reach VLAN 10 once an SSID is mapped to it; see [Wireless](#wireless-unifi).
- [x] **A device on VLAN 5** receives an address in 10.0.5.x but can't reach anything yet, because TRUSTED has no firewall rules. This is expected and confirms default deny is working.
- [x] **No existing devices were affected.** Everything on VLAN 1 still works normally.

If a device doesn't get an address, check that its switch port or Wi-Fi network is assigned to the right VLAN and that the trunk allows that VLAN.

## Summary

At this point, VLANs 5 (TRUSTED) and 10 (DEVICES) exist in pfSense with their own gateways and DHCP pools, alongside the existing VLAN 20 (CAMERAS). Each VLAN is its own isolated network, but by default it can't reach anything. pfSense blocks all traffic on a new interface until a rule allows it.

The next step is writing the firewall rules that decide what each VLAN can reach: internet access for everyone, management access only from TRUSTED, and no access between DEVICES, CAMERAS, and TRUSTED.

See [Firewall Rules](../firewall/rules.md) for the rules applied to each VLAN.

Next: [DHCP setup](../firewall/dhcp.md) → [Firewall rules](../firewall/rules.md)