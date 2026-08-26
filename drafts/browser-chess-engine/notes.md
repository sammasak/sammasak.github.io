# Chapter 4 — A Chess Engine in Your Browser (two parts, size: M each)

**Hook:** "97 PERFT tests, a 5-ply negamax, and a plugin system where you can upload any .wasm bot in any language. All static files, no server."

Part A hook: "97 PERFT tests and a 5-ply negamax, all in a 2.4MB wasm."
Part B hook: "Upload any .wasm bot in any language, plugins via the WASM Component Model."

## Where this sits in the series

Chapter 3 established the no-Trunk Rust-to-WASM-on-GitHub-Pages shipping recipe (wasm-bindgen pinning, lld, wasm-opt). This chapter is the first real application built on that recipe, a full chess engine, AI, and plugin system living at /playground/ on the same static host.

It sets up chapter 5: if a 5-ply negamax and its whole rules engine fit in a 31KB core and play in under a second, what is the actual ceiling of a browser tab, could a 2-billion-parameter LLM run there too? The repo literally answers first, the 2026-07-07 commits wire bitnet-rs chat banter into this very chess page.

## What the reader learns

In order:

1. How a chess engine represents the board as bitboards with precomputed attack tables, and how it proves correctness with 97 PERFT tests.
2. How classical game-tree search works. Negamax with alpha-beta, quiescence search, MVV-LVA ordering, iterative deepening under a 200k-node budget. And how Michniewski's simplified evaluation (material plus piece-square tables) turns a persona ("prefers captures and center control") into math instead of ad-hoc bonuses.
3. Why a one-ply scorer shuffles pieces forever, and how positional eval plus a small repetition penalty kills oscillation.
4. Then the pivot: the WASM Component Model as a real plugin system today. WIT contracts, cargo-component, jco transpilation at build time and in-browser for user uploads, host shims, and the honest state of browser support (jco-as-polyfill until roughly 2027).

The one mental model installed: a typed WIT boundary is what makes "upload any .wasm in any language" safe and possible. And the same Rust crates behind it can be re-consumed as plain rlibs (the egui rewrite), collapsing 2.4k LOC of JS orchestration into one update loop. Contracts at the edge, pure Rust in the middle.

## How-to skeleton

1. Write the rules engine as a pure Rust crate (~/playground/chess-engine/src/board.rs): bitboards, OnceLock-cached precomputed attack tables, 8-direction ray attacks, pseudo-legal generation plus king-safety filter. Verify with PERFT tests (97 of them) before writing any AI.
2. Define the plugin contract in WIT (~/playground/wit/chess-bot/bot.wit, chess:bot@0.1.0): host imports get-board/get-legal-moves/is-check/get-fen/log, bot exports get-name/on-game-start/select-move/suggest-move.
3. Build bots as Component Model components with cargo-component. Feature-gate the wit-bindgen glue behind cfg(all(target_arch = "wasm32", feature = "component")) so the same crate also compiles as a native rlib (the egui rewrite depends on this).
4. Transpile components to browser ES modules with jco using instantiation: 'async'. Pre-built bots at build time, user-uploaded .wasm in-browser at runtime. This is why build-time WAC composition was rejected: uploads demand runtime instantiation.
5. Implement the host side of the WIT interface as a small JS shim (~/playground/site/public/bots/bot-host.js) plus the loader (~/playground/site/src/scripts/bot-manager.js): blob URL lifecycle, WASI preview2 stubs, complete host bindings (incomplete bindings fail cryptically).
6. Give the bot real strength: reuse the PERFT-verified chess-engine crate as the bot's own move generator (the host interface only exposes the current position, that is the one-ply trap), then implement negamax plus alpha-beta plus quiescence plus MVV-LVA plus iterative deepening with MAX_DEPTH=5 and a 200k-node budget (<1s/move in-browser) in ~/playground/bots/smart-bot/src/search.rs.
7. Evaluate with Michniewski's Simplified Evaluation Function (P=100 up to K=20000 plus piece-square tables) and add a 40cp repetition penalty at the root, tracking position keys in a BTreeSet. BTreeSet, not HashSet, to avoid pulling wasi:random into the component.
8. Add the upload flow: file-size validation, bot interface validation, toast feedback, and integration of uploaded bots into the same loader path as pre-built ones (2026-02-21 commit sequence).
9. Ship the egui alternative (~/playground/site-egui/src/lib.rs): eframe app consuming chess-engine and smart-bot as path crates with default-features = false, one synchronous update() loop replacing about 2.4k LOC of JS orchestration, deployed alongside the Astro version at /playground/egui/.
10. Prove the bots actually play with a Playwright bot-vs-bot e2e suite (~/playground/site/tests/smart-bot.spec.ts) and embed the live board in the post.

