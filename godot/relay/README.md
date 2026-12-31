# Running the Dead Silly relay

Checked 30 December 2026. For 0.1.1 use the loopback Node service for one friends-only playtest. The same [room rules](worker.js) also run on workerd. Keep [the shipped URL](../data/online.json) empty. The server name is supplied privately at runtime. No player installs a helper.

## Start, stop and test on Linux

Run commands from the Godot directory. This machine needs systemd user services with lingering, bubblewrap with unprivileged user namespaces, Landlock TCP policy support (Linux 6.7+ on x86-64 or arm64), Node 22.22+, npm, system Python 3 with Pillow and cryptography, and the existing private Explorer on the host's Tailscale IPv4 address. The supervisor reads that address using `tailscale ip -4`. It never edits Tailscale. If that address is unavailable at boot, systemd will retry. A Tailscale IP change requires restarting the service.

```sh
relay/check.sh
relay/serve.sh probe
RELAY_PROXY=tailscale relay/serve.sh start
relay/serve.sh status
relay/serve.sh logs
relay/serve.sh stop
```

Start installs a private user unit and enables it at boot. Running start again restarts the relay and ends any active room. Stop also disables boot startup. Use `systemctl --user restart dead-silly-relay.service` to clear a stuck room without changing the selected proxy. The listener is always IPv4 loopback port 8405. A local service can already be reachable through an existing proxy rule. Review that separately before starting. The tests here used an isolated test inbox. A normal start can forward real notes to the existing Explorer.

Use exactly one trusted upstream mode. The default `tailscale` requires a single X-Forwarded-For value. For a named Cloudflare Tunnel use `RELAY_PROXY=cloudflare relay/serve.sh start`, which requires CF-Connecting-IP. Use `RELAY_PROXY=none` for a direct loopback test. This last mode ignores headers and shares a single rate bucket. In proxy modes missing or ambiguous addresses are rejected. Any process on the same machine can imitate the proxy. Keep loopback private. The public game and note paths can be either `/` and `/note`, or `/relay` and `/relay/note` for a prefix-preserving proxy.

For direct local game tests against a service started in none mode, run `relay/check.sh ws://127.0.0.1:8405` or start two copies with `godot --path . -- --relay=ws://127.0.0.1:8405`. The [local Worker fixture](local.js) below is independent. Stop the service before using the same port for that fixture.

## Private invitation

1. Give the first host the public hostname, optional port and optional mount, for example `play.example.org` or `play.example.org:10000/relay`. No scheme is needed. Use the same spelling and mount for everyone. Enter it under **Settings → Online address** or **Invite friends**. Save authorizes future reports to that address.
2. **Host a game → Invite friends → Copy** puts one word on the clipboard, starting with `DEADSILLY-`. It holds the address and the code, mixed so that nobody reads the address by accident. This is no protection: the game's source shows how to undo it. A line such as `play.example.org/K7MP-3R8X`, typed by hand, works too. The lobby shows only the code. Share privately. A guest chooses **Join game → Paste → Let me in**. For an unfamiliar server the game asks for confirmation, without showing its name. Only a completed game admission and state update save a guest's new server. After that, a bare code works and the guest can also host. Use **Settings → Online address → Forget** to clear it.
3. A changed tunnel requires one fresh full invitation or a Settings change. The new endpoint can receive saved reports after the join. Confirm the name independently before accepting. A public address is visible to invitees, clipboard history, DNS and TLS providers. Keep it out of public screenshots and support messages.

## Option A — use an existing public Tailscale Funnel

