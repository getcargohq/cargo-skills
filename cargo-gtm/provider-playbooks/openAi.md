---
provider: openAi
category: llm
last-reviewed: 2026-12-29
---

# openAi (OpenAI)

GPT models through a single `instruct` action — **the cheapest bulk-LLM tier in the catalog**: `gpt-6-luna` runs at **0.003 credits per 1,000-token package**, against 0.005 for anthropic's cheapest tier (`claude-haiku-5-5`). Default provider for pure-volume transforms (extraction, classification, short personalization) once the prompt is proven. Routing: `anthropic` Sonnet for judgment, openAi GPT 6 Luna for cheapest bulk, `gemini` Flash for cheap high-throughput, `perplexity` for web-grounded answers.

## Credits-based actions

| Action | Cost | Inputs | Use for |
|---|---|---|---|
| `instruct` | 0.003–0.5 / 1,000-token package (per-model tiers below) | `model` + `prompt` (required); `advancedSettings.{systemPrompt, maxTokens, temperature, withWebSearch}`; `output.{responseFormat, jsonSchema}` | Bulk LLM steps with native structured output. |

### Per-model cost tiers

| Tier | Model ids | Credits / 1,000 tokens |
|---|---|---|
| GPT 6 Luna | `gpt-6-luna` | 0.003 |
| Older small | `gpt-5.6-luna`, `gpt-5.4-nano` | 0.006 |
| 4o Mini | `gpt-4o-mini` | 0.02 |
| Older mid | `gpt-5.6-terra`, `gpt-5.4-mini` | 0.03 |
| GPT 6.1 Terra | `gpt-6.1-terra` (schema default) | 0.05 |
| 4.1 Mini | `gpt-4.1-mini` | 0.05 |
| GPT 6 Sol | `gpt-6.2-sol`, `gpt-6.1-sol`, `gpt-6-sol` | 0.1 |
| Older full-size | `gpt-5.6-sol`, `gpt-5.5`, `gpt-5.4`, `gpt-5.2`, `gpt-5.1` | 0.2 |
| GPT-4.1 | `gpt-4.1` | 0.3 |
| GPT 6 Astra | `gpt-6.3-astra`, `gpt-6.2-astra` | 0.4 |
| Older Astra, GPT-4o | `gpt-6-astra`, `gpt-4o` | 0.5 |

**`gpt-5`, `gpt-5-mini` and `gpt-5-nano` are legacy.** OpenAI lists them as shut down. They are still in the enum (0.2, 0.03 and 0.006) so saved nodes keep running, but do not pick them for new work: use `gpt-6.2-sol`, `gpt-6.1-terra` and `gpt-6-luna`.

