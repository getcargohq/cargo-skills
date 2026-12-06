# Alternative provider chains

When the priority stack (salesNavigator / aiArk / waterfall / FullEnrich / apolloio / theirStack / peopleDataLabs) can't serve the user's criteria, swap in providers from the long tail.

For every alternative, see [`stage-action-map.md`](stage-action-map.md) for the cheapest credits-based action per stage across the full 136-integration catalog.

## When to swap providers

Only swap when:

1. **Filter mismatch**: priority provider doesn't expose the filter you need (e.g., salesNavigator can't filter by funding round → escalate to peopleDataLabs.queryCompanies).
2. **Coverage gap**: priority provider doesn't have data for the niche (e.g., local SMBs aren't well-covered by salesNavigator → escalate to serper.searchPlaces).
3. **Premium quality required**: cheap email/phone finders missed → FullEnrich was already the priority answer; further escalation goes to multi-source like waterfall.findPhone (7 credits).

Default rule: **don't swap to chase 2× cheaper if hit-rate drops 30%**. Misses mostly bill 0, but every row one rung misses is re-run at the next, pricier rung — so a chain's total spend is set by hit rate as much as by per-hit cost.

## Sourcing alternatives

| Goal | Priority | Alternative | When to swap |
|---|---|---|---|
| At-scale lead search | FullEnrich.searchPeople (**0**) **or** salesNavigator.searchLeads (0.2) | icypeas.findPeople (0.02 per 100 records) | When LinkedIn coverage is thin (e.g., privacy-focused industries). |
| At-scale account search | FullEnrich.searchCompanies (**0**), salesNavigator.searchAccounts (0.2) **or** aiArk.searchCompanies (0.01) | oceanio.searchCompanies (1) | aiArk is 20× cheaper and takes lookalike seeds (≤5 domains), oceanio when the filter is technographic / web-traffic shaped. |
|   |   | peopleDataLabs.searchCompanies (3) for cargo-filter shape, or queryCompanies (3) for SQL | When salesNavigator's filters miss (funding, complex bool). PDL has no investor field: investor sourcing goes to `theirStack.searchCompanies` (`company_investors_partial_match_or`). |
| Tech-intent sourcing | theirStack.searchJobs / searchCompanies (0.5 per returned item) | (no priority alternative — theirStack IS priority) | n/a |
| SMB / local | (none in priority — priority skips SMB) | serper.searchPlaces (0.05), firecrawl.scrape (0.05 / item) | Always for local/storefront. |
| Visitor de-anonymization | (none — niche) | snitcher.searchSessions (0) | Always for visitor ID — free credits-tier. |
| Warm-intro sourcing | (none — niche) | theSwarm.searchWarmIntrosToCompany (2) | When the goal is intros, not pure prospecting. |

## Person enrichment alternatives

| Goal | Priority | Alternative | When to swap |
|---|---|---|---|
| Person enrichment (LinkedIn URL in hand) | aiArk.enrichPerson (0.1) | linkedin.enrichProfile (0.25) | When you only need LinkedIn-anchored details and no email. |
|   |   | prospeo.enrichLinkedin (0.5) | Second opinion on a URL-anchored miss. |
| Person enrichment (name + company) | waterfall.enrichContact (2) | apolloio.enrichPerson (1, **9** with phone reveal, priority) | The niche-coverage rung — promote per-batch when a pilot shows Apollo hits where aiArk/waterfall miss (investor-backed, portfolio niches). |
|   |   | hunter.enrichPerson (1) | Cheap mid-tier alternative. |
| Reverse email → person | (none in priority) | FullEnrich.reverseEmailLookup (1) | Always for email → LinkedIn. |
| Person backfill (heavyweight) | peopleDataLabs.enrichPerson (3) | (none cheaper for heavyweight) | n/a |

## Company enrichment alternatives

| Goal | Priority | Alternative | When to swap |
|---|---|---|---|
| Company firmographics | aiArk.enrichCompany (0.01) | companyEnrich.enrichByDomain (0.25) | Fuller field set. Promote whenever 0.01 comes back thin. |
|   |   | linkedin.enrichCompany (0.25) | When LinkedIn-anchored details are sufficient. |
|   |   | apolloio.enrichOrganization (1, priority) | The niche-coverage rung — when the cheaper rungs miss and LinkedIn doesn't have it. |
| Company technographics | builtwith.getDomainSummary (**0**) | theirStack.searchTechnologies (0.5) | When you want catalog-style "show me the tech list" rather than per-domain detection. |
|   |   | builtwith.enrichDomain (1) | Full stack detail on the rows the free summary left ambiguous. |