The [Funnel restrictions](https://tailscale.com/docs/features/tailscale-funnel) apply to the whole hostname and port. Verify **before** changing anything that 10000 already has a public Funnel, its root should remain public, and neither /relay nor its children are taken. Record the existing status privately for comparison. Never convert a private Serve port just to add a path. The following are proposed operator commands. They were not run in this checkout.

```sh
tailscale funnel status
tailscale funnel --bg --https=10000 --set-path=/relay http://127.0.0.1:8405
tailscale funnel status
```

Check the prior root and the new WebSocket independently from outside. Give the host the existing public DNS name followed by `:10000/relay`. To remove only this mount, keep the explicit path on the off command.

```sh
tailscale funnel --https=10000 --set-path=/relay off
tailscale funnel status
```

Never run a blanket reset. The [CLI reference](https://tailscale.com/docs/reference/tailscale-cli/funnel) and installed [v1.106.6 removal code](https://github.com/tailscale/tailscale/blob/v1.106.6/cmd/tailscale/cli/serve_v2.go#L1578-L1607) show the distinction. [Funnel permission is per host and port](https://github.com/tailscale/tailscale/blob/v1.106.6/ipn/serve.go#L476-L520). The [proxy strips the mount](https://github.com/tailscale/tailscale/blob/v1.106.6/ipn/ipnlocal/serve.go#L1305-L1321), handles the [exact-match case](https://github.com/tailscale/tailscale/blob/v1.106.6/ipn/ipnlocal/serve.go#L999-L1022) and [sets X-Forwarded-For from connection metadata](https://github.com/tailscale/tailscale/blob/v1.106.6/ipn/ipnlocal/serve.go#L1159-L1186). Go's [ReverseProxy](https://pkg.go.dev/net/http/httputil#ReverseProxy) rewrites forwarding headers and supports the HTTP upgrade. Expect WebSockets to work. Only a real Funnel test can confirm it here. TLS ends on the host. Public users learn the device DNS name. Bandwidth limits are non-configurable and the [Personal plan](https://tailscale.com/pricing?plan=personal) is for non-commercial use. Review the [AUP](https://tailscale.com/tailscale-aup) and [terms](https://tailscale.com/legal/terms). Stop if the traffic is burdensome. No guaranteed game throughput was found.

## Option B — keep the Namecheap registration and use a named Cloudflare Tunnel

A free [full DNS setup](https://developers.cloudflare.com/dns/zone-setups/full-setup/setup/) changes authoritative nameservers. Registration and renewal remain at Namecheap. Keeping Namecheap authoritative and using [partial CNAME setup](https://developers.cloudflare.com/dns/zone-setups/partial-setup/) requires Business or Enterprise. A bare CNAME to a tunnel ID is insufficient.

1. **Back up the old zone before touching nameservers.** Record the old nameserver set, DNSSEC/DS state and TTLs. Export or copy every record from the current DNS host. In Namecheap BasicDNS check **Domain List → Manage → Advanced DNS** including Host Records and Mail Settings. Include **MX priorities, mail hosts, SPF, DKIM selectors, DMARC, autodiscovery, verification TXT, SRV, CAA, delegated NS**, web hosts, forwarding and wildcard records. Namecheap mail or URL forwarding may depend on their DNS service. Arrange equivalents first. Confirm an administrator can recover email independently.
2. Add the domain in Cloudflare using **Onboard a domain** and Free. Review **DNS → Records** against the backup. The [quick scan](https://developers.cloudflare.com/dns/zone-setups/reference/dns-quick-scan/) can miss records. Copy every missing record. Keep existing hosts DNS-only for the migration, especially mail. Avoid pre-existing records on the new play hostname. Verify the new authoritative answers directly before switching.
3. If DNSSEC is enabled, remove the old DS through the registrar, wait for it to expire and verify its absence before changing providers. Follow [Cloudflare DNSSEC guidance](https://developers.cloudflare.com/dns/dnssec/) and [Namecheap's DS instructions](https://www.namecheap.com/support/knowledgebase/article.aspx/9722/223/). Copy the two assigned Cloudflare nameservers. At [Namecheap](https://www.namecheap.com/support/knowledgebase/article.aspx/767/10/how-to-change-dns-for-a-domain/) choose **Domain List → Manage → Nameservers → Custom DNS**, enter those two servers and save with the checkmark. Keep the old zone intact while caches expire. Wait for Active. Test web, inbound and outbound mail and all mail authentication. Enable DNSSEC on Cloudflare only after delegation works, then publish the new DS and verify it.
4. In [Networking → Tunnels → Create Tunnel](https://developers.cloudflare.com/tunnel/get-started/), choose a name and save the connector token in a private file outside the checkout. Use a dedicated connector on the Linux host. No token in command arguments or the game. Run `RELAY_PROXY=cloudflare relay/serve.sh start`. In **Networking → Tunnels → your tunnel → Routes → Add route → Published application**, select the play subdomain, no path, service HTTP, URL `127.0.0.1:8405`. Add the route. Restrict this connector to this one application. Do not publish the Explorer or a private network. Wait for the certificate and use only the public hostname in the game.
5. **Connector isolation is separate operator work.** Use a dedicated unprivileged system service with no home access, read-only system files, private temporary storage, no new privileges, no capabilities, resource limits and a read-only token credential. Have the administrator enforce an outbound allowlist for that service identity before activation. Permit only the relay's loopback TCP 8405, required resolver access and [Cloudflare edge destinations](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/configure-tunnels/tunnel-with-firewall/) on TCP 7844 for HTTP/2. Deny other local, LAN, tailnet and IPv6 routes. Test those restrictions from that identity. Inside that service the [token-file invocation](https://developers.cloudflare.com/tunnel/reference/run-parameters/) is `cloudflared tunnel --no-autoupdate --protocol http2 run --token-file "$CREDENTIALS_DIRECTORY/tunnel-token"`. This connector and firewall policy have not been installed or tested.
6. Test WebSocket upgrade, full play, disconnection, a small note and address rate limits from outside. [WebSockets are included on all plans](https://developers.cloudflare.com/network/websockets/). The initial upgrade passes the edge checks. Idle connections may time out and edge updates can terminate active connections. The game's four-second heartbeat helps with idle timeouts. No numeric sustained Free game allowance or service guarantee was found. TLS ends at Cloudflare. Use only the [CF-Connecting-IP header](https://developers.cloudflare.com/fundamentals/reference/http-headers/) from the dedicated upstream, with client-IP transforms disabled and no intervening Worker. Free Tunnel and a DNS zone do not consume the optional Worker's Durable Objects allowance. Review [terms](https://www.cloudflare.com/terms/) on proxy services and [CDN limits](https://www.cloudflare.com/service-specific-terms-application-services/) on large files and disproportionate media before public use. This is an application protocol, restricted to room members and a bounded note endpoint. No vendor approval for this workload is implied.
7. **Rollback.** Remove the tunnel's published route and its play DNS record, stop the connector and revoke its token. Return to the previous relay mode and circulate a new full invitation. To undo DNS migration, first reconstruct and verify the old provider's zone including changes made since cutover. If using Cloudflare DNSSEC, remove its DS at the registrar and wait out the TTL. Restore the recorded nameservers or BasicDNS at Namecheap. Keep both zones serving until propagation finishes. Recheck mail and web, then restore DNSSEC using the active provider's DS. A tunnel rollback alone does not require reversing DNS.

## Optional Worker alternative

The Worker can relay gameplay if the Linux host is retired. Its local Miniflare fixture tests the same room logic. The Worker currently has no private Explorer note broker. Reports fall back to a verified owner or stay queued. Use a private operator file holding the WSS origin in `~/.config/dead-silly/worker-origin` for the Worker reset command.

### Test the Worker locally

From the Godot directory with Bash, Node 22.22 or newer and npm, run the following commands. Players need none of these tools.

```sh
relay/check.sh
(cd relay && node local.js 8405)
```

Leave the second command running. In another terminal run either scenario, then stop the local service with Ctrl+C.

```sh
godot --path . -- --scenario=online --relay=ws://127.0.0.1:8405 --res=1600x900
godot --path . -- --scenario=dev_guest --map=classic --relay=ws://127.0.0.1:8405 --res=1600x900
```

The first command in the first block installs locked dependencies if needed and uses Miniflare on loopback port 8408. It covers admission, controls, reconnects, expiry, isolated destinations, reset authorization and daily cutoff. The local override accepts only the IPv4 loopback address and an explicit port. Start two normal copies with the override to play manually. No deployment, login or real owner key is needed for the scenarios.

### Worker deployment by the operator

Do this only after deciding to turn the public service on. Cloudflare instructions checked 30 December 2026. The exact account flow and reduced token permissions still need a live test.

1. Create a [Cloudflare account](https://dash.cloudflare.com/sign-up), verify email and keep **Workers Free**. Set up two-factor authentication. No domain or paid subscription is needed. In **Workers & Pages** look for **Your subdomain** and register one if prompted. **Change** lets you choose a public, non-personal name. See [workers.dev routing](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/).
2. In [My Profile → API Tokens](https://dash.cloudflare.com/profile/api-tokens), select **Create Token → Edit Cloudflare Workers → Use template**. Under **Account Resources**, select **Include → Specific account** and the playtest account. Keep **Account → Workers Scripts → Edit** and **Account → Account Settings → Read**, **User → User Details → Read** and **User → Memberships → Read** for account discovery. Remove Zone Workers Routes, KV, R2 and Tail. No custom route, database token or DNS permissions are needed. Use a short expiry. Select **Continue to summary → Create Token**. See [template permissions](https://developers.cloudflare.com/fundamentals/api/reference/template/) and [Workers roles](https://developers.cloudflare.com/workers/authorization/workers/). The person issuing this token needs account-level permission to create Workers. Use a separate playtest account if there are unrelated Workers.
3. Save just the token in a private file **outside this checkout**, accessible only to its owner. Use a secret-file prompt or a password manager. Keep it out of shell history, chats, screenshots and releases. From the Godot directory run

```sh
relay/deploy.sh "$HOME/.config/dead-silly/cloudflare-token"
```

If Wrangler needs to distinguish accounts, set `CLOUDFLARE_ACCOUNT_ID` in the operator's shell only. The script installs pinned dependencies and runs local checks before reading the token. It generates a separate random reset credential in `$XDG_CONFIG_HOME/dead-silly/relay-reset` (default `~/.config/dead-silly/relay-reset`), [deploys](https://developers.cloudflare.com/workers/wrangler/commands/workers/) and pipes that credential into [a Worker secret](https://developers.cloudflare.com/workers/configuration/secrets/) named `RESET_TOKEN`. Room reset is disabled until that secret is set. Revoke the deployment token when done. Keep the reset file private.

4. Take the printed HTTPS **origin**, change the scheme to WSS, remove the trailing slash, then run the following against your own idle service. Substitute the public subdomain you chose.

```sh
relay/check.sh wss://dead-silly-relay.YOUR-SUBDOMAIN.workers.dev
```

Use the actual lowercase name. This creates a temporary room, exercises the common service tests and leaves it. It skips administrative reset, quota and expiry tests on live services. A busy room or repeated tests from one address may be rejected. Wait a minute between attempts. Give the host the tested address privately. Keep the shipped field empty. Never put account credentials in game data. Build a test release, try Windows and Linux from separate networks, and verify Cloudflare usage before distributing to friends.

### Worker cost and rollback

- No admin UI is exposed. Run `relay/reset.sh` from the deployment machine to end **all** rooms and release the slot immediately. It reads the private worker-origin file and the local reset file. Rotating the secret requires replacing the reset file and redeploying. Reset preserves daily use and address limits. A stranger may occupy a room again.
- `ROOM_LIMIT` in [worker.js](worker.js) can be changed to 3 and redeployed. All rooms share the same daily budget. Stay at one on Free. Check the dashboard for **Durable Objects** usage and **Workers & Pages → dead-silly-relay → Metrics**. Raw message counts differ from billed requests. At full load, expect about 5,715 request equivalents per 15 minutes plus upgrades. Compare billed usage on an otherwise idle account. A first test needs to establish whether the free cutoff uses that same ratio.
- [Free](https://developers.cloudflare.com/durable-objects/platform/pricing/) is projected at $0 for one four-hour night per UTC day. The relay estimates 95,000 daily request equivalents, saving usage once per minute. On exhaustion it closes rooms and refuses new ones until midnight UTC. Service quotas may stop play earlier. External abuse and other Workers share account allowances. The counter is approximate and cannot limit the provider's bill on a paid plan.
- Deploy only between games. Live rooms, grants, address limits and bans are memory-only. A process restart or deployment can end matches. The usage checkpoint is the only durable record. No application logging of IPs, invite codes, credentials, chat or pictures. The provider still sees connection metadata and traffic.
- To undo a code change use **Workers & Pages → dead-silly-relay → Deployments**, select the last known good deployment and **Rollback**, or authenticate locally and use `cd relay && ./node_modules/.bin/wrangler rollback VERSION_ID`. Keep the same binding and migration. Verify reset still works. [Rollback limits](https://developers.cloudflare.com/workers/configuration/versions-and-deployments/rollbacks/) apply to Durable Object migrations. For the first deployment or an emergency, remove the workers.dev route under **Settings → Domains & Routes**, close rooms before removing the route if possible, and have players forget the old address in Settings. This leaves solo and LAN available. Revoke compromised credentials immediately.
