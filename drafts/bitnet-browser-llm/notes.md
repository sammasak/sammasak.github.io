# Chapter 5 — BitNet: Running a 2B-Parameter LLM in a Browser Tab, in Pure Rust (size: L)

**Hook:** "880MB of ternary weights, a 68KB gzipped wasm, no GPU, no server. A real 2B-parameter LLM, running in your browser tab, in pure Rust."

The flagship post. One arc: format → kernels → model → shipping. Keep as a single long post.

## Where this sits in the series

Chapter 4's chess bot was already trash-talking via a mysterious on-device "bot brain" download. This chapter opens that box and shows how a real 2B-parameter LLM runs in the same browser tab, in pure Rust, using the exact wasm-on-Pages recipe from chapter 3.

Sets up the next chapter: if a 2B LLM needs no server at all, what is the always-on homelab actually for, and how do you reach the machines that build and host all this when you're not home? Chapter 6 answers with one flat Tailscale network.

## What the reader learns

In order:

1. What BitNet b1.58 / I2_S actually is at the byte level. Ternary weights {-1, 0, +1} packed 4 codes per byte in a 128-block interleave, per-tensor f32 scale, W1.58A8 integer dot products.
2. Why a differential-conformance harness against a pinned BitNet.cpp revision comes before any performance work, and what happens when the oracle refuses to run. Mainline llama.cpp rejects I2_S type 36, so ground truth had to be read out of ggml-bitnet-mad.cpp source.
3. The staged numerical contract: bytes exact → i32 exact → f32 ≤4 ULP → SIMD cosine bounds plus greedy-token equality.
4. The perf arc where every win re-proves equivalence: SIMD128 gemv (~3.3x), Q8_0 embedding shrink (1.19GB → 880MB, byte-identical output), O(n) KV-cache decode (13x, byte-identical greedy).
5. Shipping it: chunked model on GitHub Pages, 6 parallel streams into preallocated wasm memory, Web Worker protocol, three capability-detected artifacts.

The one mental model installed: an LLM runtime is a numerical contract, not a pile of matmuls. Declare per-stage exactness up front, and treat every optimization as a theorem that must be re-proved against the scalar oracle.

## How-to skeleton

