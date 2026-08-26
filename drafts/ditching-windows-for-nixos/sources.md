# Sources — ditching-windows-for-nixos

- ~/nixos-config/flake.nix — 53-line entrypoint, collectFlakeModules recursion
- ~/nixos-config/flake-modules/40-outputs-nixos.nix — role → module mapping, HM injection
- ~/nixos-config/hosts/acer-swift/configuration.nix — WiFi self-heal saga documented inline
- ~/nixos-config/hosts/msi-ms7758/configuration.nix — dual-boot Windows, GRUB TOML quirk
- ~/nixos-config/modules/homelab/nixos-rebuild-trigger.nix — health-gated auto-rollback deploys
- ~/knowledge/content/notes/2026-04-03-nix-homelab-coding-agent-journey.md — the narrative backbone
- ~/knowledge/nix/nixos-modules.md — reproducibility overview, atomic upgrade/rollback pattern
- ~/knowledge/nix/desktop-specialisation.md — Hyprland vs i3, Kepler/470xx X11 fallback
- ~/knowledge/nix/sops-nixos.md — secrets as code, multi-recipient encryption
