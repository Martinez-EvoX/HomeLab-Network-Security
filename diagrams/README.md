# Network Diagrams


## Lab Topology

```mermaid
flowchart TD
        NET(("Internet")) --> ISP["ISP Modem"]
    ISP -->|WAN| NIC0

    subgraph BEELINK["Beelink Mini PC: Proxmox VE (pve01)"]
        NIC0["nic0 → vmbr0<br/>(no host IP)"] --> PF
        PF["pfSense VM<br/>Firewall · Router · DHCP · DNS<br/>Snort IDS · WireGuard"]
        PF --> NIC1["vmbr1 → nic1"]
        UNIFI["UniFi Controller LXC"] --- NIC1
    end

    NIC1 -->|"802.1Q trunk"| SW["Managed Switch<br/>port Fa2/0/1"]

    SW --> MGMT["Management LAN (untagged)<br/>10.0.0.0/24<br/>Switch .2 · Proxmox .3 · UniFi controller .5"]
    SW --> V5["VLAN 5: TRUSTED<br/>10.0.5.0/24<br/>Wired admin PCs"]
    SW --> AP["UniFi U6+ Access Point"]
    AP --> V10["VLAN 10: DEVICES<br/>10.0.10.0/24<br/>Household Wi-Fi + AP management"]
    SW --> V20["VLAN 20: CAMERAS<br/>10.0.20.0/24<br/>Reolink Home Hub"]
    SW --> V999["VLAN 999: Unused ports<br/>(no connectivity)"]

        VPN["Remote WireGuard Peers<br/>10.0.99.0/24<br/>ThinkPad = admin · Phone = viewer"] -.->|"encrypted tunnel, UDP 51820"| NET
```

## Traffic Rules at a Glance

| From | Can reach | Blocked from |
|---|---|---|
| TRUSTED (5) | Everything, including management | — |
| DEVICES (10) | Internet | Other VLANs, management |
| CAMERAS (20) | Internet (for push alerts), pfSense DNS/NTP | All private networks, pfSense GUI |
| VPN admin (ThinkPad) | pfSense, Proxmox, UniFi, cameras | — |
| VPN viewer (phone) | Cameras, DNS | Management |