1. Pin your oracle before writing kernels. `conformance/reference.toml` records the exact BitNet.cpp revision and model sha256 ("NEVER compare against a moving main"), and `cargo xtask bootstrap-reference` writes fingerprints into `reference.json`.
2. Build a safe GGUF v3 parser (bitnet-format) where header, tensor catalog, and offsets are byte-exact. No unsafe, no unwrap, fuzz-tested.
3. Implement I2_S decode with the code map, block size, and scale dtype as named constants in ONE place, so when your layout hypothesis turns out wrong (it did), fixing it is a localized change. The real layout is a 128-block interleave (byte b feeds positions b/32 apart at shifts 6/4/2/0), ternary = code minus 1, per-tensor f32 scale at the tensor tail, reverse-engineered from BitNet.cpp's ggml-bitnet-mad.cpp.
4. Write the scalar gemv oracle with exact i32 accumulation, and encode the numerical contract as comparator policies (ExactBytes, ExactI32, Ulps{max}, AbsRel, GreedyTokensExact) that report the first divergent checkpoint on failure.
5. Add wasm SIMD128 kernels (`RUSTFLAGS="-C target-feature=+simd128"`) differential-tested against scalar: max_abs_error <= 5e-4, cosine >= 0.999999, and the full greedy token sequence must match. Roughly 3.3x speedup, ~2.1 s/token in-browser.
6. Make generation O(n): implement `Model::decode_token` against a persistent KvCache and prove the incremental path byte-identical to the stateless O(n^2) one before deleting anything. Correctness first, then speed (13x).
7. Shrink the model to fit GitHub Pages: `xtask shrink-embedding` requantizes the f16 token_embd (and any untied output.weight) to Q8_0. 1.19GB → 880MB with byte-identical generation. Keep the embedding in native Q8_0 form in wasm memory (compact on-demand EmbeddingTable, ~965MB saved) or the tab OOMs.
8. Host the model as a GitHub Release asset. CI chunks it into the Pages artifact, and the Worker fetches chunks over 6 parallel lanes (GitHub's CDN throttles per connection) directly into a preallocated wasm buffer. Never `response.arrayBuffer()` the whole thing.
9. Ship three artifacts (bitnet_st / bitnet_simd / bitnet_mt) and select at runtime via capability detection (SIMD probe, crossOriginIsolated + SharedArrayBuffer for threads). The Worker owns model bytes, tokenizer, KV cache, and cancellation. The UI only sees progress, tokens, errors, metrics.
10. Build the chat on stateful streaming (`chat_reset` + `chat_send_stream`): prefill the system prompt once, append turns to the persistent KV cache (turn-2 TTFT collapses), auto-reset on settings change, and e2e-gate the whole thing with a `?mock=1` deterministic stream.

## My thoughts (opinion angles)

- Behavioral reimplementation over line-by-line porting (ADR-001) and scalar-oracle-first (ADR-002): own the semantics, not the source. The scalar Rust path is the single source of truth and SIMD/WASM are differential-tested against it, which is why every later optimization could be proven safe.
- The oracle that wasn't: mainline llama.cpp rejects I2_S (type 36 is a BitNet.cpp-fork type), so conformance ground truth came from reading ggml-bitnet-mad.cpp source, not from running a reference binary. And the first self-consistent layout hypothesis was flat-out wrong. The lesson I internalized: round-trip tests prove internal consistency, not correctness. docs/i2s-format.md still carries its honest "hypothesis pending verification" banner from before the breakthrough.
- Honest ceilings, stated in the product: the 2B model is weak. Greedy loops, temperature >= 0.75 garbles. The shipped balance (temp 0.5 / top_k 40 / top_p 0.9 / repeat_penalty 1.3) accepts roughly 50% coherent one-liners and suppresses fully-junk replies to a neutral "mumbled…" rather than ever faking a canned phrase. Falcon3-3B was dropped from the browser entirely (1.47GB > Pages 1GB limit, ~3GB wasm = OOM risk) instead of shipped degraded.
- Review loops as a build tool: the git log shows a multi-round independent-reviewer cadence (fresh reviewer each round to a 10/10 grade, then "plan wave 1-6" hardening commits). I treat adversarial review as part of the pipeline, not a post-hoc gate.

## How it actually happened (timeline)

- **2026-07-06:** bitnet-rs scaffolded and largely built in one day. 9-crate workspace plus xtask, GGUF parser, tokenizer, scalar kernels, forward pass, KV cache plus greedy generation, CLI. Then a multi-round independent clean-code review loop to a 10/10 grade (166 tests), all still against an unverified I2_S layout hypothesis.
- **2026-07-07:** breakthrough day. Coherent inference on the real bitnet-b1.58-2B-4T: I2_S 128-block interleave reverse-engineered from BitNet.cpp source (the old hypothesis was wrong), missing SubLN steps fixed, tokenizer GGUF loader landed. Real bitnet-wasm module runs inference in-browser.
- **2026-07-07 (same day, perf arc):** ~3.3x SIMD128 gemv, f16 → Q8_0 embedding shrink (1.19GB → 880MB, fits GitHub Pages), O(n) incremental KV-cache decode, compact on-demand embedding (~965MB wasm memory saved) after a real tab-OOM bug, stateful multi-turn chat sessions, tunable sampling, and Falcon3-1.58bit as a second ternary family.
- **2026-07-07:** ~/chat repo born. The streaming chat demo (config panel, live TTFT / tok-s metrics) ships to sammasak.github.io/chat, reusing the same-origin 880MB chunked model. Stateful KV-cache chat plus model selector land the same day.
- **2026-07-11 – 2026-07-12:** hardening arc. shrink-embedding extended to untied lm_head (Falcon3), then ~25 commits of cross-crate dedup, checked arithmetic, Result-returning kernels, EOS/EOT unification, and six planned "suggestion-reduction" waves.
- **2026-07-24:** the egui static-WASM chat alternative lands in ~/chat, driven to full feature parity with the JS app through explicit reviewer-gap fix commits.

## Mined material

- What BitNet b1.58 / I2_S is as implemented: ternary weights {-1,0,+1}, per-block scale,
  verified 128-block interleave layout against BitNet.cpp
- 8-crate workspace, 13.3K LOC, 205 tests; conformance-gated against a pinned
  BitNet.cpp revision (conformance/reference.toml fingerprint manifest)
- Integer kernel pipeline: scalar + WASM SIMD128 block_dot, exact i32 accumulation;
  ~3.3x speedup from SIMD, ~2.1 s/token in-browser
- KV cache incremental decode: O(n), 13.2x speedup, numerically identical to stateless
- The numerical contract by stage: bytes exact → integer exact → f32 ≤4 ULP → SIMD
  cosine bounds (docs/numerical-contract.md is gold — quote it)
- Shipping an 880MB model on GitHub Pages: shrink f16→Q8_0 embedding (1.19GB→880MB),
  chunked hosting, 6 parallel streams into a preallocated buffer, Web Worker protocol
- Three wasm artifacts: scalar / SIMD / multi-threaded, runtime capability detection
- Honest limits: Falcon3-3B dropped (1GB Pages limit, OOM risk)

### Demo

- Embed /chat/egui/ live (lazy iframe — model download is user-initiated)

## Inspiration & sources

- [The Era of 1-bit LLMs: All Large Language Models are in 1.58 Bits](https://arxiv.org/abs/2402.17764) — Shuming Ma, Hongyu Wang, et al. (Microsoft Research). The paper the whole chapter rests on: defines BitNet b1.58 with every weight ternary {-1, 0, 1}, the quantization scheme the pure-Rust runtime implements.
- [BitNet — official inference framework for 1-bit LLMs (bitnet.cpp)](https://github.com/microsoft/BitNet) — Microsoft (microsoft/BitNet). The reference C++ implementation whose I2_S kernel layout (ggml-bitnet kernels) was reverse-engineered for conformance; bitnet-rs pins this repo as its differential baseline (no commit SHA pinned yet in reference.toml, so the repo root is the canonical link).
- [llama.cpp — LLM inference in C/C++ (home of the GGUF format)](https://github.com/ggml-org/llama.cpp) — Georgi Gerganov / ggml-org. Defines the GGUF model format bitnet-rs parses and embodies the minimal-dependency, CPU-first inference ethos the project extends into Rust/WASM.
- [llm.c — LLM training in simple, raw C/CUDA](https://github.com/karpathy/llm.c) — Andrej Karpathy. The build-it-from-scratch-with-no-frameworks ethos that motivates reimplementing a full LLM runtime by hand rather than binding to existing libraries.
- [WebLLM — high-performance in-browser LLM inference engine](https://github.com/mlc-ai/web-llm) — MLC AI. The WebGPU-based prior art for LLMs in the browser, the contrast that makes the chapter's no-GPU, CPU/SIMD128 approach a differentiator.
- [GitHub Pages limits (published sites may be no larger than 1 GB)](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits) — GitHub Docs. The official 1 GB published-site limit is the hard constraint that killed the Falcon3-3B idea and forced the 880MB Q8_0 model shrink.
- [core::arch::wasm32 — Rust standard library WASM SIMD128 intrinsics](https://doc.rust-lang.org/core/arch/wasm32/index.html) — The Rust Project. The canonical reference for the v128 intrinsics and the simd128 target feature (`#[target_feature(enable = "simd128")]` / `-Ctarget-feature=+simd128`) used to write the browser matmul kernels.
- [Rust to WebAssembly the hard way](https://surma.dev/things/rust-to-webassembly/index.html) — Surma (surma.dev). Surma's deep dive on compiling Rust to WASM with minimal tooling and managing linear memory by hand: the mindset behind streaming model bytes straight into preallocated WASM memory instead of `response.arrayBuffer()`. Site returns 403 to fetchers, but exact title/author/URL confirmed via search results.
