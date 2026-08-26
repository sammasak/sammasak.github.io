# Chapter 7 — Real TLS Without a Public Server: DNS-01, Cloudflare, Split-Horizon DNS (size: S)

**Hook:** "Wildcard Let's Encrypt certs for services the internet can never reach. The green padlock does not require a public server, it requires a public zone."

## Where this sits in the series

Chapter 6 got you a flat private network into the homelab via a Tailscale subnet router, but every service still answered on a raw IP with a self-signed-cert warning. This chapter gives those unreachable-from-the-internet services real names and real green-padlock TLS.

It also closes the network layer of the series. With private reachability, real names, real certs, and a cloudflared tunnel deliberately parked at replicas:0, the itch remains: all this plumbing exists to reach servers, so what if the app needed no server at all? Enter Herman (chapter 8).

## What the reader learns

The reader learns how to get browser-green HTTPS on services the internet can never reach. Teaching order:

1. Why HTTP-01 validation structurally fails for private services. Let's Encrypt must reach port 80, and the whole point of this stack is that it can't.
2. DNS-01 mechanics. Ownership is proven by writing a TXT record into the public zone via the Cloudflare API, so issuance never touches your network.
3. The two-consumer pattern. One scoped Cloudflare token, SOPS-delivered twice, feeding cert-manager's ClusterIssuer in-cluster and NixOS security.acme (lego) on the host.
4. Split-horizon DNS. AdGuard Home rewrites *.sammasak.dev to the ingress LoadBalancer IP so public-looking hostnames resolve privately, identically on-LAN and over Tailscale.
5. The failure mode that bites twice. Cert renewal accidentally depending on the very DNS infra it secures (cluster DNS caching in Feb, MagicDNS to AdGuard loop in May), fixed both times by pinning validation to public resolvers.
6. Why the cloudflared tunnel sits at replicas:0.

The one mental model to install: your public DNS zone is the trust anchor, not your public IP. Prove ownership publicly, serve answers privately, and never let the certificate pipeline depend on the DNS it protects.

## How-to skeleton

1. Put your domain on Cloudflare and mint a scoped API token (Zone:DNS:Edit only); encrypt it with SOPS twice, as a k8s Secret (`cloudflare-api-token`) for cert-manager and via sops-nix to `/run/secrets/cloudflare-api-token` for the host.
2. Deploy cert-manager via Flux and define `letsencrypt-prod` + `letsencrypt-staging` ClusterIssuers with a dns01 cloudflare solver using `apiTokenSecretRef` (`clusters/homelab/infra/cert-manager-issuer.yaml`); always debug against staging first for rate-limit headroom.
3. Point cert-manager's DNS-01 propagation checks at public resolvers (1.1.1.1, 8.8.8.8) instead of cluster DNS, the 2026-02-08 fix (03b2e51); stale cluster-DNS caches otherwise block issuance forever.
4. Request the wildcard cert `*.sammasak.dev` via Ingress annotations referencing the ClusterIssuer, so every new service gets TLS by adding one Ingress resource.
5. On the NixOS DNS host, enable security.acme with `dnsProvider = "cloudflare"`, `credentialFiles` from sops-nix, and systemd ordering after `sops-nix.service` (`modules/homelab/acme.nix`).
6. Set `dnsResolver = "1.1.1.1:53"` plus extraLegoFlags `--dns.resolvers 8.8.8.8:53` so lego's SOA lookups bypass /etc/resolv.conf. Otherwise Tailscale MagicDNS (100.100.100.100) routes sammasak.dev to your own AdGuard, and renewal dies whenever AdGuard is down (d782db1, 2026-05-08).
7. Run AdGuard Home as a NixOS module with declarative rewrites: wildcard `*.sammasak.dev` to the ingress LB IP, plus explicit host rewrites for non-ingress boxes; set `mutableSettings = true` if External-DNS in the cluster writes rewrites at runtime.
8. Terminate DoT (port 853, Android Private DNS) and DoH in AdGuard using the host ACME cert: `SupplementaryGroups = ["acme"]`, ordering after the acme service, and `reloadServices = ["adguardhome.service"]` on renewal.
9. Compose with Tailscale (chapter 6): MagicDNS split DNS forwards sammasak.dev queries to AdGuard over the subnet route, so the same URLs work from the couch and from cellular, with zero public A records for internal services.
10. Verify the whole loop: `dig grafana.sammasak.dev` from LAN and tailnet (both return 192.168.10.203), check the browser padlock, then test renewal with AdGuard stopped. That last one is the circular-dependency regression test.

## My thoughts (opinion angles)

- DNS-01 is the sovereignty move: HTTP-01 demands the internet can reach you, and refusing that demand is the entire point of this stack. You prove ownership in the public zone while the services themselves stay invisible.
- Never let the certificate pipeline depend on the DNS infrastructure it secures. I was bitten twice by the same circular dependency (cert-manager via stale cluster DNS in Feb 2026, lego via MagicDNS to AdGuard in May 2026) and both fixes were identical: pin validation to public resolvers 1.1.1.1/8.8.8.8.
- `mutableSettings = true` in AdGuard is an accepted purity compromise: NixOS-declared rewrites merge in on startup and win, but External-DNS's runtime writes persist. Pragmatism over declarative absolutism, documented in the module comment.
- The cloudflared tunnel at replicas:0 is honest architecture: it crashlooped for 8+ days on placeholder credentials (TICKET-2026-05-07-oncall-004) before being scaled down, and it stays in git as a declared-but-unused escape hatch. Tailscale is the ingress, and public exposure is a decision I keep deliberately not making.

