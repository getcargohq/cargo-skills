---
provider: linkup
category: search (web research)
last-reviewed: 2026-07-09
---

# linkup (Linkup)

Natural-language web research with synthesized answers. Two actions, both 0.5 standard / **2 deep**: `search` returns search results for a question, and `instruct` returns either a **sourced answer** or a **structured object matching a JSON schema you supply**. It sits above `firecrawl.search` (0.05 per result, raw SERP + scrape) and alongside `serper.search` (0.05, Google results): pick linkup when you want an *answer* — especially a schema-shaped one you can write straight into a column — rather than pages to parse. See [`../references/stage-action-map.md`](../references/stage-action-map.md), Web research.

## Credits-based actions

| Action | Cost | Inputs | Use for |
|---|---|---|---|
| `search` | 0.5 (`depth: "standard"`) / 2 (`depth: "deep"`) | `q`, `depth` | Web search for a natural-language question; deep = agentic multi-step search. |
| `instruct` | 0.5 (`depth: "standard"`) / 2 (`depth: "deep"`) | `q`, `depth`, `outputType` (`sourcedAnswer` \| `structured`), `structuredOutputSchema` (required when structured) | Direct answer with source links, or a custom-schema JSON object. |

## What it's for

- ✅ **Structured per-record research** — `instruct` with `outputType: "structured"` turns "what's this company's pricing model?" into a typed object per row, no parsing step.
- ✅ **Sourced answers** — `outputType: "sourcedAnswer"` returns the answer plus source links for auditable enrichment.
- ✅ **Deep answers rather than deep results** — `instruct` bills the same as `search` (0.5 standard / 2 deep), so when you want an answer rather than results to read, `instruct` costs nothing extra.
- ❌ **Plain SERP lookups** — `firecrawl.search` (0.05 per result) or `serper.search` (0.05 flat) is far cheaper when you just need result URLs to scrape.
- ❌ **Structured-data lookups a provider already covers** — firmographics, tech stack, emails: the dedicated providers are cheaper and more reliable than web research.

## Patterns

### Pattern A — Structured extraction per record

```bash
cargo-ai orchestration action execute \
  --action '{"kind":"connector","integrationSlug":"linkup","actionSlug":"instruct"}' \
  --data '{
    "q": "What pricing model does acme.com use for its main product?",
    "depth": "standard",
    "outputType": "structured",
    "structuredOutputSchema": {
      "type": "object",
      "properties": {
        "pricingModel": {"type": "string", "description": "e.g. per-seat, usage-based, flat"},
        "hasFreeTier": {"type": "boolean"}
      }
    }
  }' \
  --wait-until-finished
```

The schema root **must** be `type: "object"`. Keep it small — a few well-described fields extract far better than a sprawling one.

### Pattern B — Quick search results

```bash
cargo-ai orchestration action execute \
  --action '{"kind":"connector","integrationSlug":"linkup","actionSlug":"search"}' \
  --data '{"q": "Who is the current CTO of Acme Corp?", "depth": "standard"}' \
  --wait-until-finished
```

Escalate to `depth: "deep"` only when standard came back empty or shallow — deep quadruples the cost of either action (0.5 → 2).

## Common pitfalls

- **`depth` is required** on both actions — there's no implicit default in the call; pass `"standard"` explicitly and escalate deliberately.
- **`structuredOutputSchema` is required when `outputType` is `"structured"`** and its root must be an object — a bare string/array schema is rejected.
- **Deep-by-default burns credits.** Deep is 4× standard on both `search` and `instruct`. Pilot on standard, and escalate to deep only the rows that came back shallow.
- **Questions, not keywords.** `q` is a natural-language question; keyword-stuffed queries degrade the synthesized answer.

## Position in the waterfall

**RESEARCH / fallback SOURCE.** Web research chain: `firecrawl` (0.05 per result) for raw pages → **linkup** (0.5–2) for synthesized/structured answers → `serper` (0.05) for Google-shaped results. As a people/company source it's a fallback (0.5) when no structured provider has the data — see [`../references/stage-action-map.md`](../references/stage-action-map.md).

## Recurring use

Research answers are point-in-time — **recur only when the question itself moves**.

- **Scheduled fit:** narrow. A weekly `instruct` re-ask over an account segment works for genuinely time-sensitive questions (pricing changes, launches); for static facts a re-run re-bills the same answer. Cadence defaults: [`../recipes/save-as-play.md`](../recipes/save-as-play.md).
- **In-play gate:** write the structured output to a dedicated column and run only where it's still empty — or where a refreshed-at timestamp is older than the cadence — since `instruct` bills 0.5 (standard) or 2 (deep) per row on every re-evaluation.
- **Keep `depth: "standard"` in recurring nodes** — the deep-by-default trap above compounds on a schedule.

## Action shape

`{"kind":"connector","integrationSlug":"linkup","actionSlug":"<slug>"}`. **No `connectorUuid` in `config`.**

## Pairs with

- [`../recipes/outreach-activation.md`](../recipes/outreach-activation.md) — structured research feeds personalization fields before the sequencer handoff.
- [`../recipes/icp-discovery.md`](../recipes/icp-discovery.md) — ad-hoc qualitative signals on Closed-Won accounts that no structured provider carries.
