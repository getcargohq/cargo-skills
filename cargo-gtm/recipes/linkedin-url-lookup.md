# Recipe — LinkedIn URL lookup with strict identity validation

**Use when**: the user has a name and company (or email) and needs the correct LinkedIn profile URL.

**Trigger phrases**: "Find the LinkedIn for John Smith at Acme.", "Get LinkedIn URLs for all the contacts in this list.", "Find LinkedIn profiles from these personal emails."

**Holding an email instead of a name + company?** The default is Cargo's native **Find LinkedIn URL from email** tool, a maintained waterfall built for exactly this ([`../SKILL.md`](../SKILL.md#contact-data-cargos-native-tools-first-mandatory-default)). It takes a personal email (gmail and the like) and returns `linkedin_url`; first and last name improve the match. 1 to 4 credits per hit. A miss can still bill a little: one of its rungs, `enrichCrm`, charges on a miss.

Sample 20 rows first, with the emails (and names, when you have them) in `/tmp/email-records.json`:

```bash
# batch_rows: the helper defined in step 1 below (batch download CSV -> JSON)
# /tmp/email-records.json: [{"email":"jane.doe@gmail.com","firstName":"Jane","lastName":"Doe"}, ...]
B=$(cargo-ai orchestration action execute-batch \
  --action '{"kind":"tool","templateSlug":"find_linkedin_url_from_personal_email"}' \
  --records "$(cat /tmp/email-records.json)" --limit 20 \
  --wait-until-finished | jq -r '.batch.uuid')
batch_rows "$B" > /tmp/email-candidates-sample.json   # URL in cargo_linkedin_url
```

Report the sample's hit rate and the credits it spent, quote the remaining rows at that rate, and **stop until the user approves**. Then run the rest: `--limit` takes the first N rows, so the rest is `.[20:]` and no row is billed twice.

```bash
if [ "$(jq 'length' /tmp/email-records.json)" -gt 20 ]; then
  B=$(cargo-ai orchestration action execute-batch \
    --action '{"kind":"tool","templateSlug":"find_linkedin_url_from_personal_email"}' \
    --records "$(jq -c '.[20:]' /tmp/email-records.json)" \
    --wait-until-finished | jq -r '.batch.uuid')
  batch_rows "$B" > /tmp/email-candidates-rest.json
else
  echo '[]' > /tmp/email-candidates-rest.json   # the sample was the whole job
fi
jq -s 'add' /tmp/email-candidates-sample.json /tmp/email-candidates-rest.json > /tmp/email-candidates.json
```

