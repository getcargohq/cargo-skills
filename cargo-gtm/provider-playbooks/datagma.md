---
provider: datagma
category: enrichment
last-reviewed: 2026-07-09
---

# datagma

Contact-info finder: one mid-tier email action, two premium phone actions, and two person-enrich actions. `findEmail` (1) is an **alt mid-tier rung** of the find-email chain ([`../references/stage-action-map.md`](../references/stage-action-map.md)) — same price as the `FullEnrich` default, so it earns a slot only as an escalation with a different underlying source. `findPhone` / `findPhoneAndEmail` (12) are the **second-most-expensive phone tier in the catalog** — last resort before `cleon1` (15), never the first stop.

> **Email, phone and LinkedIn-from-email default to Cargo's native tools, not to this provider.** Find email (`email_waterfall`), Find phone (`phone_waterfall`), Find LinkedIn URL from email (`find_linkedin_url_from_personal_email`) and Verify email (`email_validator`) are Cargo-maintained waterfalls with far higher coverage than any single provider ([`../SKILL.md`](../SKILL.md#contact-data-cargos-native-tools-first-mandatory-default)). The chains and "default" rungs on this page rank the single-provider tier, which runs only when the user names a provider, explicitly asks for the cheapest path, or the tool is missing from the workspace. Say which.

## Credits-based actions

| Action | Cost | Inputs | Use for |
|---|---|---|---|
| `findEmail` | 1 | `firstName, lastName, companyName` (all required) | Escalation rung on the find-email chain when cheaper sources miss. |
| `findPhone` | 12 | `email`, `personLinkedInUrl` | Phone lookup from an email or LinkedIn URL. **Last-rung pricing.** |
| `findPhoneAndEmail` | 12 | `firstName, lastName, companyName` (all required) | Phone + email in one call from name + company. |
| `enrichPerson` | 12 | `linkedInUrl` **or** `email` (professional), optional `countryCode` (two-letter, avoids namesakes) | Full person profile plus `emails[]` and `phones[]`, same price as `findPhoneAndEmail`. Note the key is `linkedInUrl` here, not `personLinkedInUrl`. |
| `enrichPersonFromPersonalEmail` | 2 | `email` (required, a **personal** address) | Profile (`personalInformation.{displayName, firstName, lastName, headline, companyName, linkedInUrl, …}`, positions, schools) from a personal email; outside the EU only. |

## What it's for

- ✅ **Find-email escalation** — a different index than `FullEnrich` / `hunter`, so it can hit where the standard chain (FullEnrich 1 → hunter 0.5 → peopleDataLabs 4) misses. Slot it beside the other 1-credit alternates ([`../references/alternatives.md`](../references/alternatives.md), "Alt mid-tier").
- ✅ **Phone from an identifier the cheaper rungs rejected** — `findPhone` takes `email` or `personLinkedInUrl`; useful for the handful of high-value leads left after `prospeo` → `FullEnrich` → `waterfall` all missed.
- ❌ **First-stop anything** — every datagma action has a cheaper chain-leader: email starts at `FullEnrich.findEmail` (1, best hit rate) with `hunter` (0.5) behind it; phone starts at `prospeo.findPhone` (6).

## Patterns

### Pattern A — Escalation rung of the find-email chain

```bash
# Only on rows where the earlier rungs returned nothing
cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"datagma","actionSlug":"findEmail"}' \
  --records '[
    {"firstName":"Alice","lastName":"Smith","companyName":"Acme"},
    {"firstName":"Bob","lastName":"Jones","companyName":"Globex"}
  ]' \
  --wait-until-finished
```

All three fields are required — no domain-only or full-name variants. Every hit still flows to VERIFY: free pre-cull, then `waterfall.verifyEmail` (0.1).

### Pattern B — Last-rung phone lookup (gated)

```bash
# Qualified, high-value leads only — 12 credits each
cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"datagma","actionSlug":"findPhone"}' \
  --records '[{"personLinkedInUrl":"https://linkedin.com/in/alicesmith","email":"alice@acme.com"}]' \
  --wait-until-finished
```

Neither field is marked required in the schema — pass at least one identifier; both together give the best match odds.

## Common pitfalls

- **camelCase inputs** — `firstName`, `lastName`, `companyName`, `personLinkedInUrl` (note the capital `In`). Don't reuse the snake_case shapes from `waterfall` / `hunter` here.
- **`findPhoneAndEmail` saves nothing.** 12 credits — more than `FullEnrich.findPhoneAndEmail` (8) and the same as `findPhone` alone, so the "free" email is only worth it if you'd otherwise pay both. If the email rung already ran, calling it re-bills work you've done.
- **`companyName`, not domain** — `findEmail` / `findPhoneAndEmail` key on the company **name**; there is no domain input, so ambiguous names ("Apex") depress the hit rate.
- **12 credits buys a lot elsewhere** — two independent attempts on the cheaper phone chain (`prospeo` 6 + `FullEnrich` 7 escalation is 13) or 120 verifications. Gate per [`../references/cost-discipline.md`](../references/cost-discipline.md).

## Anti-patterns

- **Phone actions in a default pipeline.** Phone lookup is gated to qualified leads in every recipe; at 12/record an ungated batch is the fastest way to burn a budget.
- **Skipping verification because the email "came with" the phone.** `findPhoneAndEmail` output is a finder result like any other — VERIFY stage (`waterfall.verifyEmail`, 0.1) still applies.

## Position in the waterfall

- `findEmail` — **CONTACT stage, escalation rung**: after `FullEnrich` (1) and the 0.5 mid-tiers (`hunter` / `prospeo` / `findyMail` / `leadMagic`), beside the other 1-credit alternates. Demote it for the batch if it misses on the pilot's first ~10 rows.
- `findPhone` / `findPhoneAndEmail` — **CONTACT stage, last rung** of the phone chain: `prospeo` (6) → `FullEnrich` (7) → `waterfall` (7) → **datagma (12)** → `cleon1` (15, premium).
- Every found email flows to **VERIFY** (`waterfall.verifyEmail`, 0.1) before activation.

## Recurring use

No scheduled fit — per-record enrichment only; every datagma action is an escalation rung, never a monitor.

- **In-play gate:** `findEmail` runs only where `email` is still empty *and* the earlier rungs already missed; `findPhone` / `findPhoneAndEmail` (12) additionally gate on an empty phone field **and** the qualified-lead condition — the anti-pattern above ("ungated batch") applies doubly to a play that re-evaluates its segment.
- **Stability:** a filled email or phone doesn't improve on re-lookup — re-running datagma on enriched rows re-bills last-rung prices for the same data.

## Action shape

`{"kind":"connector","integrationSlug":"datagma","actionSlug":"<slug>"}`. **No `connectorUuid` in `config`.**
