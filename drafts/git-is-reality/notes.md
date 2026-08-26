# Chapter 2 — Git Is Reality: Flux + k3s on NixOS Bare Metal (size: S — draft exists!)

**Hook:** "Git push is my only deployment command. Not kubectl apply, not helm upgrade, not SSH. If it's not in git, it doesn't exist, and I learned the hard way that this guarantee cuts both ways."

A near-complete draft already exists: `~/knowledge/content/drafts/blog-post-3-git-is-reality.md`.
Start from that, refresh against current cluster state, add war-story sidebars.

## Where this sits in the series

**From chapter 1:** Chapter 1 ended with every machine's OS declared in one flake. This chapter asks what happens when those machines must run services, and extends the same declare-don't-tweak discipline from the OS up into a Kubernetes cluster, where `git push` becomes the only deployment command.

**Sets up chapter 3:** After building a whole cluster to serve apps, the itch is that some apps are just static files. The next chapter ships a full Rust application with zero servers at all, as WASM on free GitHub Pages, a thread already visible here in the herman-web static-bundle deploys.

## What the reader learns

The reader learns pull-based GitOps from the ground up, on hardware they own. In order:

1. **The two-repo split.** nixos-config declares the What (hosts, k3s server and agent roles), homelab-gitops declares the Where (everything running on the cluster).
2. **Bootstrapping Flux from a NixOS module.** Even the GitOps operator itself is declared, not hand-installed.
3. **Layered Kustomizations with dependsOn ordering.** flux-system → infra → metallb-config/keda/apps/workstations, and the 5–10 minute reconcile loop that keeps them converged.
4. **SOPS + age.** Secrets live encrypted in the same auditable history, keys derived from host SSH keys and never committed.
5. **Ingress and auth as declared patterns.** Traefik v3 plus Authentik forward-auth, patterns A/A+/B.
6. **The golden-image pipeline.** Closes the loop from flake to running VM.

War-story sidebars (EROFS crash, Cilium migration data loss, addon-GC storage-class deletion) teach the limits: reconciliation restores declared state, not data or hand-clicked config.

**The one mental model installed:** the cluster is a disposable materialized view of git. Anything not in git doesn't exist, and that guarantee cuts both ways.

## How-to skeleton

1. **Declare k3s in nixos-config:** a homelab-server role for the control plane and a homelab-agent role for workers (services.k3s + extraFlags), including firewall trust for CNI interfaces. The same flake from chapter 1 grows a cluster role.
2. **Bootstrap Flux declaratively:** modules/homelab/flux.nix installs the Flux CLI and runs `flux bootstrap github` as part of the homelab-server role, so the GitOps operator itself is in the flake.
3. **Structure homelab-gitops as clusters/homelab** with six layered Flux Kustomizations enforcing dependency order: flux-system → infra → metallb-config / keda / apps / workstations.
4. **Deliver platform services as HelmRepository + HelmRelease CRDs** in the infra layer: MetalLB (pool 192.168.10.200-210), Traefik v3, cert-manager, kube-prometheus-stack, Loki/Promtail, Harbor.
5. **Encrypt secrets with SOPS + age:** .sops.yaml declares dual-scope recipients (homelab + claude) with keys derived from host SSH keys. Commit `*.secret.yaml` encrypted; Flux's kustomize-controller decrypts via the sops-age Secret. Write plaintext at the repo path then `sops -e --in-place`, never from /tmp.
6. **Deploy apps as plain Kustomize directories** `apps/<name>/` (namespace, deployment, service, ingress). No Helm needed for your own workloads.
7. **Gate every web app** with Traefik v3 IngressRoute + Authentik forward-auth middleware, choosing Pattern A / A+ / B per service.
8. **Ship VMs the same way:** `just build` produces a qcow2, pushed to Harbor as a containerDisk OCI image, booted by KubeVirt when a WorkspaceClaim appears in git.
9. **Verify the loop:** `flux get kustomizations`, then delete a resource by hand and watch Flux recreate it. Drift is a bug the system fixes itself.
10. **Add the guardrails the incidents taught:** digest-pin stateful images, strategy=Recreate for RWO PVCs, pg_dump backup CronJobs before any migration, and mount PVCs at the actual PGDATA path.

