# Sources — browser-chess-engine

- ~/playground/docs/architecture.md — system architecture, WIT boundaries, bot lifecycle
- ~/playground/chess-engine/src/board.rs — bitboard move generation
- ~/playground/bots/smart-bot/src/search.rs — negamax/alpha-beta/quiescence
- ~/playground/bots/smart-bot/src/eval.rs — static evaluation
- ~/playground/bots/smart-bot/src/lib.rs — Component Model glue, BTreeSet history
- ~/playground/wit/chess-bot/bot.wit — plugin contract
- ~/playground/site/src/scripts/bot-manager.js — jco transpile, host bindings
- ~/playground/site/public/bots/bot-host.js — 42-line host shim
- ~/playground/site-egui/src/lib.rs — eframe web entry, rlib reuse
- ~/playground/docs/superpowers/specs/2026-07-12-smart-bot-search-design.md — algorithm spec
- ~/playground/docs/superpowers/specs/2026-07-24-playground-egui-design.md — egui rewrite rationale
- ~/playground/site/tests/smart-bot.spec.ts — Playwright bot-vs-bot e2e
- ~/knowledge/architecture/wasm-component-model-browser-plugins.md — browser CM status extract
