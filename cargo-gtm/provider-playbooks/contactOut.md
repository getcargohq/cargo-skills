---
provider: contactOut
category: contact
last-reviewed: 2026-07-09
---

# contactOut (ContactOut)

LinkedIn-URL-anchored contact info — emails and phones from a profile URL, plus a filter-based people/company search. **Mid-tier fallback**: reach for it when the priority stack (aiArk → FullEnrich → waterfall) misses, or for its free company-domain lookup.

> **Email, phone and LinkedIn-from-email default to Cargo's native tools, not to this provider.** Find email (`email_waterfall`), Find phone (`phone_waterfall`), Find LinkedIn URL from email (`find_linkedin_url_from_personal_email`) and Verify email (`email_validator`) are Cargo-maintained waterfalls with far higher coverage than any single provider ([`../SKILL.md`](../SKILL.md#contact-data-cargos-native-tools-first-mandatory-default)). The chains and "default" rungs on this page rank the single-provider tier, which runs only when the user names a provider, explicitly asks for the cheapest path, or the tool is missing from the workspace. Say which.

## Credits-based actions

| Action | Cost | Inputs | Use for |
|---|---|---|---|
| `enrich` (company) | **0** | `objectType:"company"`, `companyDomain` | Free company profile from a domain (size, industry, revenue, funding, …). |
| `enrich` (contact) | 1 / 4 / 8 | `objectType:"contact"`, `linkedinUrl`, `includePhone`, `emailType` | Contact from a LinkedIn URL. 1 = profile only; 4 = + emails (`emailType` set) or `includePhone: true`; 8 = both. |
| `search` | 1 or 3 **per item** | `objectType:"people"|"company"`, `filters`, `dataTypes`, `revealInfo` | People/company search. People: 1/item; `revealInfo: true` (emails + phones in response) = 3/item. Company search (`objectType:"company"`) has no credit rule and bills **0**; its filters are `name` / `domain` / `location` (`values`), `size` / `industries` / `min_revenue` / `max_revenue` (`autocompleteValues`), `hq_only` (`booleanValue`), `year_founded_from` / `year_founded_to` (`value`). |

Cost is driven by the **config you request**, not the data returned: asking for phone (`includePhone: true`) prices the contact enrich at 4 (8 with emails) even before you know a phone exists.

## What it's for

- ✅ **Emails/phone when you already hold the LinkedIn URL** — `enrich` is keyed on `linkedinUrl` only; no name/domain fallback inputs.
- ✅ **Free company lookup** — `enrich` with `objectType: "company"` costs 0 credits and returns firmographics (`size`, `industry`, `revenue`, `employees`, `funding`, …).
- ✅ **Phone under the prospeo price point** — contact enrich with `includePhone` is 4, below `prospeo.findPhone` (6); asking for emails in the same call makes it 8.
- ❌ **Primary people sourcing** — `search` at 1/item (3/item revealed) vs `salesNavigator.searchLeads` at 0.2. Mid-tier when other sources miss (see [`../references/stage-action-map.md`](../references/stage-action-map.md)).
- ❌ **Enrichment without a LinkedIn URL** — resolve the URL first ([`../recipes/linkedin-url-lookup.md`](../recipes/linkedin-url-lookup.md)) or use `waterfall.enrichContact` (2), which accepts name/domain/email.

## Patterns

### Pattern A — Contact enrich from a LinkedIn URL

```bash
cargo-ai orchestration action execute \
  --action '{"kind":"connector","integrationSlug":"contactOut","actionSlug":"enrich"}' \
  --data '{
    "objectType": "contact",
    "linkedinUrl": "https://linkedin.com/in/alicesmith",
    "includePhone": false,
    "emailType": ["work"]
  }' \
  --wait-until-finished
```

`emailType` takes `"work"` and/or `"personal"`. Always pass `includePhone` and `emailType` explicitly — the contact branch of the schema requires them, and each one you add moves the price tier (base 1 → +emails or +phone 4 → both 8).

