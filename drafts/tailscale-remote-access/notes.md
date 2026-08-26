# Chapter 6 — Reaching the Homelab: Tailscale, SSH, and Agents That Phone Home (size: S)

**Hook:** "My laptop, my cluster, and my coding agents share one flat network. No port forwarding, no rented VPN, no public IP. And when the mesh silently dropped my home LAN off it, every health check stayed green."

## Where this sits in the series

Chapters 3-5 climbed to apps that need no server at all, but the homelab from chapter 2 still exists and still needs tending. This chapter answers how you (and your coding agents) reach that cluster from a phone on cellular without renting a VPN or opening a port.

It also sets up the next chapter. MagicDNS hands *.sammasak.dev queries to AdGuard, which returns private 192.168.10.x addresses. So how do services that never touch the public internet present real, browser-trusted TLS certificates? Chapter 7's answer: DNS-01 via Cloudflare and split-horizon DNS.

## What the reader learns

The reader learns how to get flat, secure remote access to a home network without port-forwarding or a cloud VPN, and why the access layer must live below the cluster. Teaching order:

1. **The failed first attempt.** A Tailscale Kubernetes operator, added and deleted the same day, because network fabric that depends on the cluster can't debug the cluster.
2. **The subnet-router pattern** as a ~85-line NixOS module: `services.tailscale` plus a oneshot that runs `tailscale up --advertise-routes`, SOPS authkey, ip_forward sysctls, firewall trust.
3. **DNS continuity.** MagicDNS forwards *.sammasak.dev to AdGuard so the same names work on and off LAN.
4. **Monitoring the router** with PrometheusRules and Grafana.
5. **The payoff.** Remote Claude Code agents on KubeVirt workstations that heartbeat a WorkspaceClaim annotation every 300s and get halted by the controller when idle.
6. **The war story.** An out-of-band `tailscale set` silently cleared the advertised route and a boot-only oneshot never restored it. Fixed by making the unit a recurring, idempotent timer.

The one mental model installed: declaring state once is not the same as enforcing it. Reconciliation loops belong at the host layer too, not just in GitOps.

## How-to skeleton

1. Create `modules/homelab/tailscale.nix`: enable `services.tailscale` with `useRoutingFeatures = "server"`, and expose options `homelab.tailscale.{enable, subnetRoutes (default = sam.profile.lanCidr), authKeyFile}`.
2. Store the Tailscale authkey SOPS-encrypted (`secrets/homelab/tailscale.yaml`) so it decrypts to `/run/secrets/tailscale-authkey` at boot. Never a plaintext key in the repo.
3. Add a systemd oneshot `tailscale-subnet-router.service` that waits for tailscaled, checks `.Self.Online` via `tailscale status --json | jq`, then runs `tailscale up --authkey=file:... --advertise-routes=192.168.10.0/24 --accept-routes --ssh`.
4. Enable kernel forwarding with `mkDefault` (`net.ipv4.ip_forward`, `net.ipv6.conf.all.forwarding`) and trust the `tailscale0` interface plus its UDP port in the firewall.
5. Wire the module into the homelab-server role (`modules/roles/homelab-server.nix` sets `homelab.tailscale.enable = true`) and `nixos-rebuild switch` the control-plane host.
6. Approve the advertised subnet route in the Tailscale admin console. The one manual human step the declarative config cannot do.
7. Keep DNS identical on and off LAN: point tailnet DNS at AdGuard Home (192.168.10.154) so *.sammasak.dev resolves to internal IPs through the routed subnet.
8. Monitor the router from the cluster: `tailscale-monitoring.yaml` PrometheusRule + Grafana dashboard shipped via Flux (and expect to rewrite the recording rules once, the `node_uname_info` join fix).
9. Let remote agents keep themselves alive: agent-heartbeat (`writeShellApplication`) annotates its WorkspaceClaim with `last-heartbeat-at` every 300s; the workspace controller halts VMs past `idleHaltAfterMinutes` (CRD default 120, including the never-heartbeated boot-failure case).
10. After the route-drift incident, convert the oneshot to a self-healing timer: `startAt = "*:0/15"`, `RemainAfterExit = false`, and an idempotent `tailscale set --advertise-routes=...` on the already-up path. And always SSH the Tailscale IP (100.x) from cellular, never the LAN IP.

## My thoughts (opinion angles)

- **Infrastructure layering conviction.** The Tailscale k8s operator was added and ripped out the same day (2026-02-11, commits 745c80d → a0c1608), and the 2026-02-25 design doc codifies why: remote access must survive the cluster being down, so it belongs in NixOS systemd, not in a HelmRelease. Tailscale is network fabric, not a workload.
- **Design docs are not contracts.** The deployed module deviates from the approved design (`--ssh` and `--accept-routes` instead of `--ssh=false`/`--accept-routes=false`; `subnetRoutes` vs `advertiseRoutes`) and the vault epic record honestly tables the deviations instead of retconning the doc. I value recorded drift over pretend fidelity.
- **The real lesson of the route-drift incident is a GitOps one.** A `RemainAfterExit=true` oneshot is "declared once, enforced never". One out-of-band `tailscale set` during the Cilium migration un-advertised the LAN for days while every health check stayed green. The fix (15-min idempotent timer) is a host-level reconciliation loop, the same philosophy as Flux one layer down.
  - **CAVEAT for the author:** the self-heal fix exists in the vault/memory record but is NOT in any committed branch of `modules/homelab/tailscale.nix` (main/homelab both still show the boot-only oneshot). Verify on lenovo's live checkout before publishing, and be honest in the post if it was applied live but never pushed.
