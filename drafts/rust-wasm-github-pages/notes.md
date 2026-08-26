# Chapter 3 — Shipping Rust WASM on GitHub Pages, No Trunk Required (size: S)

**Hook:** "Two production WASM apps, one bash script each, zero framework."

This post documents the hosting recipe this very blog's demos use, and that chapters 4 and 5 build on. High search-pain content: people hit these exact errors.

## Where this sits in the series

Chapter 2 established git as the single source of truth for the cluster. Chapter 3 climbs to the application layer and applies the same move, replace the rented build framework (Trunk) with a declared flake and a bash script you own, producing apps that need no server at all.

Sets up the next chapter: the recipe ships a mysterious 2.4MB app_bg.wasm to /playground/egui/. Chapter 4 opens that binary up, the chess engine, the negamax smart-bot, and the Component-Model plugin system living inside it.

## What the reader learns

The reader arrives believing Rust-in-the-browser requires Trunk or a bundler framework. The chapter dismantles that in four moves.

1. **Demystify the pipeline.** A WASM deploy is literally four commands in a pipe: `cargo build --target wasm32-unknown-unknown`, `wasm-bindgen` (web target), `wasm-opt -Oz`, copy to a static dir with `.nojekyll`.
2. **Teach the hidden contracts frameworks paper over.** The wasm-bindgen crate version must exactly match the CLI (=0.2.121 on nixpkgs), nixpkgs rustc ships no lld so the flake must add it, and rustc 1.97 emits post-MVP wasm features that wasm-opt rejects without six explicit `--enable` flags.
3. **The size discipline.** opt-level=s, lto, codegen-units=1, strip, and panic=abort with an argued safety case (explicit rollback, not unwind).
4. **Compare three real publish layouts the author runs in production.** Actions workflow into an Astro public/ subdir, zero-build committed-to-main, and orphan-branch gh-pages force-push.

The mental model installed: a WASM toolchain is a version-matching contract between four tools. Once you can state the contract, a 40-line bash script beats any framework, and it is the only thing that survives NixOS.

## How-to skeleton

