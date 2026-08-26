# Chapter 1 — Ditching Windows for NixOS: One Flake, Every Machine (size: M)

**Hook:** "I got tired of my computer being a pile of undocumented decisions."

## Where this sits in the series

This is the opening chapter, so there is no previous chapter to connect from.

Sets up the next chapter: the flake declares every machine, but k3s roles, Cilium, and "WiFi flaps break virt-handler" keep leaking into this chapter, begging the question: if the OS is a git repo, who declares what runs on the cluster those machines form? (Answer: chapter 2, Git Is Reality, Flux + k3s.)

## What the reader learns

The reader starts from a feeling, not a technology: a Windows machine as "a pile of undocumented decisions," config drift, unreproducible builds, dread of reinstalls.

First they learn what a flake actually is via the real 53-line flake.nix: pinned inputs (nixpkgs, home-manager, stylix, sops-nix) plus a `collectFlakeModules` recursion that turns a directory tree into a module registry. Drop a .nix file in flake-modules/, it's live.

Then host composition: hosts/<name> plus role-to-module mapping with typed `sam.profile` options instead of specialArgs, and Home Manager injected as a NixOS module so one rebuild covers OS and dotfiles.

Then the safety story: atomic generations, `nixos-rebuild boot` plus health-gate plus automatic rollback, used in production.

Then the honest costs: the iwlwifi 10-day WiFi saga and its self-heal timer, a GTX 680 forcing an X11/i3 fallback, a dual-boot ESP too small for kernels.

Finally secrets (sops-nix multi-recipient age) close the loop: the whole machine, secrets included, is the repo.

Mental model installed: **your system is a pure function of a git repo. Every machine is a checkout, and every decision, including the ugly workarounds, is written down where you'll find it next year.**

## How-to skeleton

1. Write a minimal flake.nix with pinned inputs (nixpkgs unstable, flake-parts, home-manager, stylix, sops-nix). The real entrypoint is 53 lines; flake.lock is what makes "identical across machines and time" true.
2. Add a collectFlakeModules recursion that readDir-walks ./flake-modules and imports every .nix file, sorted. New modules register themselves by existing (the dendritic flake-parts pattern).
3. Create hosts/<name>/configuration.nix per machine (acer-swift, lenovo-21CB001PMX, msi-ms7758) and map roles to module sets in flake-modules/40-outputs-nixos.nix using typed sam.profile options instead of specialArgs.
4. Inject Home Manager as a NixOS module so one `nixos-rebuild switch --flake .#<host>` rebuilds OS plus user environment together.
5. Encrypt secrets in-repo with sops-nix and multi-recipient age keys; add each host's key as a recipient. Gotcha: never encrypt from /tmp. Write plaintext at the repo path, then `sops -e --in-place`.
6. Use specialisations for boot-time mode switching: headless server as the default, desktop (Hyprland) as an optional boot entry. I flipped both ways during the project (Feb: desktop default; Jul: headless default on acer-swift).
7. Encode hardware workarounds declaratively: `networking.networkmanager.wifi.powersave = false` plus `options iwlwifi power_save=0`, plus a wifi-selfheal systemd timer that pings the LAN gateway and bounces wlp0s20f3 on a headless node.
8. Handle awkward hardware in-config: msi dual-boot Windows GRUB entry with the boot dir moved to /boot-nix off the tiny OEM ESP; X11 plus i3/lightdm fallback for the GTX 680 (Kepler, no Wayland).
9. Deploy safely with modules/homelab/nixos-rebuild-trigger.nix: `nixos-rebuild boot` (not switch), then health-gate the k3s API on :6443, sshd on :22, and DNS within a timeout, else automatic rollback to the previous generation.
10. Verify reproducibility: clone the repo on a new machine, `nixos-rebuild switch --flake .#<host>`. The flake.lock pin means you get the same system the other machines run.

## My thoughts (opinion angles)

- Deploy tooling churn is fine, ceremony is not. Colmena was adopted and removed within the same month (Feb 2026). The eventual answer was simpler, a pull-based health-gated rebuild trigger. I clearly prefer boring mechanisms over multi-host deploy frameworks.
- Run nixos-unstable and pay the tax knowingly. Kernel bumps repeatedly bit (falco clone3 crashloops on each bump; iwlwifi d0i3_disable silently no-ops in 6.19+). The trade accepted is freshness for occasional hardware-adjacent breakage, absorbed by rollback.
- Types over conventions, even in Nix. No specialArgs, typed sam.profile options, module auto-discovery. The same "make illegal states unrepresentable" instinct I enforce in Rust code review, applied to system config.
- NixOS doesn't fix bad hardware, it makes the workarounds durable. The WiFi saga and GTX 680 fallback live as long inline comments in configuration.nix. The honest counter to "I use NixOS btw" is that the win isn't fewer problems, it's that every fix is written down, versioned, and survives reinstalls.