## My thoughts (opinion angles)

- Feature-gate your platform glue, keep the core pure. The egui design spec's one "required upstream change" was moving smart-bot's Component Model bindings behind a `component` feature so the identical crate serves both as a WIT component and a native rlib. I believe the engine should never know how it is being shipped.
- The 2.4k LOC of JS orchestration was accidental complexity, not essential. When the rules and AI are already Rust crates, the honest architecture is one Rust update() loop. But I kept BOTH versions deployed side by side for comparison rather than declaring victory, which is itself a stance.
- Ship the future with a polyfill and say so. Component Model in browsers is Phase-1 W3C and realistically 2027 or later, and my position is that jco runtime transpilation makes it usable today, provided you are honest about it in the UI and docs rather than pretending native support exists.
- Small deliberate choices as design ethic: BTreeSet instead of HashSet purely to avoid dragging wasi:random into the component's import surface, and a bot "persona" implemented as MVV-LVA ordering plus piece-square tables instead of ad-hoc square bonuses. Correctness-by-construction over vibes.
- Trade-off accepted in the rewrite: the egui app deliberately dropped uploaded-bot plugins, Python/Monty, and CodeMirror (YAGNI). I accept that the focused native-feeling version and the extensible plugin version are different products.

## How it actually happened (timeline)

- 2025-12: Repo born as an empty Astro skeleton with a GitHub Pages deploy workflow (2 commits: "init Astro with basic structure" plus Actions workflow), then dormant for two months.
- 2026-02-17: Big-bang landing. "Complete WASM chess game with bot plugin system" in one commit, followed same-day by the real-world fixes: browser-compatible WASI preview2 shims, transpiled-module import paths, BASE_URL handling.
- 2026-02-18 to 2026-02-20: smart-bot added with a chess-engine refactor and test coverage, then architecture docs, Rust doc comments, and JS module decomposition.
- 2026-02-21: The upload feature arc. Dedicated spec plus implementation plan commits, then upload handler, WASM icon, file-size and bot-interface validation, integration of uploaded bots into the loading system, Playwright verification, interleaved with a WCAG AA accessibility push (and the Ferris-icon saga).
- 2026-02-22: Polish sprint (chess-piece rendering filters, WCAG AAA on suggested moves, reduced-motion support), then a 4.5-month gap.
- 2026-07-07: bitnet-rs LLM chat lands in the same repo (personality banter, KV-cache sessions, chunked model download). The bridge to chapter 5.
- 2026-07-12: The AI gets real. "smart-bot search design" spec committed and implemented the same day: negamax/alpha-beta/quiescence/MVV-LVA replacing the one-ply greedy scorer that shuffled its knight back and forth.
- 2026-07-24: The egui rewrite. Four commits from "add static-WASM chess playground alternative" to near-full parity (Python editor via Monty, uploaded .wasm bots via jco, LLM banter, promotion picker, bot-vs-bot), deployed alongside the Astro version.

## Mined material

### Part A — The engine and the AI

- Bitboards, OnceLock-cached precomputed attack tables, 8-direction ray attacks,
  pseudo-legal generation + king-safety filter; 97 PERFT-verified tests
- Negamax + alpha-beta + quiescence search; MVV-LVA move ordering; iterative
  deepening; MAX_DEPTH=5, 200k node budget, <1s per move in the browser
