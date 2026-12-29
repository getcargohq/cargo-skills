---
provider: gemini
category: llm
last-reviewed: 2026-12-29
---

# gemini (Google Gemini)

Gemini models through a single `instruct` action — the **cheap high-throughput tier**: Flash models run at 0.03–0.08 credits per 1,000-token package (`gemini-3.6-flash`, the schema default, is the exception at 0.25) with a **15,000 calls/min rate limit** (highest in the LLM catalog), plus optional Google Search grounding. Routing: `anthropic` Sonnet for judgment, `openAi` GPT 6 Luna (0.003) or `anthropic` Haiku (0.005) for absolute-cheapest bulk, gemini Flash when you want cheap **and** fast (or Google-grounded), `perplexity` for cited web research.

## Credits-based actions

| Action | Cost | Inputs | Use for |
|---|---|---|---|
| `instruct` | 0.03–0.25 / 1,000-token package (per-model tiers below) | `model` + `prompt` (required); `advancedSettings.{systemPrompt, maxTokens, temperature, withWebSearch}`; `output.{responseFormat, jsonSchema}` | High-throughput LLM steps, optionally grounded in Google Search. |

### Per-model cost tiers

| Tier | Model ids | Credits / 1,000 tokens | Rate limit |
|---|---|---|---|
| Flash (legacy id) | `gemini-2.5-flash` | 0.03 | 15,000/min |
| Flash 3.8 | `gemini-3.8-flash` | 0.0375, then 0.075 from January 1, 2027 | 15,000/min |
| Flash Lite | `gemini-3.5-flash-lite` | 0.08 | 15,000/min |
| Flash 3.6 | `gemini-3.6-flash` (schema default) | 0.25 | 15,000/min |
| Flash (preview) | `gemini-3-flash-preview` | 0.05 | 15,000/min |
| Pro (legacy id) | `gemini-2.5-pro` | 0.0375, then 0.075 from January 1, 2027 | 1,000/min |
| Gemini 4 Hydrogen | `gemini-4-hydrogen` | 0.075 | 1,000/min |
| Gemini 4 Neon | `gemini-4-neon` | 0.15 | 1,000/min |
| Gemini 4 Carbon | `gemini-4-carbon` | 0.2 | 1,000/min |
| Pro (preview) | `gemini-3.1-pro-preview` | 0.2 | 1,000/min |

Google runs the two legacy ids on newer models, so pick a current one for new work. The 1.5 and 2.0 models and `gemini-3-pro-preview` are shut down and gone from the catalog.

`advancedSettings.withWebSearch: true` ("With Google Search?") adds a **fixed 0.4 credits per call** per the billing rules — and the schema warns each search request incurs an additional 0.5-credit charge on Cargo credits. Treat grounded calls as materially more expensive than the token rate suggests.

## What it's for

- ✅ **Cheap, fast bulk transforms** — extraction/classification/short personalization at Flash prices; the 15,000/min ceiling means big batches don't throttle.
- ✅ **Native structured output** — `output.responseFormat`: `text` (default) | `json_object` | `json_schema` (+ sibling `jsonSchema` object), same surface as openAi.
- ✅ **Google-grounded answers mid-pipeline** — `withWebSearch` grounds responses in live Google Search when a `serper.search` + extract two-step is overkill.
- ❌ **Judgment-heavy steps** — soft scoring, positioning, salience: `anthropic` Sonnet (see per-prompt model guidance in [`../references/prompt-library/index.md`](../references/prompt-library/index.md)).
- ❌ **Absolute-cheapest bulk** — `openAi` `gpt-6-luna` (0.003) and `anthropic` `claude-haiku-5-5` (0.005) undercut every Flash model if throughput isn't the constraint.

## Pattern — high-throughput classification

