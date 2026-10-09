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

![vlan10-creation](image-1.png)     

### 2. Assign and configure the interface

Interfaces → Assignments → add VLAN 10 as DEVICES, enable it, and set a static IPv4 address of 10.0.x.x/24.

Creating the VLAN only defines the tag. Assigning it turns it into a usable interface. The address 10.0.x.x becomes the default gateway for every device on VLAN 10. I left the upstream gateway set to None because this is an internal network; setting one would make pfSense treat it like an internet connection.

![vlan10-assign](image.png)

### 3. Enable DHCP

Services → DHCP Server → DEVICES. Enabled DHCP with an address pool of 10.0.x.x – 10.0.x.x.

I kept the pool in the middle of the subnet on purpose. Addresses .2 – .99 are reserved for static mappings (devices that should always get the same IP), and .201 – .254 are left free for future use. Keeping reservations outside the dynamic pool prevents two devices from being assigned the same address, and makes it easy to tell at a glance which devices were placed deliberately and which connected on their own. DNS and gateway were left blank so pfSense hands out its own address for both.

![vlan-dhcp-pool](image-2.png)

## Firewall Behavior

Creating a VLAN doesn't open any access on its own. pfSense uses a **default deny** policy: every new interface blocks all traffic until a firewall rule explicitly allows it. A device that joins VLAN 10 will receive an IP address from DHCP, but it can't reach the internet or any other VLAN until I add rules permitting that traffic.

This is what makes segmentation effective. The VLANs separate the traffic, and the firewall rules decide what each VLAN is allowed to reach.

See [Firewall Rules](rules.md) for the rules applied to each VLAN.

Next: [DHCP setup](dhcp.md) → [Firewall rules](rules.md)