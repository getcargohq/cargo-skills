---
provider: oceanio
category: sourcing (lookalikes)
last-reviewed: 2026-07-09
---

# oceanio (Ocean.io)

Mid-tier company/people search and enrichment — four actions, all 1 credit. Its edge is **lookalike sourcing** (`searchCompanies` with `lookalikeDomains`: "companies like these three customers") plus technographic / web-traffic / e-commerce filters, and **cross-filtered search** (people filters and company filters combined in one call). Not in the priority stack: `salesNavigator` (0.2/item) stays the sourcing default and `aiArk.searchCompanies` (0.01/item) is the cheap lookalike path; come here when the filter is technographic / web-traffic / e-commerce-shaped or needs cross-filtered people+company search, before escalating to `peopleDataLabs` (4/item). See [`../references/stage-action-map.md`](../references/stage-action-map.md) (mid-tier rows).

## Credits-based actions

| Action | Cost | Inputs | Use for |
|---|---|---|---|
| `searchCompanies` | 1 **per returned record** | `companiesFilters`, `peopleFilters`, `limit` (default 25, max 100) | Company search: lookalikes, technographics, web traffic, revenue, e-commerce flags. |
| `searchPeople` | 1 | `peopleFilters`, `companiesFilters`, `limit` (default 25, max 100) | People search cross-filtered by their company's attributes. |
| `enrichCompany` | 1 | `company` object (`domain, name, linkedin, email, phone, countryCode, city, address, …` + socials) | Company enrichment from weak identifiers. |
| `enrichPerson` | 1 | `person` object (`email, linkedin, firstName, lastName, jobTitle, phone, …`) + `company` object | Person enrichment; company context improves matching. |

## What it's for

- ✅ **Lookalike TAM** — `companiesFilters.lookalikeDomains` seeds a search from best-customer domains; no priority-stack action does this.
- ✅ **Technographic + traffic filters** — `technologies`, `webTrafficVisitsFrom/To`, `ecommerce`, `mobileAppsFrom/To`, `revenues`, `companySizes` in one filter object (vs `theirStack` for job-posting-derived tech intent).
- ✅ **"People at companies like X"** — `searchPeople` accepts both filter objects: `peopleFilters` (`jobTitles`, `excludeJobTitles`, `names`, `seniorities`, `departments`, `countries`, `includeIds` / `excludeIds`) AND `companiesFilters` in the same call.
- ✅ **Dedupe-aware sourcing** — `includeDomains` / `excludeDomains` (companies) and `includeIds` / `excludeIds`, `excludeJobTitles` (people) keep already-owned records out of the paid pull.
- ❌ **Plain industry/size/geo sourcing** — `salesNavigator.searchAccounts` (0.2/item) is 5× cheaper, and `aiArk.searchCompanies` (0.01/item) 100×.
- ❌ **First-stop enrichment** — the ENRICH chain leads with `aiArk.enrichCompany` (0.01) and `linkedin` (0.25); oceanio is a same-price peer of `waterfall.enrichCompany` (1), so pick by pilot coverage.

## Patterns

### Pattern A — Lookalike company sourcing

```bash
cargo-ai orchestration action execute \
  --action '{"kind":"connector","integrationSlug":"oceanio","actionSlug":"searchCompanies"}' \
  --data '{
    "companiesFilters": {
      "lookalikeDomains": ["acme.com", "globex.com", "initech.com"],
      "countries": ["US"],
      "companySizes": ["11-50", "51-200"],
      "excludeDomains": ["bigco.com"]
    },
    "limit": 100
  }' \
  --wait-until-finished
```

Billed per returned record — set `limit` to the approved scope ([`../references/cost-discipline.md`](../references/cost-discipline.md)).

### Pattern B — People at companies matching a technographic filter

```bash
cargo-ai orchestration action execute \
  --action '{"kind":"connector","integrationSlug":"oceanio","actionSlug":"searchPeople"}' \
  --data '{
    "peopleFilters": {"jobTitles": ["VP Marketing", "CMO"], "seniorities": ["vp", "c_suite"]},
    "companiesFilters": {"technologies": ["shopify"], "countries": ["US"]},
    "limit": 50
  }' \
  --wait-until-finished
```

Enum values in both examples (`companySizes`, `seniorities`, `technologies`, …) are **illustrative** — fetch the real accepted values from the `listObjectFieldValues` autocomplete before building the filter (see pitfalls).

### Pattern C — Enrichment from weak identifiers

```bash
cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"oceanio","actionSlug":"enrichPerson"}' \
  --records '[
    {"person":{"firstName":"Alice","lastName":"Smith","jobTitle":"CTO"},"company":{"domain":"acme.com"}},
    {"person":{"linkedin":"https://linkedin.com/in/bobjones"}}
  ]' \
  --wait-until-finished
```

`enrichCompany` mirrors this: identifiers nest under a `company` object (plus an optional `people` array for known contacts) — accepts `domain`, `name`, `linkedin`, socials, a registration number, or a postal address, which makes it useful when domain-only enrichers miss.

## Common pitfalls

- **Inputs are nested objects.** Filters go inside `peopleFilters` / `companiesFilters`; enrich identifiers inside `person` / `company`. Flat top-level fields express nothing.
- **Filter values are opaque enums.** `companySizes`, `revenues`, `countries`, `states`, `seniorities`, `departments`, `industries`, `industryCategories`, `technologies` take provider-defined string values — inspect them via the `listObjectFieldValues` autocomplete (`cargo-ai connection connector autocomplete --connector-uuid <oceanio-connector-uuid> --slug listObjectFieldValues --params '{"fieldName":"seniorities"}'`) before building the filter; guessed strings silently mismatch.
- **`searchCompanies` bills per item, `searchPeople` per call** — the dump prices `searchCompanies` per returned record (`limit` = budget cap) while `searchPeople` is a fixed 1/execution.
- **Rate limit: 60 calls/minute** (spread) — the slowest in this group; batch accordingly.

## Position in the waterfall

- **SOURCE — mid-tier rung** (`searchCompanies` 1/item, `searchPeople` 1 flat): after `aiArk` (0.01–0.05/item) / `icypeas` (0.02 per 100 items) / `salesNavigator` (0.2/item), before `waterfall.searchProspects` (3/item) / `peopleDataLabs` (4/item). Promote it when the filter is technographic-first or needs people+company cross-filtering.
- **ENRICH — mid-tier rung** (both enriches at 1): peer of `waterfall.enrichCompany` (1) and `apolloio.enrichOrganization` (1); pilot 10 rows to pick by coverage.
- Sourced people flow on to CONTACT (`FullEnrich.findEmail`, 1) and VERIFY (`waterfall.verifyEmail`, 0.1) as usual.

## Recurring use

Lookalike discovery compounds — **re-run `searchCompanies` weekly as the seed list grows** (cadence table: [`../recipes/save-as-play.md`](../recipes/save-as-play.md)).

- **Dedup before paid nodes:** each re-discovery returns known winners again — refresh `lookalikeDomains` with new Closed-Won domains, keep owned accounts in `excludeDomains`, and dedup hits against the Companies model before any downstream enrichment bills.
- **Per-record billing recurs too:** `searchCompanies` bills per returned record on every scheduled run — hold `limit` at the approved scope so recurring pulls bill mostly-new rows.
- **In-play gate:** `enrichCompany` / `enrichPerson` (1) run only where the target enriched field is still empty — firmographics are stable; re-enriching a filled row re-buys the same data.

## Action shape

`{"kind":"connector","integrationSlug":"oceanio","actionSlug":"<slug>"}`. **No `connectorUuid` in `config`.**
