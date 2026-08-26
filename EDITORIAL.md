# Editorial Plan — "Own the Whole Stack"

> Generated 2026-08-24 from a fan-out research pass over nixos-config, homelab-gitops,
> playground, chat, bitnet-rs, herman, and ~/knowledge. Each post's mined raw material
> lives in `drafts/<slug>/` (sources.md + notes.md). I write the posts; drafts are the
> collection ground.

## The Red Thread

Every one of these projects is the same decision applied at a different layer: refuse the
rented abstraction and own the layer yourself. The OS is declared in a flake instead of
accreted (NixOS), the cluster is a git repo instead of a console (k3s + Flux), the network
path is yours end-to-end (Tailscale, split-horizon DNS, DNS-01 certs), and the apps at the
top need no backend at all: a chess engine, a 2B LLM, and a p2p expense ledger that run
entirely on the user's device. The stack gets more sovereign as you climb it, until the
server disappears entirely.

**Series name: "Own the Whole Stack"** — subtitle: *from the OS to apps that need no cloud.*

## Posting Order

| # | Slug (drafts/) | Working title | Size | Why here |
|---|----------------|---------------|------|----------|
| 1 | `ditching-windows-for-nixos` | Ditching Windows for NixOS: One Flake, Every Machine | M | Richest existing material (journey note in vault); lands Nix/NixOS SEO first |
| 2 | `git-is-reality` | Git Is Reality: Flux + k3s on NixOS Bare Metal | S | Draft already exists in vault (`content/drafts/blog-post-3-git-is-reality.md`) |
| 3 | `rust-wasm-github-pages` | Shipping Rust WASM on GitHub Pages, No Trunk Required | S | Short, high search pain (wasm-bindgen pinning, lld gotcha); sets up posts 4–5 |
| 4 | `browser-chess-engine` | A Chess Engine in Your Browser | M+M | Two parts: engine/AI, then Component Model plugins |
| 5 | `bitnet-browser-llm` | BitNet: a 2B LLM in a Browser Tab, in Pure Rust | L | Flagship single post: format → kernels → shipping |
| 6 | `tailscale-remote-access` | Reaching the Homelab: Tailscale, SSH, and Agents That Phone Home | S | Palate cleanser; sets up the "cost of running servers" argument |
| 7 | `dns01-split-horizon-tls` | Real TLS Without a Public Server: DNS-01, Cloudflare, Split-Horizon DNS | S | Completes the network layer |
| 8 | `herman-local-first` | Herman: When the App Needs No Server At All | 3×L | Capstone series (series/local-first/): op-log, iroh in production, browser honesty |

## Structure Decisions

- **Multi-part:** Chess (2 parts: engine vs plugins — two distinct audiences), Herman
  (3 parts: data model, transport war stories, browser limits).
- **Single:** NixOS journey, GitOps, WASM hosting recipe, BitNet, Tailscale, Cloudflare/DNS.
- **Folded, not standalone:** homelab war stories (cilium data loss, EROFS crash, addon-GC)
  go inline in post 2 as sidebars with vault links.
- **Season 2 (deliberately excluded for now):** the three agent-workstation drafts in
  `~/knowledge/content/drafts/` (Why Workstations, Filesystem Memory, Git Is Reality's
  agent angle). The ICM/agent thread launches after posts 1–3 establish the platform
  vocabulary it depends on.

## Voice & post contract

Every post must:

1. **Teach one concept** the reader can restate afterwards. Each chapter brief names it
   under "What the reader learns" (the one mental model).
2. **Contain a clearly opinionated "my take" passage.** Trade-offs accepted, roads not
   taken, honest costs. The briefs seed these under "My thoughts".
3. **End with a reproducible how-to.** Pinned versions and SHAs, exact commands, expected
   output. Generalize the wasm-bindgen 0.2.121 pin habit: never an unpinned instruction.
4. **Credit upstream inspirations by name and link.** My experiments are thoughts extended
   from creators I learn from (NoBoilerplate, Vimjoyer, Sebastian Lague, Tailscale blog,
   Ink & Switch, and more). Credits go in the post's `[extra] inspiration` frontmatter
   (rendered automatically as an "Inspiration & further reading" aside by `page.html`),
   captured early in `drafts/<slug>/sources.md` under "Theirs".

**Continuity rule:** each post's intro references what the previous post established;
each outro names the itch the next post scratches. The briefs pre-write both sentences
under "Where this sits in the series".

**Standard post skeleton:**

```markdown
{Hook, 2-3 sentences}
## Where we left off          (series continuity, 1 para)
## The idea                   (teach the concept from first principles)
## What I actually did        (my build, my take, honest costs)
## Do it yourself             (pinned, copy-pasteable recipe)
## What broke                 (optional war-story sidebar)
## Where this goes next       (bridge to the next chapter)
(Inspiration aside renders from frontmatter, not prose)
```

## Per-post writing briefs

`drafts/<slug>/notes.md` is the full writing brief per chapter: hook, series continuity,
educational arc, how-to skeleton, opinion angles, the real implementation timeline from
git history, mined material, and verified inspiration links (checked 2026-08-24; YouTube
links validated via oEmbed).
`drafts/<slug>/sources.md` lists the repo/vault paths to have open while writing.