- Static eval: Michniewski material values + piece-square tables (100–20k centipawns)
- Repetition penalty (40cp) applied only in balanced positions; mate scoring by ply
- The egui rewrite: collapsing 2.4k LOC of JS orchestration into one Rust update
  loop (chess-engine + smart-bot reused as native rlibs, 31KB core footprint)

### Part B — Plugins via the WASM Component Model, today

- WIT contract (chess:bot@0.1.0): host imports get-board/get-legal-moves/log,
  bot exports select-move/suggest-move
- The 42-line bot-host.js shim implementing the host interface
- jco runtime transpile with `instantiation: 'async'`; blob URL lifecycle;
  pre-built bots transpile at build time, uploads transpile in-browser
- Why not build-time WAC composition: user uploads demand runtime instantiation
- Browser support honesty: Phase 1 W3C, jco-as-polyfill until ~2027+
- Gotchas: WASI stubs, BTreeSet to avoid pulling wasi:random, host-binding completeness

### Demo

- Embed /playground/egui/ live; link the Playwright e2e suite as proof the bots play

## Inspiration & sources

- [Sebastian Lague — Coding Adventure: Chess](https://www.youtube.com/watch?v=U4ogK0MIzqk) — the closest popular treatment of exactly this chapter's arc, building a from-scratch chess program with move generation, search, and evaluation, and the video that made "write your own chess engine" a mainstream coding adventure.
- [Sebastian Lague — Coding Adventure: Making a Better Chess Bot](https://www.youtube.com/watch?v=_vqlIPDR2TU) — the 2023 sequel covering bitboards, magic bitboards, transposition tables, and perft-verified move generation, the exact techniques this chapter's engine uses. Note some listings carry the older title "Making a Stronger Chess Engine" but the live YouTube title is "Making a Better Chess Bot".
- [Tomasz Michniewski (Chess Programming Wiki) — Simplified Evaluation Function](https://www.chessprogramming.org/Simplified_Evaluation_Function) — the spec's explicitly cited "found online" provenance: the piece values (100/320/330/500/900) and piece-square tables the engine's evaluation is built from, hosted on the same wiki whose Negamax, Alpha-Beta, Quiescence, MVV-LVA, and Iterative Deepening pages the spec also cites.
- [Tom7 / Dr. Tom Murphy VII (suckerpinch) — 30 Weird Chess Algorithms: Elo World](https://www.youtube.com/watch?v=DpXy041BIlA) — the tournament-of-fools framing for pitting many weak chess bots against each other, the spiritual ancestor of this chapter's bot-vs-bot plugin tournaments and the Playwright e2e proof. Backed by his SIGBOVIK 2019 paper at tom7.org/chess/weak.pdf.
- [Luke Wagner (WasmCon 2023 keynote, Linux Foundation) — Keynote: What is a Component (and Why)?](https://www.youtube.com/watch?v=tAACYA1Mwv4) — the canonical talk on what the Component Model is for, WIT interfaces, polyglot interop, "SDKs for free", from the model's principal designer. Grounds the chapter's why-components-for-plugins argument and its browser-timeline honesty section.
- [Yosh Wuyts (Bytecode Alliance) — Announcing Jco 1.0](https://bytecodealliance.org/articles/jco-1.0) — the Bytecode Alliance post establishing jco as the native JavaScript toolchain and runtime for WebAssembly Components, the tool that makes this chapter's browser plugin host possible at all.
- [Bytecode Alliance — Transpiling (jco documentation)](https://bytecodealliance.github.io/jco/transpiling.html) — the reference for the exact mechanism the plugin loader uses: jco transpile with `--instantiation async`, producing an instantiate() factory so the JS host can supply component imports at runtime for user-uploaded .wasm bots.
- [lichess-org (Niklas Fiekas) — stockfish.wasm, WebAssembly port of Stockfish](https://github.com/lichess-org/stockfish.wasm) — the "serious" end of browser chess, a threaded WASM port of the world's strongest engine, the perfect contrast against this chapter's from-scratch 31KB engine and proof that chess-in-the-browser via WASM is an established lineage.
