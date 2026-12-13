# DSv4 on stock vLLM 0.35.0 (experimental, `DSPARK_VLLM_SERIES=035`)

Opt-in runtime for the 2x GB10 (GX10) pair. The default stays `025` (Anemll
0.25.2 image + the legacy fail-closed hotfixes); nothing changes unless
`.env.dspark` sets `DSPARK_VLLM_SERIES=035`.

## How to switch
1. Build on the head: `docker build -f Dockerfile.vllm035 -t local/dspark-vllm-gx10:0.35.0-port .`
   and copy the same image ID to the worker (`docker save | ssh worker docker load`).
2. `.env.dspark` on BOTH boxes:
   ```
   DSPARK_VLLM_SERIES=035
   DSPARK_VLLM_IMAGE=local/dspark-vllm-gx10:0.35.0-port
   DSPARK_ENABLE_ISSUE141_SPARSE_MLA_CHUNK=0
   DSPARK_SKIP_ISSUE117_RECHECK_HOTFIX=1
   ```
   (and every other `DSPARK_ENABLE_*` legacy hotfix flag 0; they target 0.25.2 source).
3. On the head: `./stop-deepseek-v4-flash-dspark.sh && ./start-deepseek-v4-flash-dspark.sh`.
   Never use a raw `docker compose up` (it skips the cleaned env + worker NFS override).

In 035 mode the container runs `patches/v035/apply-v035.sh` instead of the
legacy hotfix block and adds
`--hf-overrides {"architectures":["DeepseekV4ForConditionalGeneration"]}` so
0.35's native Vision-Exp model class loads the checkpoint's ViT/aligner.

## Patch fate on 0.35.0
Method: every legacy hotfix was run against the stock v0.35.0 tree in a
CPU-only container (result: 2 apply, 37 fail closed on anchors/version pins),
then each was judged against the 0.35 source.

| Patch | Fate on 0.35 | Evidence |
|---|---|---|
| mtp-buffer-50312 | dropped | upstream #50312 merged |
| skip-topk-49486 | dropped | upstream #49486 merged |
| dense-prefill-indexer-48407 | dropped | upstream #48407 merged |
| skip-empty-c128-48957 | dropped | upstream #48957 merged |
| flashmla-workspace-50298 | dropped | upstream #50298 merged |
| issue117 shm ring (#45224) | dropped | upstream #45224 merged |
| encoding issue21 (dict tool args) | verified unneeded | 0.35 `encode_arguments_to_dsml` branches on `isinstance(str)` |
| issue55 tool truncation | mostly upstream | 0.35 `resolve_finish_reason` keeps `length`; the strip of unparseable streamed args is not ported |
| api-key log redaction | verified unneeded | 0.35 `log_non_default_args` uses `redact_sensitive_args` |
| vision-exp | verified unneeded | 0.35 ships `DeepseekV4ForConditionalGeneration` + `common/vision.py`, `mm_preprocess.py`; used via hf-overrides |
| suppress-stops-in-reasoning | rewritten | `patches/v035/10-suppress-stops-in-reasoning.py` (re-anchored on 0.35 detokenizer) |
| gb10-spin-wait | carried unchanged | anchors match 0.35 `shm_broadcast.py` |
| empty-encoder-output | dropped | upstream commit 7ca49fbe is an ancestor of v0.35.0 (compare API) |
| issue22 nvfp4_ds_mla long-ctx | not ported | 0.35 SM12 path is FlashInfer sparse MLA; long-ctx decode unverified |
| issue27 partial-prefill cap | blocked | 0.35 v1 scheduler still never enforces max_num_partial_prefills; needs a rewrite against the new scheduler |
| issue43 decode fairness | blocked | layered on issue27 |
| issue26 hybrid SWA prefix | not ported | coordinator refactored |
| grammar-advance (always-on) | dropped | upstream #44993 merged 2026-07-23 (0416dab, ancestor of v0.35.0) |
| issue133 triton specialization | not ported | cache_utils drift |
| issue141 sparse-MLA decode chunk | not ported (disabled) | targets FlashInfer `_sparse_mla_sm120.py`, absent in FI 0.7.6 |
| runtime-ablation (opt-in) | not ported | default off; checkpoint is pre-abliterated |
| deepgemm sm121 alias (opt-in) | applies unchanged, left off | not needed by 0.35 SM12 path |
| issue31, responses-store, issue138, codex, adaptive chunk, replicate-markov, sp-indexer, assistant-final, issue144, issue136, issue191, dspark block-k, rope-swa, dspark-swa-prefix, dsml-recovery, mxfp4-indexer, c128a, tp3 pad (all opt-in/off on the live lane) | not ported | fail closed on 0.35 anchors/version pins; off by default in production |

Status of each runtime acceptance item is in the PR body.