```bash
cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"gemini","actionSlug":"instruct"}' \
  --records '[{"model":"gemini-3.8-flash","prompt":"<substituted classification prompt row 1>","advancedSettings":{"temperature":0},"output":{"responseFormat":"json_object"}},{"model":"gemini-3.8-flash","prompt":"<row 2>"}, ...]' \
  --wait-until-finished
```

**`model`, `prompt`, `advancedSettings`, and `output` are all *inputs*** — they go in each record, never in the action's `config`, which a top-level action does not carry at all. `config` is stripped without an error that names it: a `model` or `prompt` placed there gets the call refused before it runs on the missing field, and `advancedSettings` / `output` placed there are **silently dropped** (the call still bills, at default settings).

## Input quirks

- **Temperature is 0–2, default 1** — set `temperature: 0` explicitly for extraction and scoring families.
- **Model ids are a plain enum** (no titles): copy them exactly from the tier table; `gemini-3.6-flash` is the schema default, and at 0.25 it is the priciest model in the table, above Gemini 4 Carbon, so always set `model` explicitly for bulk work.

## Cost traps

- **500-row batch math** (≈1 package per short call): `gemini-3.8-flash` ≈ **19 credits** (≈ **38** from January 1, 2027); `gemini-3-flash-preview` ≈ **25**; `gemini-4-hydrogen` ≈ **38**; `gemini-3.5-flash-lite` ≈ **40**; `gemini-4-neon` ≈ **75**; `gemini-4-carbon` ≈ **100**; `gemini-3.6-flash` (the default) ≈ **125**. Keep bulk on `gemini-3.8-flash`.
- **Grounded batches are the real trap:** `withWebSearch` adds 0.4 fixed per call (+200 credits on 500 rows) plus the per-search surcharge — a "grounded Flash" batch can cost more than an ungrounded Pro one. Ground only the rows that need fresh facts.
- **Never bulk on a judgment-tier model:** Pro-tier extraction is Flash-quality work at Pro prices — pilot on Pro/Sonnet if needed, then demote the batch to Flash.

## Position in the LLM stack

- **The throughput rung** of [`../references/stage-action-map.md`](../references/stage-action-map.md) LLM section: pick gemini Flash over `openAi` GPT 6 Luna when rate limits (15,000/min vs 10,000/min) or Google grounding matter; otherwise Luna is cheaper.
- Pilot-then-demote per [`../references/cost-discipline.md`](../references/cost-discipline.md).

## Action shape

`{"kind":"connector","integrationSlug":"gemini","actionSlug":"instruct"}`, with `model`, `prompt`, `advancedSettings`, and `output` per record in `--records` / `--data`. **No `connectorUuid` in `config`** — and no model settings there either; inside a workflow **node** those same fields are the node's `config`. Costs above are the Cargo-credits rules; a workspace can instead attach its own Gemini key (connector config takes a single required `apiKey`) and bill Google directly.

## Pairs with

- [`../references/prompt-library/index.md`](../references/prompt-library/index.md) — the library's extraction/qualification/personalization prompts port unchanged; keep `temperature: 0` for the deterministic families.
- [`../recipes/build-tam.md`](../recipes/build-tam.md) / [`../recipes/tech-intent.md`](../recipes/tech-intent.md) — high-volume classify/extract stages where Flash throughput pays off.

## Recurring use

- **The recurring shape is a play node, not a scheduled re-pull:** `instruct` as the classify/score/personalize step, gated on rows newly entering the segment or newly enriched — never re-prompt the whole model each evaluation.
- **Per-row cost compounds with cadence:** the 500-row math in Cost traps repeats every run — a daily play on `gemini-3.8-flash` is ≈38 credits/day from January 1, 2027. Keep recurring nodes on Flash; pilot on Pro, demote before scheduling.
- **`withWebSearch` is the compounding trap in a recurring node** — 0.4 fixed per call, every run. Ground only rows whose facts actually went stale.
- **Idempotence gate:** write the output to a dedicated column and run only where it's still empty (or where an input-changed timestamp is newer than the output's).