## How it actually happened (timeline)

- 2026-01: First commit (init, Jan 8). The first month is desktop-chasing: Hyprland, Stylix theming, Waybar, keybinds. Then two restructures, a second machine (Lenovo), and a refactor into roles plus host-specific configs.
- 2026-02: The big-architecture month. Colmena multi-host deploy added then removed weeks later; "refactor: implement flake-parts dendritic host composition" lands; msi-ms7758 dual-boot Windows arrives with GRUB and tiny-ESP fights (boot dir moved to /boot-nix), X11 plus i3 fallback for the legacy GPU; desktop specialisation module created; SOPS OAuth token plus declarative Claude Code skills.
- 2026-03: SOPS keys rotated and secrets re-encrypted; workstation golden images grow (flux, sops, age baked in).
- 2026-05: k3s secrets encryption at rest enabled. The cluster hardening thread starts crossing into the OS repo.
- 2026-06: "acer-swift: disable WiFi power management for k3s stability." The iwlwifi saga's declarative fix lands (power_save=0, wifi-selfheal timer documented inline); ntfy service plus cluster-watchdog; auto-upgrade allowReboot for the dbus-broker migration.
- 2026-07: CNI migrated to Cilium (kube-proxy replacement) with a trail of convergence fixes across all three hosts; acer-swift flips to headless-server-by-default with desktop as optional specialisation; devex-052 lands the non-interactive, health-gated, auto-rollback nixos-rebuild trigger.
- 2026-08: Steady state. Flake input bumps (nixpkgs 2026-06-10 to 2026-08-02), Claude Code plugin toggles. The repo is now maintenance, not construction.

## Mined material

- The switch narrative: config-drift pain → NixOS → GitOps → agent VMs (the vault journey note is the backbone: `~/knowledge/content/notes/2026-04-03-nix-homelab-coding-agent-journey.md`)
- Atomic upgrades + `--rollback` used in production; one-command whole-system rebuild
- Dendritic flake-parts module registry, typed `sam.profile` options, no specialArgs
- Hardware pragmatism: the iwlwifi WiFi 10-day outage saga (deauth mid-handshake → WRONG_KEY → headless password prompt), power_save=0, self-heal timer
- Legacy GTX 680 X11-only fallback; dual-boot ESP overflow → `mirroredBoots`
- SOPS-nix secrets + flake.lock pinning = identical system across machines and time
- Angle: the honest version of "I use NixOS btw": what it costs (WiFi saga, legacy GPU), what it buys (rollback saved real outages, four hosts one flake), and why the trade is worth it.

## Inspiration & sources

- [No Boilerplate (Tris Oaten): NixOS: Everything Everywhere All At Once](https://www.youtube.com/watch?v=CwfKlX3rA6E) — The video that sold a generation of developers on "your OS as a single declarative file," the hype-side foil the chapter's honest-costs, one-flake-every-machine angle plays against.
- [Vimjoyer: Ultimate NixOS Guide | Flakes | Home-manager](https://www.youtube.com/watch?v=a67Sv4Mbxmc) — The de-facto flakes plus Home Manager onboarding video most NixOS newcomers have seen; the chapter slots in as "what that setup looks like at month 8 across real machines."
- [Mitchell Hashimoto: mitchellh/nixos-config (NixOS system configurations)](https://github.com/mitchellh/nixos-config) — The canonical "serious engineer runs their whole computing life from one Nix config" reference repo, widely forked and cited, that the chapter positions its own single-flake setup against.
- [Graham Christensen: Erase your darlings: immutable infrastructure for mutable systems](https://grahamc.com/blog/erase-your-darlings/) — The seminal wipe-root-on-every-boot post whose "state is the enemy" philosophy (and the impermanence movement it spawned) the chapter cites as the adjacent extreme it chose or declined to adopt.
- [Shahar "Dawn" Or (mightyiam): The dendritic pattern (NixOS Discourse: every file is a flake-parts module)](https://discourse.nixos.org/t/pattern-every-file-is-a-flake-parts-module/61271) — The origin thread of the dendritic every-file-is-a-flake-module pattern that my own repo adopts for host composition; attribution confirmed to mightyiam.
- [Xe Iaso: NixOS series on xeiaso.net](https://xeiaso.net/blog/series/nixos/) — Long-running, honest NixOS-in-production writing (Paranoid NixOS, secrets, deployment), the closest tonal ancestor to the chapter's "what NixOS actually costs day-to-day" voice.
- [Determinate Systems: Zero to Nix](https://zero-to-nix.com/) — The structured Nix/flakes learning path I used to bootstrap from zero, the natural further-reading pointer for readers who want to follow the same route.
