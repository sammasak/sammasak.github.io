# Sources — rust-wasm-github-pages

- ~/playground/site-egui/build.sh — the canonical build script
- ~/playground/site-egui/flake.nix — toolchain inventory (rustc, wasm-bindgen-cli pin, binaryen, lld)
- ~/playground/site-egui/Cargo.toml — size-optimized release profile + version-pin comment
- ~/playground/.github/workflows/deploy.yaml — the workflow-based variant
- ~/playground/site/astro.config.mjs — site/base config for project pages
- ~/chat/egui-app/build.sh — the committed-to-main variant
- ~/chat/egui-app/flake.nix — near-identical flake
- ~/knowledge (memory: egui-static-apps) — NixOS wasm toolchain gotchas summary
- ~/sammasak.github.io/justfile — this blog's zero-Actions gh-pages deploy
