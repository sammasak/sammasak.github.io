# Chapter 8 — Herman: When the App Needs No Server At All (capstone series, 3 parts, size: L each)

**Hook:** I spent seven chapters making servers reachable, secured, and observable. Then I built an expense-splitting app in three weeks that made every one of those servers optional. Herman keeps shared financial data consistent across phones, laptops, and browsers with no backend, no database service, and no consensus protocol. Just signed facts, replicated Git-style, over encrypted p2p pipes. This is the capstone: the app where the server finally disappears.

Publish as `content/series/local-first/` with weight-ordered chapters.

## Where this sits in the series

Chapter 7 finished making the homelab's servers reachable with real TLS, and this capstone asks the natural follow-up: what if the app is designed so there is no server to reach at all?

As the series capstone it closes the red thread. The server has fully disappeared. It also plants the Season 2 itch: Herman was built in three weeks largely by orchestrated AI agents on this very stack, and how that workflow works is the next story.

## What the reader learns

The reader learns local-first p2p architecture in three escalating layers, mirroring the 3-part structure.

- **Part 1:** how to model shared financial data without a server or consensus. An immutable, content-addressed, Ed25519-signed operation log with deterministic projection, why complete signed snapshots beat CRDT field-merge for money, and VersionVector anti-entropy sync with convergence proven by byte-identical checksums.
- **Part 2:** what iroh actually demands in production. Endpoint identity must equal device identity (one memoized signing key), dial targets derived from membership, hot connection pools (~100x cheaper open_bi), and the rendezvous-poisoning war story where an invite QR embedded the joiner's own endpoint so the phone dialed itself for 90 seconds.
- **Part 3:** the browser as a constrained-but-honest platform. Relay-only wasm transport, iCloud Private Relay blocking the WebSocket relay, behaviour-based failure classification over reproduction, IndexedDB eviction and service-worker offline strategy.

The one mental model installed: sync is not a database feature you buy, it is Git for your domain. Signed facts replicated by anti-entropy, with identity, transport, and platform honesty as the three separable engineering problems.

## How-to skeleton

1. Model your domain as an append-only operation log: each op content-addressed (BLAKE3), Ed25519-signed by its device, with complete snapshots per op, no partial field merges (ADR 0002, 0003).
2. Make projection deterministic and idempotent: state = fold(ops in causal order); prove convergence in tests with byte-identical checksums across peers (ADR 0006).
3. Sync by anti-entropy rounds: announce VersionVector frontier, respond with missing ops, apply and re-announce; idempotency makes retries free.
4. Give the iroh Endpoint your device signing key as its identity. ONE memoized key shared by all subsystems, never per-subsystem load_or_create (the 2026-08-16 fix that made two browsers finally sync).
5. Derive dial targets from ledger membership, not config: every enrolled device is a peer; refresh UI passively on inbound ops.
6. Build invitations as typed RendezvousPlan (own ticket leads, fallbacks deduped) with a self-dial guard returning non-retryable SelfInvitation. See crates/herman-app/src/join.rs and the rendezvous-poisoning fix of 2026-08-18.
7. Pool connections: one reused Connection per peer, responder accept_bi loop, idle-close + Pool_Max_Peers=8 cap (Phase D, 2026-08-21). open_bi on a warm connection is ~100x cheaper than a fresh dial.
8. On wasm, use n0_future Instant (std::time::Instant panics at runtime) and accept relay-only transport; budget wasm size explicitly (gz 1.51MB via release_max_level_off tracing, ed25519-dalek dedup, zopfli).
9. Classify platform failures instead of fighting them: a behaviour-based relay probe on join failure yields a typed BrowserRelayBlocked with honest copy blaming iCloud Private Relay, not the inviter (shipped 2026-08-23).
10. Ship offline-first: service worker cache-first with content-derived versioning, navigator.storage.persist(), and know iOS Safari ITP eviction carve-outs (docs/offline-first.md, ADR 0082).

## My thoughts (opinion angles)

- **Money deserves no CRDT.** Field-merging financial data is a category error. Complete, signed, content-addressed snapshots with deterministic projection give you "Git, no consensus" semantics and auditable history instead of merge surprises (ADR 0002 vs the CRDT road not taken).
- **YAGNI-at-n=1.** The reusable toolkit (opaque AppOperation payloads, generic StreamId, herman-net-observe) is kept generic in-workspace, but extraction to a shared library is deliberately deferred until app #2 exists. Abstraction earned, not speculated (~/knowledge/dev/local-first-p2p/).
- **Platform honesty over platform heroics.** When iOS Private Relay blocks the browser relay, the right engineering is a behaviour-based probe and a typed error with honest UX copy. Classification over reproduction. Don't gaslight the user or the inviter.
- **Verification depth as identity.** 461 commits in 20 days with a done-bar of independent 9/10 reviews, cargo-mutants, madsim determinism, and e2e tests that caught real bugs (the wasm std::time::Instant panic surfaced only in the web-to-web e2e). The tests are the reason the pace was survivable. Also no GitHub Actions on principle: everything verified locally and deployed via the homelab from chapters 2 and 7.

## How it actually happened (timeline)