## Find email alternatives

The first move for a plain email, phone or verify job is the workspace's preset tool, not a provider from these tables: see [`waterfall-strategy.md`](waterfall-strategy.md#start-here-the-workspaces-preset-tools). The tables are for the hand-rolled chain, when the tool is missing or the user wants a custom provider order.

| Goal | Priority | Alternative | When to swap |
|---|---|---|---|
| Find email (first move) | Find email preset tool (1.1 to 4 on a hit, roughly 0 on a miss) | the provider rows below | Tool missing, or a custom provider order, a provider it does not call, or per-row provenance is wanted. |
| Find email (LinkedIn URL in hand) | aiArk.enrichPerson (0.1) | — | Returns a verified email with the profile and bills 0 when it finds none; run the finders below only on the residue. |
| Find email (default) | FullEnrich.findEmail (1) | hunter.findEmail (0.5) | When budget critical AND okay with lower hit rate. |
|   |   | icypeas.findEmail (0.1) | Cheap last-resort for very large lists. |
|   |   | findyMail.findEmail (0.5) | Mid-tier alternative; sometimes finds what hunter misses. |
|   |   | leadMagic.findEmail (0.5) | Mid-tier alternative. |
|   |   | dropcontact.findEmail (1) | Better for French/EU data. |
|   |   | datagma.findEmail (1) | Alt mid-tier. |

## Verify email alternatives

| Goal | Priority | Alternative | When to swap |
|---|---|---|---|
| Verify email (first move) | Verify email preset tool (0.2) | waterfall.verifyEmail (0.1) | Half the price by hand; returns `email_status` instead of `status` / `is_safe`. |
| Verify email (by hand) | waterfall.verifyEmail (0.1) | icypeas.verifyEmail (0.01) | When verifying very large lists (10× cheaper). |
|   |   | zeroBounce.verifyEmail (0.1) | Equivalent cost; different underlying provider. |
|   |   | kitt.verifyEmail (0.05) | Cheaper alternative. |

## Find phone alternatives

| Goal | Priority | Alternative | When to swap |
|---|---|---|---|
| Find phone (first move) | Find phone preset tool (3 to 7, `linkedinUrl` in) | aiArk.findMobilePhone (0.5) | Mobile-only and budget tight: run aiArk first, the tool on its misses. |
| Find phone (mobile, URL in hand) | aiArk.findMobilePhone (0.5) | prospeo.findPhone (3) | Landline/DID fallback; escalate from aiArk on a mobile miss. |
| Find phone (no URL / mobile missed) | FullEnrich.findPhone (6) | prospeo.findPhone (3) | Cheaper first attempt; escalate to FullEnrich on a miss. |
|   |   | forager.findPhone (5) | Mid-tier. |
|   |   | findyMail.findPhone (5) | Mid-tier. |
|   |   | cleon1.findPhoneFromLinkedin (15) | Premium; only for high-value leads where standard sources fail. |

## LinkedIn URL alternatives

| Goal | Priority | Alternative | When to swap |
|---|---|---|---|
| Resolve LinkedIn from name+company | linkedin.findProfileUrl (0.25) | (no cheaper credible alternative) | n/a |
| Resolve LinkedIn from email | FullEnrich.reverseEmailLookup (1) | (no cheaper credible alternative) | n/a |

## When the priority stack genuinely can't serve the goal

Examples:
- "Find every TikTok creator with > 10k followers" — no priority provider has this; need apify.* or specialized scrapers.
- "Get GitHub stars over time for a list of repos" — github connector + custom enrichment.
- "Find every company that uses Stripe Atlas" — niche; might require custom scraping via firecrawl.

For these: defer to [`../SKILL.md`](../SKILL.md) and its [`../agents/execution-plan-creator.md`](../agents/execution-plan-creator.md), which builds a custom chain citing the right long-tail providers.

## Always escalate to a workspace report

If the priority stack misses AND no documented alternative covers the gap, file a `cargo-ai workspaceManagement report create` describing the missing capability. See [`../../cargo-workspace-management/SKILL.md`](../../cargo-workspace-management/SKILL.md) (Reports section).
