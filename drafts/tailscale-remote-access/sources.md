# Sources — tailscale-remote-access

- ~/nixos-config/modules/homelab/tailscale.nix — subnet router module
- ~/nixos-config/modules/homelab/sops.nix — Tailscale authkey secret
- ~/nixos-config/modules/programs/cli/claude-code/default.nix — remote agent + heartbeat
- ~/homelab-gitops/docs/plans/2026-02-25-tailscale-design.md — design doc, data flow
- ~/homelab-gitops/apps/workstations/controller/workspace-controller-script-configmap.yaml — idle shutdown
- ~/knowledge/homelab/tailscale-integration/tailscale-integration-plan.md — epic record
- ~/knowledge/homelab/tailscale-integration/tickets.md — 12 tickets, design decisions
- ~/knowledge/homelab/architecture/remote-access-assumptions.md — red-team review
- (memory: project-tailscale-subnet-route-drift) — the route-drift incident + self-heal timer