- **Paranoia as practice.** Before implementing, a red-team pass produced a 12-assumption register with breakdown triggers (passkeys are beta with @passkey identity semantics; device approval ≠ node trust; Tailscale SSH lets any local OS user initiate). Publishing the assumptions table is my answer to "just trust the mesh VPN" content.

## How it actually happened (timeline)

- **2026-01:** nixos-config repo init; Lenovo laptop (the future subnet router) added as a managed host alongside the first homelab platform docs.
- **2026-02-11:** First attempt. homelab-gitops adds the Tailscale Kubernetes operator with the workstation fleet (745c80d), then removes it the same day (a0c1608, "remove Tailscale operator and remote access"), falling back to LAN-only access.
- **2026-02-25:** Tailscale remote-access design doc written (`docs/plans/2026-02-25-tailscale-design.md`). NixOS systemd subnet router on the control plane, explicitly no operator; 12-ticket epic opened in the vault.
- **2026-02-28:** Whole epic lands in one day. nixos-config 6a1928a "feat(homelab): add Tailscale subnet router for control-plane" + bc22d05 mkDefault sysctl fix; homelab-gitops gains the design doc commit, Tailscale monitoring/alerts and Grafana dashboard; all 12 tickets closed, tested from a phone.
- **2026-03-29:** Idle-shutdown hardening. Workspace controller learns to halt VMs that never send a heartbeat after becoming Ready (ad4c185), closing the crashed-agent leak.
- **2026-05-03:** Monitoring debt paid. Rejected Tailscale PrometheusRule fixed and recording rules rewritten using a `node_uname_info` join (f8a4d6a).
- **2026-07-07:** Route-drift incident. During the Cilium CNI migration an out-of-band EditPrefs cleared lenovo's advertised 192.168.10.0/24 route; the boot-only oneshot never re-advertised it and SSH-over-cellular to LAN IPs silently died for days. Self-heal timer fix devised (per vault memory; not yet visible in committed tailscale.nix, verify).
- **2026-07-11:** Sudo-less live recovery documented. Restoring the route via a privileged nsenter pod restarting `tailscale-subnet-router.service`, plus the standing rule: from cellular, SSH the Tailscale IP (100.92.248.59), never the LAN IP.

## Mined material

- Subnet router as a NixOS systemd service, not a k8s operator. Deliberate: remote access must survive the cluster being down.
- The tailscale.nix module: advertise-routes, IP forwarding, firewall, SOPS authkey.
- SSH over the tailnet from anywhere (phone over cellular included); gotcha: SSH the Tailscale IP, not the LAN IP.
- War story: the subnet-route drift incident. lenovo's advertised LAN route cleared out-of-band, SSH-over-cellular broke; fixed with a self-heal timer.
- Claude Code running remotely on provisioned workstations: heartbeat annotation every 300s, idle-shutdown after 30 min.
  - (Reconcile before publishing: the CRD default in the how-to skeleton says `idleHaltAfterMinutes` = 120; this earlier note says 30 min. Check the controller source.)
- Red-team assumptions table (from the vault review): passkeys beta, device approval ≠ trust. 12 assumptions with breakdown triggers.

## Inspiration & sources

- [How Tailscale works](https://tailscale.com/blog/how-tailscale-works) — Avery Pennarun (Tailscale). The canonical bottom-up explanation of Tailscale's architecture (WireGuard data plane + coordination server) that supplies the mental model the chapter's subnet-router setup builds on.
- [How NAT traversal works](https://tailscale.com/blog/how-nat-traversal-works) — David Anderson (Tailscale). The seminal deep-dive (Aug 2020) on hole-punching, STUN-alikes, and DERP relays that explains why SSH-over-Tailscale works from behind CGNAT/cellular. The "magic" the chapter demystifies.
- [Subnet routers (Tailscale Docs)](https://tailscale.com/kb/1019/subnets) — Tailscale (official docs). Canonical reference for the subnet-router pattern itself: advertise-routes, IP forwarding, SNAT behavior. The exact feature the chapter's NixOS unit implements declaratively.
- [Site-to-site networking (Tailscale Docs)](https://tailscale.com/kb/1214/site-to-site) — Tailscale (official docs). Official framing for bridging whole LANs through a tailnet without installing Tailscale on every device. The pattern that lets remote agents reach the entire homelab via one router node.
- [Tailscale on NixOS: A new Minecraft server in ten minutes](https://tailscale.com/blog/nixos-minecraft) — Xe Iaso (on the Tailscale blog). The closest prior art for declarative Tailscale on NixOS: `services.tailscale.enable` plus a tailscale-autoconnect systemd oneshot running `tailscale up -authkey`. The exact module shape the chapter extends into a subnet-router unit (confirmed the authkey-oneshot snippet is in this post).
- [Tailscale — NixOS Wiki](https://wiki.nixos.org/wiki/Tailscale) — NixOS Wiki (community). Documents the stock nixpkgs module's `services.tailscale.useRoutingFeatures` option and subnet-router/exit-node setup, the baseline the chapter contrasts its custom unit against (confirmed the page covers useRoutingFeatures and subnet routers).
- [Run Claude Code programmatically (headless mode, claude -p)](https://code.claude.com/docs/en/headless) — Anthropic (Claude Code docs). Current canonical doc for driving Claude Code non-interactively (`claude -p`, --allowedTools, permission modes). The mechanism behind the chapter's remote-agents-over-SSH section; note the docs now live at code.claude.com and frame `--dangerously-skip-permissions` as `--permission-mode bypassPermissions`, for isolated VMs only.