1. Write a flake devshell with cargo, rustc, gcc (host `cc` for build scripts and proc-macros), lld (nixpkgs rustc ships no wasm32 linker), wasm-bindgen-cli, and binaryen, per `~/playground/site-egui/flake.nix` (the chat app's flake is byte-identical).
2. Pin the wasm-bindgen crate to exactly the nixpkgs CLI version: `wasm-bindgen = "=0.2.121"` in Cargo.toml, or the generated loader errors at runtime.
3. Set the size profile: `opt-level = "s"`, `lto = true`, `codegen-units = 1`, `strip = true`, `panic = "abort"`, and write down WHY abort is safe for your app (chat/egui-app/Cargo.toml documents BitnetModel's explicit transactional rollback).
4. Build: `cargo build --release --target wasm32-unknown-unknown` with `crate-type = ["cdylib"]`.
5. Generate JS glue: `wasm-bindgen target/.../release/app.wasm --out-dir dist --out-name app --target web --no-typescript`.
6. Shrink: `wasm-opt -Oz` with all six flags, `--enable-bulk-memory --enable-sign-ext --enable-nontrapping-float-to-int --enable-mutable-globals --enable-reference-types --enable-multivalue`, because rustc 1.97 emits post-MVP features wasm-opt otherwise rejects.
7. In index.html import `./app.js` with a relative path (works under any Pages subpath, no `--public-url` dance) and `touch dist/.nojekyll` so Pages serves `_`-prefixed files.
8. If you have JS interop, bundle it with esbuild (`--bundle --format=esm --platform=browser --conditions=browser --external:node:*`) and copy any runtime-fetched wasm blobs (jco's component-bindgen core wasm 404s otherwise), per site-egui/build.sh.
9. Pick a publish layout: (a) copy into an Astro site's public/ and let actions/deploy-pages ship it, (b) commit the built files to main and let Pages serve the repo root (chat), or (c) zero-Actions orphan gh-pages force-push from a justfile (this blog).
10. Verify headless: chromium needs `--enable-unsafe-swiftshader --enable-webgl` or eframe panics creating the WebGL2 context; serve dist with miniserve from nix.

## My thoughts (opinion angles)

- **Frameworks hide contracts, they don't remove them.** Trunk breaks on NixOS precisely because the wasm-bindgen crate/CLI version contract is invisible inside it. The 40-line build.sh makes every contract explicit, which is why it is the reliable path (build.sh comment: "no Trunk, for NixOS reliability"). Same thesis as declaring the OS in a flake.
- **panic=abort is a deliberate, argued trade-off, not a cargo-cult size flag.** The chat Cargo.toml documents that BitnetModel's rollback is explicit and transactional, so nothing depends on unwinding. My stance is you may take the size win only after writing down the safety argument.
- **GitHub Actions is a rented layer too.** The three publish layouts trace an evolution of opinion: 2025-12 playground got an Actions workflow on day one, 2026-07 chat skipped CI entirely (build locally, commit the artifacts), and the 2026-08 blog uses a zero-Actions orphan-branch force-push. I now verify locally and treat CI as an optional convenience, not the deploy path.
- **Reject transitively-coupled dependencies.** gloo-worker was skipped for a hand-rolled web-sys Web Worker specifically because gloo's build is trunk-coupled. Choosing a library can silently re-import the framework you just escaped.

## How it actually happened (timeline)

- **2025-12:** playground repo init (2025-12-12). Astro site scaffolded and a GitHub Actions Pages deploy workflow added in the very first commits: the framework-and-CI era.
- **2026-02:** "Complete WASM chess game with bot plugin system" lands (2026-02-17), followed by a heavy polish arc (WCAG AA/AAA passes, Ferris mascot, uploaded-bot flow), all still built by the Astro/Actions pipeline.
- **2026-07:** chat repo born (2026-07-07), "in-browser BitNet-rs streaming chat demo". Its built wasm/js artifacts are committed straight to main, the zero-build publish layout.
- **2026-07:** playground CI gains "inject BitNet model from release into Pages artifact (chunked, same-origin)". The 2B GGUF split into 90MB chunks with a manifest because Pages won't serve one giant file.
- **2026-07-24:** both egui static-WASM alternatives built in a single day ("feat(egui): add static-WASM chess/BitNet chat alternative"). The flake devshell + build.sh recipe is forged here: lld gotcha, =0.2.121 pin, six wasm-opt enable-flags, first real wasm link on the box. Parity reached over 3 review rounds.
- **2026-08:** blog repo scaffolded (single commit, 2026-08) with Zola + a zero-Actions justfile deploy. Orphan gh-pages branch force-pushed at depth 1, completing the third publish layout the post compares.

## Mined material

- The recipe: cargo build wasm32-unknown-unknown → wasm-bindgen (web target) → wasm-opt -Oz → esbuild for JS glue → .nojekyll → GitHub Pages
- wasm-bindgen-cli MUST match the nixpkgs crate version exactly (0.2.121) — the reproducibility trap that breaks everyone
- rustc 1.97+ emits post-MVP wasm features; the exact wasm-opt enable-flags list
- lld is not shipped with nixpkgs rustc — flake must add it explicitly
- Two publish layouts compared: workflow-based (playground: Astro /public subdir, actions/deploy-pages) vs zero-build committed-to-main (chat) vs this blog's gh-pages orphan-branch push
- Size profile: opt-level=s, lto=true, codegen-units=1, panic=abort, strip=true; why panic=abort is safe (BitnetModel uses explicit rollback, not unwind)
- Result: 2.4MB chess wasm, 160KB (68KB gz) BitNet wasm

### Live demos to embed

- /playground/egui/ (chess) and /chat/egui/ (BitNet chat) — same-origin iframes

## Inspiration & sources

- [Rust to WebAssembly the hard way](https://surma.dev/things/rust-to-webassembly/) — Surma (formerly Google Chrome team). The definitive no-framework braindump on compiling Rust to WASM by hand, compiler directives, wasm-bindgen, wasm-opt, twiggy, and binary-size discipline, the exact "do it without the tooling crutch" ethos of the chapter.
- [Without a Bundler — The wasm-bindgen Guide](https://rustwasm.github.io/docs/wasm-bindgen/examples/without-a-bundler.html) — the wasm-bindgen contributors (rustwasm working group). The official blessing of the `--target web` path: load wasm-bindgen output as a plain ES module with no Webpack/Trunk, which is precisely the recipe the chapter ships to GitHub Pages.
- [min-sized-rust: How to minimize Rust binary size](https://github.com/johnthagen/min-sized-rust) — johnthagen. The canonical size-optimization checklist (opt-level=z/s, lto, codegen-units=1, panic=abort, strip) that the chapter's Cargo release profile mirrors line-for-line.
- [eframe_template: The easy way to make a Rust app with a GUI](https://github.com/emilk/eframe_template) — Emil Ernerfeldt (emilk). The road-not-taken baseline: the official egui/eframe starter whose Trunk-based `trunk build --release` + gh-pages workflow is the default readers arrive from before the chapter removes Trunk.
- [Web-native Rust apps [PART 2]](https://www.youtube.com/watch?v=y10jJX35shE) — No Boilerplate (Tris Oaten). Tris's fast-technical case that Rust+WASM (egui, WebGL, Bevy) beats DOM frameworks for web-distributed apps, the tone and "ship unconstrained Rust to the browser" positioning the author extends.
- [Rust and WebAssembly (the rustwasm book)](https://rustwasm.github.io/docs/book/) — The Rust and WebAssembly Working Group. The foundational Game-of-Life tutorial that taught a generation the Rust→WASM→browser pipeline, including its "Shrinking .wasm Size" and deployment chapters the recipe builds on.
- [wasm32-unknown-unknown — The rustc book, Platform Support](https://doc.rust-lang.org/rustc/platform-support/wasm32-unknown-unknown.html) — The Rust Project (rustc book). Authoritative table of which post-MVP wasm features rustc enables by default and since when (bulk-memory and nontrapping-fptoint in 1.87 via LLVM 20; multivalue/reference-types/sign-ext baseline), grounding why the chapter passes matching feature flags to wasm-opt.
