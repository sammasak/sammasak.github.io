# Sources — bitnet-browser-llm

- ~/bitnet-rs/README.md — v0 scope
- ~/bitnet-rs/docs/i2s-format.md — I2_S byte layout working notes
- ~/bitnet-rs/docs/numerical-contract.md — exactness by stage
- ~/bitnet-rs/docs/wasm-deployment.md — three artifacts, capability detection, streaming
- ~/bitnet-rs/crates/bitnet-kernels/src/i2s.rs — format implementation
- ~/bitnet-rs/crates/bitnet-kernels/src/gemm.rs — scalar + SIMD kernels
- ~/bitnet-rs/crates/bitnet-model/src/kv_cache.rs — incremental decode
- ~/bitnet-rs/crates/bitnet-runtime/src/lib.rs — streaming generator, sampling
- ~/bitnet-rs/crates/bitnet-wasm/src/lib.rs — wasm-bindgen facade, chat API
- ~/bitnet-rs/conformance/reference.toml — pinned BitNet.cpp revision
- ~/chat/worker.js — model fetch, manifest chunk streaming, session protocol
- ~/chat/app.js — UI, KV cache lifecycle
- ~/knowledge/dev/bitnet-rs/CONTEXT.md — status record
- ~/knowledge/dev/bitnet-rs/project-overview.md — phase plan, conformance gates
