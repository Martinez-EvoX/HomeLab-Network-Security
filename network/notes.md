# Network Segmentation

In this section, I break the flat LAN into separate VLANs so each group of devices gets its own network. Below is which devices go where, why, and how the Cisco switch is configured to support it.

## Why Segment?

Before this, every device (family phones, smart TV, cameras, lab servers) shared one network (10.0.0.0/24). If one device was compromised, it could reach everything else. Splitting devices into VLANs limits what each group can talk to.

## VLAN Plan

| VLAN | Name | Subnet | Devices |
|------|------|--------|---------|
| 5 | TRUSTED | 10.0.5.0/24 | Main PC, ThinkPad, management for switch, Proxmox, and AP |
| 10 | DEVICES | 10.0.10.0/24 | Family phones and laptops, smart TV, game console |
| 20 | CAMERAS | 10.0.20.0/24 | Reolink camera hub (live) |

## Switch Configuration

[alt text](image.png)


![VLANs on the Catalyst 3750](../diagrams/switch-vlans.png)

<!-- What each VLAN/port is for, trunk ports to pfSense and the AP -->

## Problems & Fixes

<!-- Fill in as you go -->

## What I Learned

<!-- Fill in at the end -->