Validation is just as mandatory here, but this path has its own shape: the tool writes `cargo_linkedin_url` (not step 1's `cargo_linkedin_profile_url`), and a personal email carries no company to compare against. Enrich each candidate, keeping the name and any company you do hold. `linkedin.enrichProfile` is 0.25 a row: over 20 candidates, quote 0.25 × the count and **wait for the user's approval** before running it.

```bash
B=$(cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"linkedin","actionSlug":"enrichProfile"}' \
  --records "$(jq -c '[.[] | select((.cargo_linkedin_url // "") != "")
                       | {linkedinUrl: .cargo_linkedin_url, email, firstName, lastName, companyName}]' /tmp/email-candidates.json)" \
  --wait-until-finished | jq -r '.batch.uuid')
batch_rows "$B" > /tmp/email-enriched.json
```

Then apply the step 3 gate with one change: check 1 (company) applies only to rows where you hold a company. Where you hold none, checks 2 (name) and 3 (active profile) must both pass, and say in the output that those rows were matched on name alone. `FullEnrich.reverseEmailLookup` (1) is the exception-only fallback (the user named it, asked for the cheapest path, or the tool is missing). The rest of this recipe is the name + company path.

## Why this recipe is its own thing

LinkedIn URL resolution is the single most error-prone enrichment task. Common ways naive flows fail:

- Same first+last name, different person, wrong company → false positive.
- Person changed jobs and the resolver returns the old company.
- Resolver returns a partial / contractor profile instead of the FTE.
- Provider has stale data and returns a profile that no longer exists.

The fix is **strict cross-validation**: never trust the first hit. Always verify identity by enriching the candidate URL and checking the company match.

## Recipe

### Step 1 — Resolve a candidate URL

Use `linkedin.findProfileUrl` (0.25 cred) — cheapest credible source.

`execute-batch --wait-until-finished` prints the batch object, not rows. Rows come from `batch download`: a signed CSV of each input record's columns plus every output key as `cargo_<key>`. This helper turns it into JSON for jq:

```bash
batch_rows() {
  curl -fsSL "$(cargo-ai orchestration batch download --uuid "$1" | jq -r .url)" \
    | python3 -c 'import csv,json,sys; json.dump(list(csv.DictReader(sys.stdin)), sys.stdout)'
}

B=$(cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"linkedin","actionSlug":"findProfileUrl"}' \
  --records '[
    {"fullName":"John Smith","companyName":"Acme"},
    ...
  ]' \
  --wait-until-finished | jq -r '.batch.uuid')
batch_rows "$B" > /tmp/candidates.json   # URL in cargo_linkedin_profile_url
```

### Step 2 — Validate by enriching the candidate profile

Run `linkedin.enrichProfile` (0.25 cred) on the candidate URL. Compare the returned company against the input company.

```bash
# fullName and companyName ride along so the gate can compare against them
B=$(cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"linkedin","actionSlug":"enrichProfile"}' \
  --records "$(jq -c '[.[] | select((.cargo_linkedin_profile_url // "") != "")
                       | {linkedinUrl: .cargo_linkedin_profile_url, fullName, companyName}]' /tmp/candidates.json)" \
  --wait-until-finished | jq -r '.batch.uuid')
batch_rows "$B" > /tmp/enriched.json
```

### Step 3 — Apply the validation gate

A candidate is **valid** only if **all** of these hold:

1. The enriched profile's current `company` or `company_domain` (CSV `cargo_company`, `cargo_company_domain`) matches the input company (case-insensitive, allow common variations like "Inc", "GmbH", "Ltd" stripped).
2. The enriched profile's `full_name` matches the input first+last name (case-insensitive; allow accents normalized).
3. The profile's `current_company_join_year` is more recent than 1990 (sanity check that the profile is real and active).

If any check fails, **reject the candidate** rather than guess.

### Step 4 — Fallback for rejected candidates

For rejected candidates, escalate via an email lookup (only useful if you have an email). Which one depends on the address:

- **A personal email** (gmail and the like): the native Find LinkedIn URL from email tool, `{"kind":"tool","templateSlug":"find_linkedin_url_from_personal_email"}`, as at the top of this recipe. It returns `linkedin_url` (column `cargo_linkedin_url`) and no company, so validate it the way the email path at the top of this recipe does: enrich `cargo_linkedin_url`, and gate on the input company you already hold for this row.
- **A work email**: no native tool takes one, so this is the input-missing exception. Run `FullEnrich.reverseEmailLookup` (1), which returns the company the gate needs. When the user asked for the cheapest path, `aiArk.reverseLookup` (0.05, input `search`, bills 0 on no match) can run first, with this call only on its misses:

```bash
cargo-ai orchestration action execute-batch \
  --action '{"kind":"connector","integrationSlug":"FullEnrich","actionSlug":"reverseEmailLookup"}' \
  --records '[{"email":"john.smith@acme.com"}, ...]' \
  --wait-until-finished > /tmp/reverse.json
```

`reverseEmailLookup` returns the LinkedIn URL as `profile.linkedin_url` and the current company as `profile.position.company` (`name`, `domain`); apply the same validation gate from step 3.

If that also fails: mark the row as "unresolved" and surface to the user. Do **not** return a low-confidence URL.

### Step 5 — Output the validated set

Only the rows that passed the validation gate get written back. Mark unresolved rows explicitly so the user can decide whether to research manually.

## Credit budget

| Per validated contact | Cost |
|---|---|
| `linkedin.findProfileUrl` | 0.25 |
| `linkedin.enrichProfile` (validation) | 0.25 |
| Email fallback (~30% of cases): Find LinkedIn URL from email tool for personal emails (1 to 4, + 0.25 validation), `FullEnrich.reverseEmailLookup` for work emails (1) | ~0.3 to 1.3 |
| **Effective: ~0.9 to 1.8 cred per resolved contact** on the name + company path (with ~80% resolution rate) |
| Personal-email path: Find LinkedIn URL from email tool (1 to 4 per hit) + `linkedin.enrichProfile` validation (0.25) | **~1.25 to 4.25 per resolved contact** |

## Common pitfalls

- **Don't skip step 3.** A first-pass `findProfileUrl` hit rate is ~70%; an unvalidated rate is ~50% (false positives bring it down). Validation gate is mandatory.
- **Don't normalize the company name aggressively.** "Acme Corp" matching "Acme Inc" is fine; "Acme Software" matching "Acme Pharmaceuticals" is not — keep the suffix awareness loose, the noun-phrase strict.
- **Don't accept candidates with an empty `company`.** That usually means the person is between jobs; the LinkedIn profile may be stale or the resolver's match was wrong.

## Action shape rules

`{"kind":"connector","integrationSlug":"linkedin","actionSlug":"findProfileUrl"}`. **No `connectorUuid` in config.** Per-record data: `fullName` (required), `companyName` (optional — improves matching). If the source data has separate first/last columns, concatenate them into `fullName` first (see [`../provider-playbooks/linkedin.md`](../provider-playbooks/linkedin.md)).
