# Sources — dns01-split-horizon-tls

- ~/nixos-config/modules/homelab/acme.nix — ACME + Cloudflare DNS-01 + resolver fix
- ~/nixos-config/modules/homelab/adguardhome.nix — DNS rewrites, DoT/DoH
- ~/homelab-gitops/clusters/homelab/infra/cert-manager-issuer.yaml — ClusterIssuer w/ DNS-01 solver
- ~/homelab-gitops/clusters/homelab/infra/cloudflared.yaml — the replicas:0 placeholder
- ~/homelab-gitops/README.md — on-LAN vs off-LAN access patterns
- ~/homelab-gitops/CLAUDE.md — split-horizon DNS, TLS/cert-manager sections