## How it actually happened (timeline)

- 2026-01: homelab-gitops bootstraps Flux + cert-manager; first stumble, "Remove ClusterIssuer until cert-manager CRDs exist" (CRD/apply ordering pain).
- 2026-02: First Let's Encrypt cert lands via cert-manager DNS-01 for Grafana (ef1753d, 02-04); ClusterIssuers with Cloudflare solver committed; host-level acme.nix + AdGuard Home DoT/DoH consolidated in nixos-config ("simplify homelab DNS+ACME config", 144a9aa, 02-06).
- 2026-02: First circular-DNS bite. cert-manager DNS-01 propagation checks moved to public DNS 1.1.1.1/8.8.8.8 because cluster DNS cached stale responses and blocked issuance (03b2e51, 02-08); TLS troubleshooting doc added the same day.
- 2026-03: External-DNS deployed with AdGuard Home webhook provider (24dba78, 03-01); AdGuard flips to mutableSettings so runtime rewrites persist (6845da6); per-service rewrites replaced by wildcard-via-ingress (2392e89).
- 2026-05: Second circular-DNS bite, host edition. lego renewal dies because /etc/resolv.conf points at MagicDNS 100.100.100.100 which routes sammasak.dev back to AdGuard; fixed with `dnsResolver = "1.1.1.1:53"` + fallback (d782db1, 05-08); same day AdGuard pinned to v0.107.74 for a schema mismatch and `*.sammasak.dev` repointed to Traefik at 192.168.10.203 (2595bcd).
- 2026-05: cloudflared tunnel added 05-06, discovered crashlooping for 8+ days on REPLACE_WITH_TUNNEL_ID placeholders, scaled to replicas:0 on 05-21 (83abc03, oncall-004); never provisioned since, by choice.
- 2026-06: AdGuard version pin dropped once nixpkgs ships v0.107.74 (56412b2, 06-07). The stack settles into quiet maintenance mode.

## Mined material

Original outline, preserved:

- DNS-01 over HTTP-01: certificate issuance without any public exposure
- Two consumers, one Cloudflare API token: cert-manager ClusterIssuer (in-cluster) and NixOS acme.nix (host-level), both SOPS-delivered
- The lego/MagicDNS resolver bug: renewal died because /etc/resolv.conf pointed at 100.100.100.100; explicit `dnsResolver = "1.1.1.1:53"` fix
- AdGuard Home rewrites: wildcard *.sammasak.dev → ingress IP; same hostnames resolve on-LAN and off-LAN (split horizon), DoT/DoH upstream
- How this composes with Tailscale (post 6): tailnet clients get LAN answers via the subnet route, no public A records for internal services
- cloudflared tunnel exists as a placeholder (replicas: 0) — deliberate non-use, worth one honest paragraph on why

## Inspiration & sources

- [Julia Evans (wizardzines) — How DNS Works (zine)](https://wizardzines.com/zines/dns/) — the mental model of resolvers, caching, TTLs, and record types that makes split-horizon DNS and TXT-record challenge debugging tractable in the first place.
- [Wolfgang's Channel — Quick and Easy Local SSL Certificates for Your Homelab!](https://www.youtube.com/watch?v=qlcVx-k-02E) — the canonical homelab pitch for this chapter's core move: real Let's Encrypt wildcard certs for private services via DNS-01, with zero ports open to the internet (companion post: notthebe.ee/blog/easy-ssl-in-homelab-dns01/).
- [Techno Tim — Wildcard Certificates with Traefik + cert-manager + Let's Encrypt in Kubernetes Tutorial](https://www.youtube.com/watch?v=G4CmbYL9UPg) — the exact stack the chapter builds on, cert-manager + Traefik + Cloudflare API-token DNS-01 on Kubernetes, including the staging-then-production issuer pattern (written guide: technotim.com/posts/kube-traefik-cert-manager-le/).
- [cert-manager project — cert-manager documentation: ACME DNS-01 (self-check and --dns01-recursive-nameservers)](https://cert-manager.io/docs/configuration/acme/dns01/) — upstream documentation of the propagation self-check that queries resolv.conf's resolvers, the exact circular-DNS/split-horizon renewal bug the chapter hits twice, and its recursive-nameservers escape hatch.
- [Let's Encrypt — Challenge Types](https://letsencrypt.org/docs/challenge-types/) — the authoritative explanation of why DNS-01 is the only path to wildcard certs and why it works for hosts never exposed publicly, the chapter's foundational justification (rate-limit docs at letsencrypt.org/docs/rate-limits/ motivate the staging issuer).
- [Xe Iaso & Avery Pennarun (Tailscale blog) — An epic treatise on DNS, magical and otherwise](https://tailscale.com/blog/magicdns-why-name) — explains the 100.100.100.100 MagicDNS resolver and Tailscale's split-DNS routing, the machinery behind the chapter's renewal-loop war story where the tailnet resolver hijacked the DNS-01 self-check.
- [Cloudflare Learning Center — What is DNS? | How DNS works](https://www.cloudflare.com/learning/dns/what-is-dns/) — the recursive-vs-authoritative resolver walkthrough from the same vendor whose API drives the chapter's DNS-01 automation; background reading that frames where the TXT record actually has to land.