## My thoughts (opinion angles)

- **Flux over ArgoCD is a single-operator call.** ADR-001's option table rejects Argo's rich UI as dead weight in a lab with one human. Pull-based reconciliation plus built-in SOPS decryption beats ecosystem size when nobody is looking at a dashboard.
- **"If it's not in git, it doesn't exist" cuts both ways.** The Cilium-migration postmortem proved Flux restores declared state but not data: 24 hand-built Authentik SSO integrations and a Postgres with an ephemeral PGDATA mount were annihilated because they were never in git, and no backup existed.
- **Owning both the OS and the cluster means owning their interaction bugs.** The 2026-06-15 EROFS crash-loop was NixOS's read-only /nix/store manifest symlinks colliding with k3s 1.35.5's manifest-staging write. A bug that exists only at the NixOS-x-k3s seam, fixed by a preStart script installing writable copies.
- **The two-repo split (What vs Where) follows the reconciliation actors, not taste.** nixos-rebuild converges hosts, Flux converges the cluster. Merging them would couple two loops with different cadences and blast radii.
- **Big-bang migrations under "we don't care about downtime" are a legitimate solo-operator luxury.** But the real price is latent failures surfacing at once. The learned guardrails (digest-pinned stateful images, Recreate strategy on RWO PVCs, backup CronJobs) are all now commits, which is the point.

## How it actually happened (timeline)

- **2025-10:** homelab-gitops init. Flux v2.7.2 component manifests wired to clusters/homelab, and the very first SOPS commit (Grafana admin creds via existingSecret): secrets were encrypted in git from week one.
- **2026-01:** nixos-config init (desktop-first: Hyprland, Stylix, roles refactor) and a Flux re-bootstrap in homelab-gitops (v2.7.5, sync manifests, fixed age keys, explicit HelmRelease namespaces and dependency ordering).
- **2026-02:** the cluster gets real. MetalLB LoadBalancer pool, cert-manager Let's Encrypt TLS, Loki+Promtail, Harbor replaces Docker Registry v2, KubeVirt workstation fleet lands. nixos-config grows the homelab-agent k3s role and Colmena multi-machine deploys.
- **2026-03:** ADR-001 formally accepted (2026-03-31). Flux v2 over ArgoCD/Helm-only/raw-kubectl, six layered Kustomizations codified. The architecture was written down months after it was running.
- **2026-04:** Authentik SSO built as declared manifests. Namespace with baseline PSS, dedicated Postgres, SOPS-encrypted credentials.
- **2026-05:** Traefik v3 deployed alongside ingress-nginx then cut over 2026-05-04 (ADR-011). Forward-auth middleware rolled out to Grafana/Ollama. CVE-2026-44774 drives an in-git upgrade to v3.6.17.
- **2026-06:** the 2026-06-15 EROFS incident. The 26.05→26.11 NixOS channel jump crash-loops the k3s control plane for ~16h (read-only /nix/store manifest symlinks vs k3s 1.35.5 staging). Fix-forward lands as a preStart script in nixos-config PR #8.
- **2026-07:** big-bang Flannel→Cilium 1.19.5 + Hubble migration (2026-07-06/07) succeeds but triggers the Authentik Postgres data loss and cluster-wide local-path StorageClass loss postmortem. msi worker decommissioned 2026-07-21, leaving the 2-node topology the post should describe.

## Mined material

### Outline

