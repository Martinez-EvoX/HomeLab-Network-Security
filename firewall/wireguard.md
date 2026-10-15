## Dynamic DNS (Prerequisite)

To connect to the VPN from outside the house, devices need to know my home's public IP. My ISP assigns the WAN address by DHCP, so it can change after outages or modem reboots. Dynamic DNS gives the network a fixed name that always points at the current IP.

**Confirmed the WAN IP is reachable first.** The IP shown on pfSense's WAN interface matched the IP seen by an outside lookup site. That means the ISP isn't using CGNAT, so incoming VPN connections can reach the firewall directly.

### Setup

I used **DuckDNS**, a free Dynamic DNS provider:

1. Created a subdomain on duckdns.org, which gives an account token used to authenticate updates.
2. pfSense's built-in Dynamic DNS client didn't list DuckDNS, so I set it up as a **Custom** entry with the DuckDNS update URL.
3. The built-in client failed (see Problems & Fixes), so I replaced it with a scheduled job using the **Cron** package:

```
*/5 * * * *  root  /usr/local/bin/curl -s "https://www.duckdns.org/update?domains=<subdomain>&token=<token>&ip="
```

Every 5 minutes, pfSense sends an update to DuckDNS. With `ip=` left empty, DuckDNS uses the address the request came from, which is the WAN IP. If the ISP changes the IP, the name catches up within 5 minutes.

### Verification

- Running the update command manually returned `OK` followed by `NOCHANGE`, so the token and domain are accepted and the record is already current.
- `nslookup <subdomain>.duckdns.org` from the admin PC returned the WAN IP, with the lookup answered by pfSense's DNS resolver.

The subdomain and token stay out of this repo. Together they point directly at my home network.

## Problems & Fixes

**Built-in Dynamic DNS client couldn't update DuckDNS**
- Symptom: The client never showed green. The system log showed "There was an error trying to determine the public IP for interface - wan" on every update attempt.
- Ruled out: The WAN has a real public IP (no CGNAT), the Check IP service was enabled, and Check IP Mode was set to Never.
- Fix: Disabled the built-in client and replaced it with a cron job that calls DuckDNS's update URL directly.
- Lesson: The log showed the client was failing before it ever contacted the provider. Instead of fighting the broken step, I replaced it with a simpler method that skips that step entirely.