`advancedSettings.withWebSearch: true` adds a **fixed 0.4 credits per call**. Rate limit: 10,000 calls/min per model (gemini's Flash models allow 15,000).

## What it's for

- ✅ **Cheapest at-scale LLM step** — `gpt-6-luna` for prompt-library extraction/classification/personalization on large segments, after a pilot proves the prompt.
- ✅ **Native structured output** — `output.responseFormat: "json_schema"` + a `jsonSchema` object validates the shape at the API level; no prompt-only JSON enforcement needed.
- ✅ **Balanced default** — `gpt-6.1-terra` (0.05) is the schema default; step up to it when Luna output quality wobbles.
- ❌ **Judgment-heavy steps** — soft-criteria scoring, positioning, salience: use `anthropic` Sonnet (see [`../references/prompt-library/index.md`](../references/prompt-library/index.md) per-prompt model guidance).
- ❌ **Web research** — `withWebSearch` costs +0.4 fixed per call; `perplexity` is the web-grounded provider.

## Pattern — bulk extraction with schema-validated JSON

```bash
cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"openAi","actionSlug":"instruct"}' \
  --records '[{"model":"gpt-6-luna","prompt":"<substituted extraction prompt row 1>","advancedSettings":{"temperature":0},"output":{"responseFormat":"json_schema","jsonSchema":{"type":"object","properties":{"industry":{"type":"string"},"confidence":{"type":"string"}}}}},{"model":"gpt-6-luna","prompt":"<row 2>"}, ...]' \
  --wait-until-finished
```

**`model`, `prompt`, `advancedSettings`, and `output` are all *inputs*** — they go in each record, never in the action's `config`, which a top-level action does not carry at all. `config` is stripped without an error that names it: a `model` or `prompt` placed there gets the call refused before it runs on the missing field, and `advancedSettings` / `output` placed there are **silently dropped**, so a dropped `output` turns schema-validated JSON back into free text. `responseFormat` enum: `text` (default) | `json_object` | `json_schema` (the last requires the sibling `jsonSchema` object).

## Input quirks

- **`maxTokens` counts reasoning tokens too** on reasoning models ("includes both visible output tokens and reasoning tokens") — a tight `maxTokens` can truncate visible output even when the answer is short. Leave headroom.
- **Temperature is 0–2, default 1** — set `temperature: 0` explicitly for extraction/scoring; the default is creative, not deterministic.
- `json_object` mode still requires the word "JSON" discipline in your prompt; `json_schema` is the stricter, preferred mode for parse-ready output.

## Cost traps

- **500-row batch math** (≈1 package per short call): `gpt-6-luna` ≈ **1.5 credits**; `gpt-6.1-terra` ≈ **25**; `gpt-6.2-sol` ≈ **50**; `gpt-6.3-astra` ≈ **200**; `gpt-4o` ≈ **250**. Never run a full-size or older model on a bulk transform: Sol costs 33× Luna.
- **`gpt-4o-mini` is not the cheap option anymore.** At 0.02 it costs almost 7× `gpt-6-luna` (0.003) for the same bulk role.
- **Old-model trap:** `gpt-4o` bills at 0.5, more than `gpt-6.3-astra` (0.4). Never pick it.
- **`withWebSearch` on a batch** adds 0.4 × rows fixed (+200 credits on 500 rows) before tokens.

## Position in the LLM stack

- **The bulk rung** of [`../references/stage-action-map.md`](../references/stage-action-map.md) LLM section: pilot the prompt on `anthropic` Sonnet (~10 rows), then demote the batch to `gpt-6-luna`/`gpt-6.1-terra` per [`../references/cost-discipline.md`](../references/cost-discipline.md).

## Recurring use

No scheduled fit — `instruct` is an offline transform; the recurring shape is **a scoring/personalization/extraction node inside a play**, never a timed re-pull.

- **In-play gate:** run only where the node's output column (score, extracted field, personalization line) is still empty — with `temperature: 0`, re-prompting an unchanged row returns the same answer and just re-bills. Trigger on newly-arrived or newly-enriched rows entering the segment.
- **Cadence compounds cost:** per-row token spend × new rows × every cycle, forever — keep the play on Luna or Terra per the batch math above, and never leave `withWebSearch` on in a recurring node (fixed +0.4 × rows, every run). Cadence defaults: [`../recipes/save-as-play.md`](../recipes/save-as-play.md).

## Action shape

`{"kind":"connector","integrationSlug":"openAi","actionSlug":"instruct"}`, with `model`, `prompt`, `advancedSettings`, and `output` per record in `--records` / `--data`. **No `connectorUuid` in `config`** — and no model settings there either; inside a workflow **node** those same fields are the node's `config`. Costs above are the Cargo-credits rules; a workspace can instead attach its own OpenAI key (connector config takes a single required `apiKey`) and bill the provider directly.

## Pairs with

- [`../references/prompt-library/index.md`](../references/prompt-library/index.md) — reuse the library's extraction/qualification/scoring prompts; they port to openAi unchanged (keep `temperature: 0` for deterministic families).
- [`../recipes/outreach-activation.md`](../recipes/outreach-activation.md) — the cheap-at-scale swap for the personalization step; [`../guides/writing-outreach.md`](../guides/writing-outreach.md) — provider choice for outreach copy.