- Two-repo split: nixos-config = the What (hosts), homelab-gitops = the Where (cluster state)
- Layered Kustomizations with dependency ordering; 5–10 min reconcile loop
- SOPS + age: secrets in git, keys derived from host SSH keys, dual scopes (homelab + claude)
- Traefik v3 + Authentik forward-auth patterns A/A+/B
- Golden image pipeline: `just build` qcow2 → Harbor containerDisk → KubeVirt
- War stories as inline sidebars (NOT a separate post): cilium migration data loss
  (ephemeral volume), k3s 26.05→26.11 EROFS crash (16h outage), storage-class deletion
  by addon-GC. Link full postmortems from the vault.

### Cluster facts (verify before publishing)

- 3 nodes: lenovo-21CB001PMX (control-plane), acer-swift (primary worker), msi-ms7758
  (DECOMMISSIONED 2026-07-21 — dead >57d; adjust the story accordingly)
- MetalLB pool 192.168.10.200-210, Traefik LB at .203
- Cilium 1.19.5 + Hubble since July 2026 (replaced Flannel)

## Inspiration & sources

- [Alexis Richardson (Weaveworks): GitOps — Operations by Pull Request](https://medium.com/weaveworks/gitops-operations-by-pull-request-14e8b659b058) — the August 2017 post that coined GitOps, Git as the single source of truth with drift detection and reconciliation via Weave Flux, the direct intellectual ancestor of the chapter's "Git is reality" thesis (original weave.works URL is dead; this Medium mirror is the canonical surviving copy).
- [Flux CD project (CNCF): Flux bootstrap for GitHub (Flux documentation)](https://fluxcd.io/flux/installation/bootstrap/github/) — the official doc for `flux bootstrap github`, the exact self-managing install pattern (Flux controllers syncing their own manifests from the repo) that the homelab cluster uses.
- [Techno Tim: The FASTEST way to deploy apps to Kubernetes - GitOps with FLUX](https://www.youtube.com/watch?v=PFLimPh5-wo) — the most-watched beginner introduction to Flux on a k3s homelab (May 2022), represents what the target audience already believes about kubectl/Ansible-driven homelabs and is the natural on-ramp this chapter extends (companion write-up: technotim.com/posts/flux-devops-gitops/).
- [Jeff Geerling: Raspberry Pi Cluster Episode 3 - Installing K3s Kubernetes on the Turing Pi](https://www.jeffgeerling.com/blog/2020/installing-k3s-kubernetes-on-turing-pi-raspberry-pi-cluster-episode-3/) — Geerling's bare-metal k3s install driven entirely by an Ansible playbook is the perfect foil for the chapter's "continuous reconciliation over one-shot playbooks" argument (his wider Kubernetes 101 series covers GitOps in episode 9).
- [Mischa van den Burg: The Kubernetes Homelab That Prints Job Offers - 2025](https://www.youtube.com/watch?v=WfDwFvl5XBo) — his "homelab as your DevOps portfolio" framing, a fully Flux-GitOps'd cluster on cheap hardware as a recruiter-visible public artifact, pairs directly with the chapter's thesis that the Git repo IS the cluster.
- [Ryan Yin (ryan4yin): ryan4yin/nix-config — NixOS config for desktops and homelab servers (KubeVirt VM workflow)](https://github.com/ryan4yin/nix-config) — the vault's workstation-fleet commit cites the "ryan4yin pattern", verified against the vault (kubernetes/kubevirt-image-pattern.md) to be this repo's KubeVirt HTTP+DataVolume image-import workflow (see its Virtual-Machine.md), i.e. Nix-built VM images delivered declaratively into the cluster; credit this repo rather than his NixOS & Flakes book.
- [Devin Buhl (onedr0p) / Home Operations community: onedr0p/cluster-template — Talos Kubernetes cluster template with Flux for GitOps](https://github.com/onedr0p/cluster-template) — the template that defines the Flux-homelab mainstream (and spawned kubesearch.dev's index of thousands of public home-ops repos), the reference point against which the chapter positions its hand-built NixOS/k3s cluster.