- **2026-08-03:** First commit, bootstrap of the Rust workspace. Same day, iterations 2-5 land Ed25519 signing, SQLite persistence, the anti-entropy sync engine, QR pairing, and a TCP transport.
- **2026-08-04:** iroh QUIC transport arrives (iterations 8-9, NAT-traversing p2p sync + node tickets), plus settlements, multi-currency, and the MCP adapter. The CLI-era ledger is essentially complete in two days.
- **2026-08-08 to 08-09:** Dioxus desktop and web shells appear; the web-transport spike finds iroh-relay 1.0.3's hyper dependency blocks wasm.
- **2026-08-11 to 08-12:** Web live-sync wave. herman-sync compiles to wasm32, browser iroh initiator lands, the web shell syncs over iroh, and wasm size budgets begin (wire 3.8MB→1.44MB).
- **2026-08-14 to 08-15:** Browser↔browser sync proven over n0's real relays; QR invite + auto-join links; one persistent endpoint reused for all dials.
- **2026-08-16:** The identity fix. One memoized device key ends the per-subsystem load_or_create_key race; device-keyed EndpointId (p2p phase 1) makes two browsers finally recognise each other.
- **2026-08-18:** Rendezvous poisoning root-caused and fixed. The one-way QR-join timeout was the joiner dialing itself for 90s; typed RendezvousPlan + self-dial guard ship.
- **2026-08-19 to 08-23:** Production hardening. wasm claw-back (gz 1.70→1.51MB), presence/notifications phases A-E with the hot connection pool and event-driven sync, ambient sync hides the machinery, and the iOS Safari BrowserRelayBlocked fix deploys on 08-23.

## Mined material

### Part 1 — The op-log: financial data without consensus

- Immutable, content-addressed, Ed25519-signed operation log; deterministic projection
- Financial snapshots are complete — no CRDT field-merge of money; "like Git, no consensus"
- VersionVector contiguous-frontier sync; anti-entropy rounds (announce/respond/apply),
  convergence proven via byte-identical checksums; idempotent ops
- 16-crate workspace, zero unsafe, clippy pedantic, three test layers

### Part 2 — iroh in production: war stories

- Endpoint identity = device signing key (the fix for "two browsers don't sync":
  per-subsystem load_or_create_key race → one memoized shared key)
- Membership-derived dial targets; passive-receive UI refresh
- Hot connection pool economics (~100x cheaper open_bi): Pool_Max_Peers=8, idle
  timeouts, responder accept_bi loop
- THE war story: rendezvous poisoning — the invite QR embedded the future joiner's
  own endpoint first, so the phone dialed itself for 90 seconds. Fix: typed
  RendezvousPlan (OwnFirst vs PeerLed), self-dial guard (SelfInvitation non-retryable)
- Second war story: wasm std::time::Instant runtime panic caught by w2w e2e (n0_future Instant)

### Part 3 — Browser honesty: the platform fights back

- Relay-only web transport; iCloud Private Relay blocks the plain-WebSocket browser
  relay on iOS — behaviour-based probe, classification over reproduction, honest UX copy
- IndexedDB eviction carve-outs (iOS Safari ITP), persist(), service-worker
  cache-first + content-derived versioning
- The reusable toolkit stances: YAGNI-at-n=1, opaque payloads + AppOperation trait,
  generic StreamId, herman-net-observe cross-layer observability, madsim determinism
- How to build your own local-first app: what generalizes, what does not

## Inspiration & sources

- [Local-first software: You own your data, in spite of the cloud](https://www.inkandswitch.com/essay/local-first/) — Martin Kleppmann, Adam Wiggins, Peter van Hardenberg, Mark McGranaghan (Ink & Switch). The canonical 2019 essay defining the seven local-first ideals that Herman is built to satisfy; the chapter cites it and positions Herman's design against it.
- [CRDTs: The Hard Parts](https://www.youtube.com/watch?v=PMVBuMK_pJY) — Martin Kleppmann (Hydra Conference). Kleppmann's deep dive on why CRDTs go subtly wrong in practice, the foil for Herman's deliberate decision to use a signed immutable op-log instead of CRDTs for money; confirmed as the primary recording via Kleppmann's own talk page (martin.kleppmann.com/2020/07/06/crdt-hard-parts-hydra.html).
- [Iroh 1.0 - Dial Keys, not IPs](https://www.iroh.computer/blog/v1) — n0 (n0-computer, the iroh team). The June 2026 stable-release announcement of the exact library version Herman ships (iroh 1.0.3 per Cargo.lock); its "dial keys, not IPs" framing is the transport-layer thesis of the chapter.
- [Dumb Pipe — a unix pipe between computers](https://www.dumbpipe.dev/) — n0 (n0-computer, the iroh team). n0's canonical statement of the "dumb pipes" framing (a 200-line wrapper over the iroh crate) that shaped how Herman treats networking as a clean encrypted pipe under an app-owned protocol.
- [WebAssembly and Browsers — iroh docs](https://docs.iroh.computer/languages/wasm-browser) — n0 (iroh documentation). Documents that browser iroh nodes are relay-only (no UDP hole-punching in the sandbox, traffic still end-to-end encrypted), the exact constraint behind Herman's web build and its iOS-Safari/Private-Relay join failure work.
- [localfirst.fm #1 – PVH: An Intro to Local-First](https://www.localfirst.fm/1) — Johannes Schickling with Peter van Hardenberg (localfirst.fm). The podcast's inaugural episode with the person who coined "local-first"; the practitioner discourse on sync engines and local-first UX that the chapter situates Herman within.
- [How Figma's multiplayer technology works](https://www.figma.com/blog/how-figmas-multiplayer-technology-works/) — Evan Wallace (Figma). The classic centralized-sync-engine writeup (WebSockets, server-arbitrated last-writer-wins, "not quite CRDTs") that serves as the architectural contrast to Herman's true serverless p2p sync.
- [Automerge — a local-first sync engine ("Version control for your data")](https://automerge.org/) — Automerge team (Ink & Switch backed). The flagship CRDT library and the road not taken for Herman's op-log; the whole project (not one post) is the reference point for the honest CRDT-vs-signed-op-log comparison paragraph.