### Pattern B — Free company profile

```bash
cargo-ai orchestration action execute \
  --action '{"kind":"connector","integrationSlug":"contactOut","actionSlug":"enrich"}' \
  --data '{"objectType":"company","companyDomain":"acme.com"}' \
  --wait-until-finished
```

Zero credits. Worth a probe before paying `waterfall.enrichCompany` (1) on unmatched-by-cargo companies.

### Pattern C — People search, reveal only the keepers

```bash
# Step 1 — search WITHOUT revealing (1/item): filter and shortlist first
cargo-ai orchestration action execute \
  --action '{"kind":"connector","integrationSlug":"contactOut","actionSlug":"search"}' \
  --data '{
    "objectType": "people",
    "filters": [
      {"name": "job_title", "values": ["VP Sales", "Head of Sales"]},
      {"name": "location", "values": ["Germany"]},
      {"name": "current_titles_only", "booleanValue": true}
    ],
    "dataTypes": ["work_email"]
  }' \
  --wait-until-finished
# Step 2 — enrich only the shortlist via Pattern A (or re-search with revealInfo: true)
```

The `filters` array is discriminated by `name`: list-type filters (`skills`, `education`, `location`, `company`, `domain`, `job_title`) take `values`; catalog filters (`industry`, `company_size`, `years_of_experience`, `years_in_current_role`) take `autocompleteValues`; toggles (`current_titles_only`, `current_company_only`, `include_related_job_titles`) take `booleanValue`; `name` (person name) takes `value`. `dataTypes` (`personal_email` / `work_email` / `phone`) filters to profiles that *have* that data without revealing it.

## Common pitfalls

- **`revealInfo: true` on a broad search.** Search is billed **per item returned** — 3/item revealed. Search unrevealed (1/item), shortlist, then reveal or enrich only the keepers.
- **Wrong value key for a filter.** Putting `values` where the filter wants `autocompleteValues` (or vice versa) fails validation — match the key to the filter name per the table above.
- **`includePhone: true` "just in case."** It raises the enrich price from 1 to 4 (from 4 to 8 with emails) and deducts phone credits whether or not you need the number. Default `false`; escalate only for phone-first plays.

## Anti-patterns

- **contactOut for bulk sourcing.** At 1–3/item, a 1,000-row search costs 1,000–3,000 credits; `salesNavigator.searchLeads` covers the same B2B ground at 0.2 (200 credits). Use contactOut search only when LinkedIn-anchored and priority sources miss.
- **Skipping verification.** Returned emails still go through `waterfall.verifyEmail` (0.1) — or `zeroBounce.verifyEmail` (0.2) as a second opinion — before any send.

## Position in the waterfall

- Contact enrich — **mid rung** of the email/phone chain: after aiArk + FullEnrich and above `waterfall.enrichContact` (2) at 4 with emails; its `includePhone` tier (4) sits below `prospeo.findPhone` (6), FullEnrich and waterfall (7), and 8 with emails.
- `search` — coverage fallback when salesNavigator/icypeas miss the segment.

## Recurring use

No scheduled fit — per-record enrichment only; a re-run `search` re-bills every item returned (1–3/item) for a mostly unchanged result set.

- **In-play gate:** run contact `enrich` only where the target field is still empty — gate on empty `email` (4-tier) or empty phone (4-tier, 8 with emails), and keep `includePhone: false` in the play config: it raises the price to 4 or 8 on every row the play re-touches.
- **The free rung is safe to repeat:** company `enrich` (0 credits) can sit ungated in a play — it never bills. Every paid action needs the empty-field gate.
- **Stability:** emails/phones behind a LinkedIn URL don't decay fast — re-enriching filled rows on a timer just re-bills unchanged data.

## Action shape

`{"kind":"connector","integrationSlug":"contactOut","actionSlug":"<slug>"}`. **No `connectorUuid` in `config`.**
