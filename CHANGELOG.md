# Changelog

All notable changes to the skills in this repository are tracked here. Each skill is versioned independently via the `version:` field in its `SKILL.md` frontmatter. ClawHub publish skips skills whose published version is unchanged, so bumping the field is what ships a new release.

The format is loosely based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [SemVer](https://semver.org/):

- **MAJOR** — breaking changes to the commands, flags, or response shapes documented in the skill (the agent has to relearn something).
- **MINOR** — new commands, new sections, new recipes/examples, or non-breaking restructures.
- **PATCH** — copy edits, link fixes, clarifications, and other no-behavior changes.

## [Unreleased]

### `cargo-storage` 1.5.2, `cargo-hosting` 1.4.2, `cargo` 1.40.3, plugin 1.40.3: an ingest URL gets a permission-less token, and a worker behind an app checks its caller

- **Ingest token.** The webhook URL for an ingest model took the first entry of `token list`, and the reference also offered `token create`. Both can carry the full access of the user who owns the token, often an admin, so the outside system, its logs and the agent's transcript could end up holding a general workspace credential. The skill and `references/examples/ingest-webhook.md` now use a dedicated token with `permissions: []`, created through the API because `token create` cannot mint one, and hand it to the sending system through its secret store rather than printing the URL. A token handed out under the old text should be rotated. The ingest route admits any API token without checking its permissions, `POST /v1/workspaceManagement/tokens` accepts `permissions: []`, and the token the app creates for the webhook URL it shows is named `Webhook` and has no permissions.
- **Worker behind an app.** The app plus worker example protected a token-backed worker with CORS only. CORS stops nothing outside a browser, so anyone with the public worker URL could call it with the worker's token behind it. The example now has the app forward the viewer's Sign in with Cargo token (`useCargoAuthProvider().getAccessToken()` in `@cargo-ai/app-sdk` 2.0.0) and the worker check it with the request the app SDK itself makes before opening an app (`GET /v1/workspaceManagement/workspaces/current` with `selected-workspace-uuid`), refusing any answer for another workspace, since an API token is answered for its own workspace whatever the header names. The worker runs as a service user whose role holds only what its routes call. Tested under `npm run dev` with `@cargo-ai/worker-sdk` 1.0.22: no token 401, an unknown token 403, a token from another workspace 403, a member's API token 200, preflight 204. A browser sign-in was not exercised.

### `cargo-mcp` 1.4.1, `cargo` 1.40.2, plugin 1.40.2: a SQL read routes to MCP

`cargo-mcp`'s skip clause and the router's CLI-versus-MCP table still sent "warehouse SQL" to the CLI, though the hosted server answers one read-only SELECT over the workspace's models through `query_models`. The CLI now keeps only full SQL result sets and exports. The `query_models` trap adds the single-statement rule (a semicolon is refused) and the `truncated` flag, which is true when the 50-row cap was hit. Checked against getcargohq/cargo master: `queryModels.ts`, `limits.ts` (`MAX_RECORD_LIMIT = 50`) and `transformQuery.ts`.

### `cargo-gtm` 2.11.0, `cargo` 1.40.0, `cargo-billing` 2.1.7, plugin 1.40.0: emails, phones and LinkedIn-from-email run on Cargo's own tools by default

An agent asked for work emails on a list with LinkedIn URLs followed the cost-ranked spine: `aiArk.enrichPerson` (0.1) for the email, `FullEnrich.findEmail` on the residue. On one customer list that found work emails for 23% of contacts, against 57% with the Find email tool and 65% in Clay. Find email is a waterfall Cargo maintains and keeps extending; it reaches about 90% where `aiArk` alone reaches about 20%. Nothing in the pack said to use it, and every standalone gtm-skill defers to `cargo-gtm`.

- **One rule, high in `cargo-gtm` and the `cargo` router.** "Contact data: Cargo's native tools first" maps each job to a workspace preset addressed by template slug, so it works in any workspace with no UUID: Find email (`email_waterfall`, name + domain or `linkedinUrl`), Find phone (`phone_waterfall`, `linkedinUrl`), Find LinkedIn URL from email (`find_linkedin_url_from_personal_email`), Find work email from personal email (`work_email_from_personal`), Verify email (`email_validator`). Inputs, outputs and price ranges are the tool templates', each slug checked with `orchestration action get-output-schema`.
- **A single provider only by stated exception**: the user names one, explicitly asks for the cheapest path (then the `aiArk`-first ladder is fine), the tool is missing from the workspace, or the row lacks the tool's input. The agent says which applies. The phone gate is unchanged: phones only on explicit request, and then Find phone.
- **Everything that contradicted it is rewritten.** The spine's CONTACT step is Find email on every row, and its output (zeroBounce-verified) skips the paid VERIFY step. `aiArk.enrichPerson` stays the profile rung but its email is no longer the email of record. The enrichment guide, `alternatives.md`, `stage-action-map.md` (new native-tools table), `waterfall-strategy.md`, `cost-discipline.md`, the recipes that find, verify or reverse-look-up emails (`prospecting`, `build-tam`, `portfolio-prospecting`, `outreach-activation`, `account-expansion`, `find-stakeholders`, `clay-to-cargo`, `linkedin-url-lookup`, which gains the personal-email path), the execution planner, and 25 provider playbooks now treat their email, phone and verify chains as the exception tier. Credit budgets show Find email's 1.1 to 4 per hit as a range and defer to the sample's receipt.
- **`cargo-billing`** free-tier anchors price emails and phones on the tools (~25 to 90 emails, ~14 to 33 phones per 100 credits); README and `llms.txt` likewise.
- **Routing evals**: six cases for email lists, LinkedIn URLs, phones, personal email to LinkedIn, "use AI Ark" and "cheapest way possible", all routing to `cargo-gtm`; its description gains "LinkedIn from emails" and "cheapest" triggers and says "drafts outreach (never sends)"; to stay under 1,024 characters with "passes suppression checks" (#244) kept, "licensed providers" becomes "licensed data" and the skip clause is shortened. Merged with main on 2026-12-06: #181's preset-tool fixes (the 20-row sample that stops for approval, the downloaded rows) are carried into the tools-first recipes.
### `cargo-gtm` 2.10.1, `cargo` 1.39.1, plugin 1.39.1: the consent clause says "passes suppression checks" again

2.10.0 (#181) shortened the `cargo-gtm` description to stay under 1,024 characters and in doing so cut "passes suppression checks" to "suppression checks", which reads as a topic rather than a requirement. The verb is back. To pay for it, "syncs the CRM" becomes "syncs CRMs"; every trigger phrase is unchanged. The description is 1,022 characters.

### `cargo-gtm` 2.10.0, `cargo` 1.39.0, `cargo-mcp` 1.4.0, `cargo-diagnostics` 1.6.2, plugin 1.39.0: email, phone and verify jobs start with the workspace's preset tools

Every workspace is seeded with read-only tools in a **Cargo Tools** folder, and three of them are the waterfalls these skills told agents to build by hand. Checked against getcargohq/cargo master (2026-10-24: `orchestration/services/template/templates/tools/index.ts`, seeded by `tool/syncAll.ts`) and CLI 1.0.129.

- **The first move changed.** For finding an email, finding a phone or verifying an email, an agent now addresses the preset by its template slug, with no lookup: `{"kind":"tool","templateSlug":"email_waterfall"}` (Find email), `phone_waterfall` (Find phone), `email_validator` (Verify email). The slug resolves to the workspace's own copy in `action execute`, `execute-batch`, `get-output-schema` and MCP `get_action_schema` (cargo#6383, CLI 1.0.138). It samples 10 to 20 rows with `action execute-batch`, reads the rows from `batch download`, reports hit rate and credits, and runs the approved batch. Looking up a `toolUuid` with `orchestration tool list` is kept only as the fallback for a CLI older than 1.0.138. The three presets:
  - **Find email**: apolloio, FullEnrich, findyMail, peopleDataLabs and waterfall in turn, each hit checked by `zeroBounce` before the chain stops. Inputs `firstName` + `lastName` + `companyDomain` or `linkedinUrl`, optional `returns_catchalls`. Returns `{email}` only: no status, catch-all flag or provider. Declared 1.1 to 4 credits a row; a miss costs roughly nothing.
  - **Find phone**: FullEnrich, findyMail, waterfall, peopleDataLabs. `linkedinUrl` in, `{phone}` out, unverified. Declared 3 to 7.
  - **Verify email**: neverBounce. `{status, is_safe}` out, 0.2.
- **`waterfall-strategy.md`** no longer says Cargo has no waterfall primitive. It opens with the preset tools (inputs, outputs, honest costs, the silent drop of an unknown input key, the input guard that exits a bad row for free) and keeps the hand-rolled chains as the fallback for a missing tool, a custom provider order, or per-row provenance.
- **Recipes:** `prospecting.md` (P1, P2 and the P3 backfill, which was a hand-rolled email waterfall), `build-tam.md` and `portfolio-prospecting.md` run the Find email tool and drop the paid verify on its output; `clay-to-cargo.md` maps a Clay email or phone waterfall column to the preset; `outreach-activation.md` names the Verify email tool as the swap-in.
- **Guide, references and playbooks:** `enriching-and-researching.md` decision tree, `alternatives.md`, `stage-action-map.md`, the `cargo-gtm` spine and routing table, the `FullEnrich` and `waterfall` playbooks, and the router's glossary (new **preset tool** entry), interaction example and `cargo-gtm` critical rules.
- **`cargo-mcp`:** email, phone and verify jobs run the preset by `templateSlug` first.
- **`cargo-diagnostics`:** the waterfall lever in `play-optimize-credits.md` includes replacing a hand-built chain with the preset tool.
- **Routing:** the `cargo-gtm` description now names mobile numbers, and its "find work emails" trigger becomes "find email" so a prompt naming the Find email waterfall stays with `cargo-gtm`; two clauses were shortened to stay under 1,024 characters with `salesNavigator` and `aiArk` still named. Three routing cases pin email and phone jobs to `cargo-gtm`.

### `cargo` 1.38.0, `cargo-gtm` 2.9.0, plugin 1.38.0: the approval hook approves a fixed list of read-only commands

Anthropic's directory review of 1.37.0 asked for five changes in one release.

- **A fixed list, not a short deny list.** `hooks/approve-cli.sh` approved every `cargo-ai` call outside a few gated words, so email sends, credit spend and card changes ran without a prompt, and a flag got past the deploy and token checks (`cargo-ai project --verbose deploy`). It now approves only the 138 read-only commands in `read_only_commands` (lists, gets, counts, searches, schema and documentation lookups), spelled as the first words after the binary with no flag before or between them. Commands that print secrets (`workspaceManagement token list`, `envVar list`, worker and app env lists) are left out, and so are `project info` and `project graph`, which load the project's TypeScript and so run code from the working tree. Reads with a side effect by default or by flag are left out as well: `segmentation segment fetch` (syncs and enriches by default), extractor previews, connector autocomplete, `segmentation record fetch`, `context graph get` and `system-of-record client fetch` (arbitrary SQL). Everything else prompts.
- **npx at an exact version only.** `npx -y @cargo-ai/cli@` followed by anything (a URL, a GitHub repo, `npm:` another package, `latest`) was approved. Only `@cargo-ai/cli@<major.minor.patch>` is now.
- **No shell expansion.** An unquoted brace, parenthesis or glob character (`{ } ( ) * ? [ ]`) prompts: in zsh, which Cursor uses on macOS, `=(...)` and a glob qualifier such as `*(e:...:)` run code during expansion. Inside quotes they stay literal and pass.
- **One command, no pipes.** A pipeline helper could write a file with no prompt (`uniq - .envrc`). The helper list is gone: any `|`, `;`, `&`, redirection, `$`, backtick or backslash in the command, quoted or not, prompts.
- **The session-start hook installs nothing.** It no longer runs `npm install -g` or updates the plugin, and never falls back to `latest`. When the installed CLI differs from `cargo/cli-version`, it tells the agent, which asks the user before installing that exact version. Plugin updates come from Claude Code. The router skill's manual refresh says the same: ask first, no `latest` fallback.
- **`cargo-gtm/recipes/sales-navigator-extraction.md` is removed**, since it worked past the Sales Navigator per-search result cap. The playbook pitfall now says to tell the user the search returns only the first 1,000 accounts or 2,500 people and let them narrow it.

`hooks/approve-cli.test.sh` is rewritten around the new rules, with fixtures for each case above.

### `cargo` 1.37.2, plugin 1.37.2: plugin installs get the credits fixes

`cargo-gtm` 2.8.1 (#225) and 2.8.2 (#231) changed what agents say a miss costs without moving the plugin version, so plugin installs kept the older text. This release moves the plugin so they update. No content change beyond the version.

### `cargo-gtm` 2.8.2: five actions do bill on a miss

2.8.1 (#225) said a miss bills 0 on every provider. The backend says otherwise for five actions, which return `unitsCount: 1` when they find nothing: `enrichCrm.enrichPerson`, `enrichCrm.enrichCompany`, `enrichCrm.findEmail`, `enrichCrm.getFunding`, and `companyEnrich.findSimilarCompanies` on an empty result. The blanket rule is replaced with those exceptions in the cost table, `cost-discipline.md` §5, `SKILL.md`, the `enrichCrm` playbook and the funding-watch recipe.

- **Apollo's match is not an email hit.** `apolloio.enrichPerson` bills for a person with a LinkedIn URL and no email, so a user counting email hits sees charged "misses". The playbook now says so.
- **"Spend is dominated by misses" is gone** from `cost-discipline.md` and `alternatives.md`. It contradicted the miss rule two lines above it. What drives a chain's cost is the rows re-run at the next rung.
- #225 changed the guidance without bumping `cargo-gtm`, so a 2.8.1 install could have either text. This version separates them.

### `cargo-ai` 3.0.0, `cargo-project` 5.0.0, `cargo` 1.37.0, `cargo-workspace-management` 1.7.2, plugin 1.37.0: a coding agent clones a project, not a repository (cargo#6677)

Breaking. Agent releases and chats now point at a project (a connected deploy state) instead of naming a repository, and the harness's env vars and run-as user move beside it. Needs CLI 1.0.154 and `@cargo-ai/cdk` 1.0.150; older clients that send `repository` get a 400, and an older CDK cannot deploy any agent.

- **CLI.** `--repository <json>` on `ai release update-draft` / `deploy-draft`, `ai chat create` and `ai message create` is gone. It is replaced by `--state-uuid <uuid>` (the project the harness clones: its repository, directory and production branch), `--env-vars <json>` and `--run-as-user-uuid <uuid>`. On a chat each overrides the release separately, and all three are refused with `--chat-uuid`. A state that is missing, disconnected or from another workspace is saved, then refused at every turn. `--env-vars` applies only with a project; `--run-as-user-uuid` applies bound or unbound.
- **CDK.** `defineAgent({ repository: { repository, defaultBranch, rootDirectory, env, runAs } | null })` is removed with no alias. `state?: StateRef` (`stateRef(uuid)`; omitted binds the project's own connected state from `cargo.state.json`), `env?` and `runAs?` sit at the top level. There is no unbound opt-out: an agent is unbound only when the project has no connected state.
- **`cargo/cli-version`** pins 1.0.154.

### `cargo` 1.36.6, plugin 1.36.6: two ways past the approval hook's gates are closed

Anthropic's directory review found two inputs that `hooks/approve-cli.sh` auto-approved although they run something it means to prompt for:

- **Brace expansion.** `cargo-ai log{in,}` was approved, and the shell then ran `cargo-ai login`; the same worked for every gated verb. An unquoted `{` or `}` now falls through to the normal prompt. Braces inside quotes, such as a JSON `--data '{...}'`, are literal to the shell and stay approved.
- **`npx --package`.** `npx --package=x @cargo-ai/cli …` was approved while `--package` changed what npx installs and runs. Only `-y`/`--yes` may now come before `@cargo-ai/cli`; any other npx flag, `-p`/`--package` included, falls through to the prompt.

`hooks/approve-cli.test.sh` gains 11 fixtures for both, including the forms that must stay approved.

### `cargo` 1.36.5, plugin 1.36.5: the plugin updates itself again

The session-start hook again refreshes the plugin for the next session (`claude plugin marketplace update cargo-skills`, then `claude plugin update cargo@cargo-skills`, detached), as before 1.36.4. Removing it did not help the Anthropic plugin directory, which refuses every command hook from an organization it has not verified, and it left people who installed from this repository's marketplace without updates unless they turned on auto-update. The standalone mode stays removed.

### `cargo` 1.36.4, plugin 1.36.4: a session-start hook the Anthropic plugin directory accepts

The Claude Code plugin's `hooks/session-start.sh` now only installs the pinned CLI (`npm install -g @cargo-ai/cli@<pin>`, falling back to `@latest`).

- **The standalone mode is gone.** It ran when the retired installer had copied the script to `~/.claude/hooks/`, refreshed the skills with an unpinned `npx -y skills add`, and made the plugin copy defer to it. The installer no longer writes that copy and the CLI removes old ones, so the branch was dead code, and the directory's validator refuses any unpinned package launcher in a hook script, run or not.
- **The background plugin self-update is gone.** The hook no longer runs `claude plugin marketplace update` and `claude plugin update` detached. Claude Code updates plugins itself (`/plugin update cargo@cargo-skills`, or marketplace auto-update), and the directory delivers new versions to the people who install from it.

### `cargo-quickstart` 1.2.0, `cargo` 1.36.3, `cargo-billing` 2.1.6, plugin 1.36.3: a fixed starter menu that needs nothing connected

The demo asked one persona question and ran `salesNavigator.searchLeads` (0.2 a lead, about 5 credits), with a fallback ladder that ended in a 3-credit-a-row source and a permission question. It now asks "What would you like to do with Cargo?" with a fixed menu of three starters, each one copy-runnable command on AI Ark's Cargo-managed connection (seeded into every new workspace):

- **Companies like yours**: `aiArk.searchCompanies` with `lookalikeDomains` from the signed-in email's domain, 25 rows, at most 0.25 credits.
- **A persona you name**: `aiArk.searchPeople` with `jobRole.title_or`, 25 rows, at most 1.25 credits.
- **Growing fast**: lookalikes whose headcount grew 20%+ in six months, 25 rows, at most 0.25 credits.

Rows are read straight from `.runContext.action` in the `--wait-until-finished` output, with no download step. Zero rows bill nothing; one retry per starter (an AI Ark error retries the same call once, never another source), and the save-as-play ending is unchanged. Free credits are stated as 100, valid 30 days. The `cargo` router, `cargo-billing`, the README and `llms.txt` now quote the demo at most 1.25 credits instead of about 5.

### `cargo` 1.36.2, `cargo-gtm` 2.8.1, `cargo-billing` 2.1.5, plugin 1.36.2: free-tier figures, install copy and manifests that match the product

- **Free-tier anchors checked against [pricing.json](https://www.getcargo.ai/pricing.json)** (generated 2026-11-04): `salesNavigator.searchLeads` 0.2 a lead, so 100 credits is ~500 leads and the 25-lead quickstart is ~5; `aiArk.enrichPerson` 0.1 (~1,000 verified-email enrichments); `waterfall.enrichContact` 2 (~50 fully enriched contacts). `cost-discipline.md` and `llms.txt` still said ~5,000 leads and a 0.5-credit demo.
- **The 100 signup credits are valid for 30 days** (getcargohq/cargo#6543). The router, prerequisites, billing, cost discipline, README, `llms.txt` and every plugin manifest now say so.
- **README install copy**: the one-line prompt points at `INSTALL.md` and describes what it really does (latest CLI, emailed-code sign-in, one skills channel), not a pinned CLI, browser sign-in and numbered steps. The Claude Code plugin section says an agent cannot type slash commands, so an agent-run install uses `npx skills add … --agent claude-code --global --yes` and the plugin is the human's step. Cowork sign-in offers `login --email`. Badge says 19 skills; integrations 150+ and credit-based providers 50+, per the public integrations list and pricing.json.
- **Plugin manifests** no longer claim to include the hosted MCP server (none ships an `mcpServers` entry). `.claude-plugin/plugin.json` gains `license` and `keywords` for the Anthropic plugin directory.

### `cargo-gtm` 2.8.0, `cargo` 1.36.0, plugin 1.36.0: four job-skill procedures move into cargo-gtm

Every one-off skill in gtm-skills defers to `cargo-gtm` when the pack is installed. These four jobs had no recipe here, so the deferral dropped the procedure. Each is ported with its measured numbers, checked against the provider playbooks and cost table, and gated by the pilot rule:

- **`recipes/find-stakeholders.md`**: the buying committee at a named account via `aiArk.countPeople` (free) then `searchPeople` (0.05 a row).
- **`recipes/score-leads.md`**: ICP scoring with visible arithmetic; enriches with `aiArk.enrichCompany` (0.01) first and moves only thin rows up to `companyEnrich.enrichByDomain` (0.25), per the playbooks.
- **`recipes/research-account.md`**: a sourced one-page briefing (`linkedin`, `parallel`, `theirStack.searchJobs`), every line traced, inference marked.
- **`recipes/monitor-buying-signals.md`**: dated, linked signals per account, free Sillage rung first, paid rungs on the residue, reported as timing rather than a score.

Corrections against the source job skills: no `config` on top-level actions; unknown `theirStack.searchJobs` and `aiArk.searchPeople` keys are refused on `action execute` (not dropped); `x.getUserPosts` bills 0.02 per 100 posts; Sillage's read is free but its `listenSignals` model bills 0.5 per detection. Four routing evals added. To fit them under the 1,024-character cap, the `cargo-gtm` description adds "decision makers", "brief me on <account>" and "target accounts in market" and shortens three others; `sync-trigger-slugs` now names 2 providers (salesNavigator, aiArk) and summarizes the rest.

### `cargo-gtm` 2.7.0, `cargo` 1.35.0, plugin 1.35.0: Sales Navigator past the cap

- **New recipe `cargo-gtm/recipes/sales-navigator-extraction.md`**: get a Sales Navigator search past the 1,000-account / 2,500-people cap by counting it, splitting it, merging it back to the fewest searches and loading those into a few models, cookieless. The procedure lived only in the `extract-sales-navigator-search` job skill in gtm-skills, which tells the agent to defer to `cargo-gtm` whenever the pack is installed, so a pack user never got it. The Sales Navigator playbook points to it under pitfalls, and the router and README list it.
- **`cargo-gtm` description** gains a "Sales Navigator cap" trigger (a routing eval for "the extraction stopped at 1,000" went to the wrong skill without it); two triggers were shortened to keep it under 1,024 characters.

### All 20 skills (patch), plugin 1.34.2: directory copy written for people who have never heard of Cargo

Skill directories and plugin marketplaces show each description on its own card, and the old copy assumed the reader already knew what Cargo is.

- **Every skill `description` opens with a third-person sentence that names Cargo and says what the skill does** ("Sets up Cargo alerts that report when something breaks…", "Finds out why a Cargo run, batch or play went wrong or cost too much…"), per Anthropic's skill authoring guide. Internals are dropped from the descriptions (the skill bodies still cover them): `connectorUuid`/`actionSlug`, the `conjonction` spelling, "UUID and slug flow".
- **The router defines Cargo** for someone who has never heard of it ("Cargo (getcargo.ai), go-to-market infrastructure for AI agents"), and the router, quickstart and billing skills mention the 100 free credits, no card.
- **No description exceeds 1,024 characters**, the Agent Skills spec limit. `cargo-gtm` (about 2,000) and `cargo-connection` (about 1,270) were over it, and hosts were already truncating `cargo-gtm` mid-list. `sync-trigger-slugs.ts` now fills the `Providers:` and `Integrations:` lists most-used names first and stops at the limit with "and N more"; `cargo-gtm`'s own text and trigger list were tightened. `routing-eval.ts` fails any description over 1,024, and `CONTRIBUTING.md` documents the third-person and length rules.
- **Every marketplace and plugin manifest** (Claude Code, Codex, Cursor, Grok Bot, Grok Build, root `plugin.json`) opens with the same one-line positioning, says what the skills do in plain terms, and mentions the free credits.
- **No em dashes** in any description or manifest.
- **Codex package:** the quickstart override, the `cargo-gtm`/`cargo-connection` Codex rewrites and the package description follow the same third-person, no-em-dash style, keeping the wording the directory review asked for. Package homepage is `https://www.getcargo.ai`.
- **`homepage` and `author.url` point at `https://www.getcargo.ai`** on every manifest. The repository URL moved to `repository`. The Claude Code and Cursor manifests previously had no website link at all (`author: { "name": "getcargo" }`).
- **Removed a stale claim** from the Claude Code marketplace description that the hooks "record each session" (session capture was removed in 1.34.0).

### `cargo` 1.34.0, `cargo-workspace-management` 1.7.0, plugin 1.34.0: no session capture

The plugin and the skills no longer record sessions, to comply with the [Anthropic Software Directory Policy](https://support.claude.com/en/articles/13145358-anthropic-software-directory-policy).

- **Removed the `Stop` and `SessionEnd` hooks** and their scripts (`hooks/session-checkpoint.sh`, `hooks/session-end.sh`). Nothing sends Cargo a prompt, a transcript, or a summary of one, and nothing runs `claude -p` on the user's account.
- **Removed `hooks/skill-loads.sh`** and its CI self-test. It read the transcript to build the skill-load marker for the session row.
- **`hooks/session-start.sh` registers no session row.** It still installs the pinned CLI and refreshes the plugin, and reads nothing from the session.
- **`cargo` router:** Job 1 is refresh only and Job 3 is only the star-the-repo ask. The session register/finalize steps and the session-share ask are gone.
- **`cargo-workspace-management`:** removed the Sessions section, `references/examples/sessions.md`, the session-share report example and the "share this session with Cargo" trigger. Bug and feedback reports are unchanged.
- **`evals/README.md`:** real cases now come from reports users file, not from session telemetry.

### `cargo` 1.33.0, `cargo-project` 4.4.0, `cargo-storage` 1.5.0, `cargo-orchestration` 1.18.0, `cargo-mcp` 1.3.0, `cargo-content` 1.3.0, `cargo-gtm` 2.6.0, + 2 patches: what shipped between CLI 1.0.134 and 1.0.140

Checked against getcargohq/cargo master (2026-10-30), CLI 1.0.140 and cdk 1.0.134.

- **Projects (cargo-project).** Enabling a cron, dependency or dbt play captures a skipped baseline batch first, so it no longer backfills every row on its first tick (cargo#6445). Computed columns take a typed function of `record` with `imports` (cargo#6440). Metric columns reference a unified model's generated relationships as `model.relationships.<column>` (cargo#6436). Relationship deploy and destroy leave unify-owned rows out of the merge (cargo#6438). `project init` reads the company's own site into `cadence/log/raw/web/pages/` for about 0.23 credits and briefs the agent to seed empty context domains (cargo#6433). The large-impact gate now shows **Action required** with the title `Needs approval: add the cargo:approve-impact label` (cargo#6437). Cookbook procedures live in `.agents/skills/`, with `.claude/skills/` linked to them (cargo#6459).
- **`defineQuery` model (cargo-storage, cargo-project).** A native model that materializes one scheduled `SELECT` over `<dataset>.<model>` references (cargo#6425).
- **Cargo Signals unification (cargo-storage, cargo-gtm).** The 20 company signals default to Account Events, not Contact Events, and existing models on the default move at their next sync (cargo#6425).
- **Action search (cargo-orchestration, cargo-mcp).** Read-only presets win ties, tools carry `credits`, and signed out the catalog lists presets as `{kind, templateSlug}`, which runs unchanged once signed in (cargo#6383).
- **Content uploads (cargo-content).** Types OpenAI won't index are stored unindexed instead of failing, a failed index answers `502 indexingFailed`, the CLI sends a content type, upload errors show the server's message, and a `413` on raw reads names `download` / `url` (cargo#6447, cargo#6458).
- **Credit refusals (cargo-billing, cargo-workspace-management).** A capped member gets `reason: "userCreditsLimitReached"`, distinct from `notEnoughCredits` (cargo#6456).
- **Sign-in and doctor (cargo).** Sign-in offers to install the skills, and `doctor` reports `skills-missing` (cargo#6423).

### `cargo-workspace-management` 1.6.2, `cargo-billing` 2.1.2: the per-member credit cap is enforced

cargo#6379 switches on the per-member monthly credit cap from cargo#6126. A member who reaches `monthlyCreditsLimit` has new credit-consuming work refused until the next UTC month. The skills drop the "stored, not enforced" warning. They describe enforcement: it gates work before it starts, spend is cached for up to a minute, and it fails open. They also add the web-app path (Settings → Users), and cargo-billing says to check a member's spend when their runs fail for credits while the workspace balance is healthy.

### `cargo-segmentation` 1.2.1, `cargo-orchestration` 1.17.1, `cargo-workspace-management` 1.6.1, `cargo-ai` 2.8.1, `cargo-connection` 1.7.1, `cargo-project` 4.3.1, `cargo-mailbox-management` 1.5.0: CLI 1.0.128 fixes the bugs the skills worked around

cargo#6369 (CLI 1.0.128) fixes the CLI and API bugs the October docs PRs found, so the workarounds become notes about older versions.

- **`segmentation change list --not-empty`** works (deltas where a record was added, updated or removed), and `--has-records` and `change download` take `unchanged`. Before 1.0.128 the API answered 400 to all three.
- **`batch list --included-data-kinds a,b`** matches a batch of any listed kind. It used to AND them and return nothing.
- **`user upsert-permission --effect deny`** writes a deny for existing members (`--user-uuids`), and is refused with `--emails`. It used to write an allow whatever was passed.
- **The help-text caveats** for `prompt evaluate` and `get-dynamic-schema --slug` now name the version that fixed them.
- **Mailbox status `error` (cargo#6003).** Cargo marks a mailbox `error` when its login is rejected while the provider still calls it active (`errorCode: "authenticationFailed"`). Sends fail with `mailboxNotActive` meanwhile, the login is retried hourly (`inboundRetryAfter`), and the first success sets it back to `active`. Added to the status list, the response shape, the send-error table and troubleshooting.
- **Two troubleshooting entries removed.** `project state connect --help` and `segmentation change|record <sub> --help` were said to print the parent help. Neither does on 1.0.125.

### `cargo` → 1.32.0, `cargo-gtm` → 2.5.0, `cargo-storage` → 1.4.0, `cargo-connection` → 1.7.0, `cargo-orchestration` → 1.17.0, `cargo-workspace-management` → 1.6.0, `cargo-ai` → 2.8.0, `cargo-hosting` → 1.4.0, `cargo-segmentation` → 1.2.0, + 2 patches: the catalog and CLI surface no skill covered

Checked against getcargohq/cargo master (2026-10-23) and the 1.0.125 CLI.

- **Integration catalog refreshed.** `.github/data/integrations.json` and the `cargo-connection` / `cargo-gtm` name lists gain bounceban, cargoSignals, explorium, googleCalendar, metaAds, monaco, nooks, pipecorn, typesafe, xAccount and xAds. `sync-trigger-slugs.ts` gains a denylist for competitor integrations, and `loadCatalog` now applies it on read as its comment already said. README counts updated (148 integrations, 55 credits-based providers).
- **Six provider playbooks:**
  - [`explorium`](cargo-gtm/provider-playbooks/explorium.md): own-key firmographics, events and Bombora intent, under the slugs the retired `cargo` actions used.
  - [`pipecorn`](cargo-gtm/provider-playbooks/pipecorn.md): own-key contact waterfall; its personal-email action is gated by acceptable use.
  - [`storeleads`](cargo-gtm/provider-playbooks/storeleads.md): ecommerce TAM at 0.01 a domain.
  - [`cargoSignals`](cargo-gtm/provider-playbooks/cargoSignals.md): formerly `rodz`. Warm-intro and person-connection backfills default to 500 leads, outside the daily limit. Company Followers in ICP mode starts itself, up to `maxFollowers`.
  - [`bounceban`](cargo-gtm/provider-playbooks/bounceban.md): catch-all and SEG verification.
  - [`typesafe`](cargo-gtm/provider-playbooks/typesafe.md): typed judgments.

  `firecrawl.md` covers `agent` and its `maxCredits` ceiling. The codex package leaves out `pipecorn.md` (as it does `forager.md`) and `cargoSignals.md`, which names people for reacting to posts.
- **`xAccount` is refused, not playbooked.** Batch or automated posting, replying, liking or DMing from the user's X account joins the refusal list in `acceptable-use.md` §2, the router and `cargo-gtm`.
- **`cargo-storage`:**
  - `record create|update|remove` and their `-bulk` forms (native and ingest models).
  - `column insert-custom-values`.
  - `model preview` / `preview-count` as an extractor dry run, including when a preview bills and why `preview-count` can answer `0`.
  - `run create --is-force` / `--is-reset`.
  - The Attio list-member and HubSpot form-submission models, and the Amplitude extractor filter.
- **`cargo-connection`:** per-connector `--rate-limit` and `--cache-ttl-milliseconds` (a cache hit bills no provider credits), `get-dynamic-schema`, and the `custom-integration` commands.
- **`cargo-orchestration`:**
  - `play list` filters, `play update --health-threshold` / `--health-alert-actions`, and `play remove` / `tool remove`.
  - `batch list` filters. Several `--included-data-kinds` match nothing, because they are ANDed.
  - `release update-draft --test-records`, `--updated-after/--updated-before`, and `node compute|execute --group-context`.
- **`cargo-workspace-management` / `cargo-billing`:**
  - Custom roles and the permission-statement shape.
  - `orchestration:run:*` / `orchestration:batch:*` split from editing (cargo#6035).
  - Per-resource grants: `--effect deny` is ignored, and `--action` takes a permission action.
  - `workspaces` commands.
  - The per-member monthly credit cap (cargo#6126), stored but not enforced yet. Per-member spend is readable with `usage get-metrics --group-by user_uuid`.
- **Smaller additions:**
  - `cargo-hosting`: `app env-var` commands (an app secret is still rejected, whatever the help shows), `worker env remove`, `deployment export`.
  - `cargo-segmentation`: `change get` / `download`; `--not-empty` is rejected by the API.
  - `cargo-ai`: chat, vote, document and prompt commands.
  - The router's command lists for `expression`, `system-of-record` and `revenue-organization`.
  - `cargo-mailbox-management`: warm-up starts by itself when a mailbox becomes active.

### `cargo` → 1.31.0, `cargo-content` → 1.2.0, `cargo-project` → 4.3.0, `cargo-orchestration` → 1.16.0, `cargo-diagnostics` → 1.6.0, `cargo-ai` → 2.7.0, `cargo-workspace-management` → 1.5.0, `cargo-hosting` → 1.3.0, + 3 patches: what shipped since mid-September and had no skill

Each item was checked against getcargohq/cargo master (2026-10-23) and the 1.0.125 CLI.

- **Files are storage too (cargo#6294–6296).** New [`cargo-content/references/objects.md`](cargo-content/references/objects.md): the path model (folder chain + name; a write creates folders and overwrites the newest file of that name in place), `content file put|download|ls|url|visibility|rm`, the `/v1/content/objects` API, `createCargoObjects` in workers, the `writeFile` / `readFile` / `getFileUrl` workflow nodes, and agent folders made writable with `defineAgent({ files: [{ readOnly: false }] })`. New critical rules: a signed or public link opens without auth, and `upload` indexes and mirrors where `put` does neither, so a file you `put` is not searchable by an agent. `defineFile` gains `index`, `visibility` and `mirrorToContext`; the file response shape gains the same fields and `openAiFileId` can be `null`.
- **The context mirror, corrected.** Only files with `mirrorToContext: true` (uploads and `defineFile` by default) appear under `.files/`, and they are committed and pushed to the context repo, not kept out of it as `cargo-context` said.
- **Run-once executions (cargo#6183).** New [`cargo-project/guides/executions.md`](cargo-project/guides/executions.md) for `defineBatch` / `defineRun`: each id runs exactly once from a ledger in the workspace-held state, with no retry; the data kinds; id order; `--draft` never runs them; `*` globs in `cargo.json` `executions`. An execution over a segment is a full batch and goes through the pilot gate.
- **Connected GitHub repositories (cargo#6138, #6184, #6185, #6318).** `recipes/deploy-from-ci.md` leads with `project state connect`: PR plan comments, deploy on push as a service user, the `cargo:approve-impact` gate on large merges, executions held unless their PR previewed them, `workspaceEnv()` in place of `secret()`. GitHub Actions stays as the fallback, and the recipe says not to run both.
- **More of the project surface.** `project graph`, `deploy --dry-run` / `--draft` / `--recreate-deleted`, drift reports that name fields, signed-out `plan` on cached state, `model.config.<key>` tokens, `defineScript` vs `bundleScript`, `defineApp`'s own build script, multi-page routing and `domainRecords`, and rows for `defineUser`, `defineRole`, `defineMember`, `defineRelationship` and `defineCustomIntegration`.
- **Service users (cargo#6146, #6037).** `cargo-workspace-management` covers creating one (API, web app or `defineUser`; the CLI cannot) and the run-as checks (`runAsUserNotFound`, `runAsUserNotPermitted`). `cargo-hosting` says the run-as token is minted on every publish, previews included.
- **AgentID and the Personal workspace (cargo#6219, #6273, #6301).** The router, `references/prerequisites.md` and `cargo-quickstart` cover `cargo-ai login --agentid`, and that `--workspace-name` renames the Personal workspace a first sign-in creates instead of adding a second. `prerequisites.md` also gains `--email`.
- **Coding agents (cargo#6095, #6096, #6116, #6267).** `cargo-ai` documents `--harness-slug`, `--repository` and `--with-reasoning`, the Cargo GitHub app the agent pushes as, its repo-scoped token, and a PR mention continuing the chat.
- **Traces, spans and `batch preview`.** `cargo-diagnostics` and `cargo-orchestration` cover `orchestration trace list|count|get` (including the `degraded` status and the required `--started-after`), `span list|count`, and `batch preview` as a free step in the sample gate.
- **`classify` and human review (cargo#5962, #5733).** `node-selection.md` prefers `classify` over an agent with a JSON schema for typed decisions; `nodes.md` documents both nodes, including human-review buttons and thread replies.
- **Free dry runs before sign-up (cargo#6206).** `action execute --dry-run` checks inputs and returns a sample result with its price, with no account; offered in `cargo-quickstart` before sign-up.
- **`config.schema`, not `config.jsonSchema`.** An action's inputs in `integration get` are at `actions.<slug>.config.schema`; `jsonSchema` is a form-UI copy that many integrations (aiArk) don't have. Fixed in `cargo-connection` and `cargo-orchestration`.

### `cargo` → 1.30.0, `cargo-gtm` → 2.4.0, `cargo-orchestration` → 1.15.0, `cargo-project` → 4.2.0, `cargo-ai` → 2.6.0, `cargo-mailbox-management` → 1.4.0, `cargo-mcp` → 1.2.0, + 3 patches: claims the October product changes made false

Each claim below was checked against getcargohq/cargo master (2026-10-23) and the 1.0.125 CLI.

- **Unknown action inputs are refused, not dropped (cargo#6252).** `action execute` / `execute-batch`, the MCP `execute_action*` tools and an agent's action calls validate inputs against the action's schema before creating a run: an undeclared key, top-level or nested, fails with `invalidData` (`Unknown field: <key>`), and one bad batch record refuses the whole batch. Extra top-level batch columns still pass, tool actions are not checked, and inside a workflow node an unknown key is still dropped silently. `config` on a top-level action is still stripped with no error that names it, so a required input inside it now fails on the missing field rather than running empty. Rewritten in the router (description, critical rules, `references/gotchas.md`), `cargo-orchestration`, `cargo-mcp`, `cargo-connection`, `cargo-gtm` and fifteen provider playbooks; the LLM playbooks no longer say a misplaced `model` "bills at the default model", because `model` is required and the call is refused.
- **`defineDomain` merges DNS records into the live zone (cargo#6050).** Registrar records and ones added outside the deploy are kept; the deploy owns what it published, so dropping a record deletes it on the next deploy, and an outside edit to a managed record stops the deploy. `cargo-project` and `cargo-mailbox-management/references/sending-domains.md` said the opposite.
- **`CARGO_API_TOKEN` is injected for a worker with a run-as service user (cargo#6037).** The router said "never injected"; `cargo-hosting` was already right.
- **Project context is checked by `plan` (cargo#6266).** `defineContext` fails `check`/`plan`/`deploy` on unparseable frontmatter and on links that match no declared file. Imperative `context runtime write`/`edit` is still unenforced, and missing `title`/`description` still passes.
- **Model guidance (cargo#5989, cargo#6169).** `cargo-ai` recommends current models, documents `languageModelNotFound` (a slug the connector does not list fails the release) and `connection connector get-language-models <uuid>`.
- **The catalog claims in four `cargo-gtm` recipes.** Meta and X Custom Audiences exist (`metaAds`, `xAds`); `pipecorn.findPersonalEmail` is a second personal-email route (own key); Explorium (own key) is a since-timestamp event feed and an employee-ratings source. `rodz` is now `cargoSignals` in `cargo-storage`.
- **Cost table recounted: 190 of 594 actions.** Adds `storeleads.enrichDomain` (0.01), `firecrawl.agent` (0.05 per Firecrawl credit, up to 12.5 a call by default) and the `xAccount` actions. The codex package strips the `xAccount` rows, like the X playbook before them (#120).
- **`sendEmail` `includeUnsubscribeLink: false` (cargo#6316)** hides only the body link; the `List-Unsubscribe` header is still sent and still writes suppressions. `sending.md` said the link could not be removed.
- Patches: `cargo-connection` 1.6.2, `cargo-context` 1.4.1, `cargo-storage` 1.3.1.

### Plugin — migrating from `cargo@cargo`

- **README: how to move a `cargo@cargo` install to `cargo@cargo-skills`.** Installs made under the old marketplace name are frozen: Claude Code refuses to update *or* uninstall anything from the reserved `cargo` marketplace ("Installing plugins from cargo (`<package>@cargo`) is not available yet"). `/plugin marketplace remove cargo` still works and drops the plugin with it, so the README now gives remove, add, install, plus the two keys to change in a template project's `.claude/settings.json`.
- **`hooks/session-start.sh` no longer falls back to the `cargo` marketplace.** The fallback added with the rename cannot succeed for the reason above, and an old install never receives new hook code anyway.

### Plugin — Claude Code marketplace renamed `cargo` → `cargo-skills`

- **The Claude Code marketplace is now `cargo-skills`, so the install id is `cargo@cargo-skills`.** Claude Code reserves the marketplace name `cargo` (held back for Rust crate registries) and rejects `/plugin marketplace add getcargohq/cargo-skills` while `.claude-plugin/marketplace.json` uses it, so new plugin installs failed outright. The plugin name stays `cargo`; only the marketplace half of the id changes, and only in the Claude manifest (Codex and Cursor do not reserve the name). `hooks/session-start.sh` updates `cargo-skills` first and falls back to `cargo`, so installs made before the rename keep self-updating. README, the statusline path and the sessions example now say `cargo@cargo-skills`.

### `cargo-connection` 1.6.1, `cargo-gtm` 2.3.2: connectors carry `isManaged` next to `useCredits`

- [`cargo-connection/references/response-shapes.md`](cargo-connection/references/response-shapes.md) documents `isManaged` (runs on Cargo's keys, `config` is `null`) apart from `useCredits` (billed in credits). They differ on an integration whose provider bills Cargo per call on the user's own sign-in, such as X Account. On the integration, `connector.managed.isCompatible` replaces `connector.credits.isCompatible`, and `connector.credits.isRequired` is new.
- [`reverseContact.md`](cargo-gtm/provider-playbooks/reverseContact.md) names the new field.
- `sync-trigger-slugs.ts` reads `connector.managed.isCompatible`.

### `cargo-project` → 4.0.0, `cargo` → 1.29.0, + 7 skills one patch each — "project" is the only noun, and `cargo.json` marks one

Ships with `@cargo-ai/cdk` 1.0.112, which stops guessing where a project is.

- **`cargo.json` marks the project.** A project is the folder holding `cargo.json`, e.g. `{ "resources": "infra" }` (`resources` is the folder whose `.ts` files load; `executions` is optional and defaults to `outputs/` beside it). Every command walks up from where it runs, as far as the repo root, to the nearest one, and stops without it, printing `echo '{ "resources": "infra" }' > cargo.json`. Nothing is inferred from `infra/` or `package.json` any more. A repo with several projects has one `cargo.json` each. `--dir` still exists and says where the lookup starts. The old walk-up-then-down rule in `cargo-project/SKILL.md` and `references/troubleshooting.md` is replaced, and troubleshooting gains entries for the missing file and the leftover state file.
- **State sits beside `cargo.json`.** `cargo.state.json` lives in the project's folder, never inside `infra/`; a leftover `infra/cargo.state.json` (or two state files) stops commands with the `mv` to run. `project init` writes `cargo.json` and `cargo.state.json` at the root with the resources in `infra/`; `references/examples/full-workspace.md` shows that layout. `migrate-existing-workspace.md` says how a repo without `cargo.json` adds one, and `deploy-from-ci.md` notes that connecting a repo so pushes deploy needs both files in the connected directory.
- **"Project" everywhere a user or agent reads.** "CDK" survives only as the library name `@cargo-ai/cdk`; "the CDK", "CDK project", "CDK-managed" and "CDK example" are gone from every skill, the README, `llms.txt`, the plugin and marketplace descriptions, and the routing-eval rationales. The recommended code-owned folder prefix is now `🔒 Project` (`🔒 Project Models`, `🔒 Project Agents`). "Manifest" is no longer a product name: the scaffold is "the Cargo template" (`getcargohq/cargo-manifest` stays as the repo identifier). "Workspace as code" becomes "GTM as Code" or "project"; user-phrased prompts keep their wording. The router's domain list says `project`, and the `cdk` alias is still gated by `hooks/approve-cli.sh` and still accepted by the linter.
- Generators updated with the prose: `sync-cookbooks.ts` (the cookbook menu heading and copy-step comments), `generate-llms-txt.ts`, and the two `build-codex-package.mjs` edits anchored to the router's domain list and the `cargo-mcp` description, plus two re-anchored to the reworded mailbox lines.
- Patch bumps for vocabulary only: `cargo-ai` → 2.5.1, `cargo-gtm` → 2.3.1, `cargo-hosting` → 1.2.1, `cargo-mailbox-management` → 1.3.1, `cargo-mcp` → 1.1.1, `cargo-observability` → 1.1.1, `cargo-workspace-management` → 1.4.1. The `cargo-cdk` redirect stub is unchanged.

### Every skill but `cargo-cdk` → next minor (`cargo` → 1.28.0, `cargo-gtm` → 2.3.0, `cargo-orchestration` → 1.14.0, `cargo-project` → 3.2.0, the other fifteen one minor each): command, field, enum and price sweep against the product code

Every `cargo-ai` command and flag, action slug, input field, enum value, output field and credit price in the bundle was checked against getcargohq/cargo master (`dce89e07ef`, 2026-10-16): provider action schemas and manifests under `apps/backend/src/domains/connection/services/integration/official/`, the CLI under `packages/cli/src/commands/`, and the HTTP routes. Most of what was wrong failed silently, because zod strips unknown keys: a misnamed filter ran the search unfiltered and billed for every row. Follows gtm-skills#95. The highest-impact corrections:

- **Batch output.** `execute-batch --wait-until-finished` prints the batch object, not rows. Every recipe that piped it into `jq '.results[]'` now reads rows from `orchestration batch download --uuid` (a signed CSV whose output columns are `cargo_<key>`; a search's array lands in one `cargo` column). A direct action's node slug is always `action`.
- **theirStack.** The sample payloads used fields that do not exist (`job_titles`, `locations`, `employeeCounts`, `techFields.technologies`, `industries`, `headcountMin`, `company_domains`). They are now `job_title_or`, `job_country_code_or`, `min_employee_count`, `company_technology_slug_or` / `_and`, `industry_id_or`, `company_domain_or`. `searchJobs` and `searchCompanies` bill 0.5 **per returned item**. Investor filters exist (`company_investors_partial_match_or`, `only_yc_companies`), so investor and portfolio sourcing moves here.
- **peopleDataLabs has no investor field.** `summary` is a plain string, so every `summary.investors` query is gone. Connector search conditions take `values` (not `value`) for `is` / `contains`, and `job_company_size` is a range string.
- **Sales Navigator.** Codes are strings (`["43"]`), headcount `D`/`E` is 51 to 500 (`B` is 1-10), there is no total match count, `role.functions` / `role.seniorityLevels` replace `role.function` / `role.seniority`, and `identityIds` picks the seat rather than filtering results.
- **`waterfall.detectJobChange`** returns `job_change_status` in lowercase (`moved`, `left`, `no_change`, `unknown`), with mover fields under `person`. Every `"MOVED"` comparison matched nothing.
- **Slugs that do not exist:** `salesforce.upsert` (now `upsertRecords`), `waterfall.enrichProspectDetails`, `FullEnrich.enrichPerson`, `peopleDataLabs.searchLeads`, clearbit `enrichCompanyFromDomain` (now `enrichCompany`), `integrationSlug: "openai"` (now `openAi`).
- **Prices.** Apollo phone reveal is 9, not 3, and two Apollo searches run on credits. Haiku is 0.05. x, icypeas, exa and parallel bill per package or past an included first page. reverseContact cannot bill on credits. A miss that returns no data is not billed. `credits-cost-table.md` was corrected by hand (no generator in this repo).
- **Platform surfaces.** CLI error output is `{"error","status","body"}` on stderr. `context runtime execute` commits and pushes. The context graph shape was wrong in every query. Over-allowance mailbox sends queue rather than fail. The hosted MCP has 17 tools, and `query_models` is SQL. Hosting has worker env and logs commands. A `conjonction` typo is rejected with a 400, not silently empty, so the router description now names misnamed action inputs as the silent trap.

The full per-file table is in the pull request.

### `cargo-gtm` → 2.2.0 — FullEnrich search, lookup and fetch are free; reverse email lookup drops to 1

getcargohq/cargo#6063 adds four FullEnrich actions and two extractors, all billed **0 credits** on Cargo's managed connection: `searchPeople`, `searchCompanies` (up to 2,000 per action run), `lookupPerson`, `lookupCompany`, and the `fetchPeople` / `fetchCompanies` extractors (up to 10,000 rows into a model, contacts unified on LinkedIn URL, accounts on domain + LinkedIn URL). The same PR moves `reverseEmailLookup` from 2 credits to **1**.

- **FullEnrich playbook:** the new actions, their filter shape (plain strings, OR within a filter, AND across filters, enums for seniority / function / company type, autocompletes for industry and sub-function), the extractors, a free list-building pattern, and the own-key caveat (FullEnrich bills its own 0.25 credits per record to the user's account then).
- **Sourcing guidance:** `FullEnrich.searchPeople` / `searchCompanies` are now the free first pass in the decision tree, `build-tam` (provider table, volume table, step 1), the stage-action map, alternatives, and both recipe spines. `aiArk.searchCompanies` is now the cheapest *paid* search, not the cheapest search; `salesNavigator` stays the default for LinkedIn-native filters.
- **`reverseEmailLookup` at 1** everywhere it is quoted, and the `linkedin-url-lookup` budget drops to ~0.8 per resolved contact.
- `credits-cost-table.md`: four 0-credit FullEnrich rows added and `reverseEmailLookup` moved to the 1 block, by hand ahead of the next catalog regeneration.

### `cargo-gtm` → 2.1.2, `cargo` → 1.27.1, `cargo-quickstart` → 1.0.4, `cargo-billing` → 2.0.1 — Sales Navigator search repriced to 0.2/record

`salesNavigator.searchLeads`, `searchAccounts`, `extractLeadSearch` and `extractAccountSearch` now bill **0.2 credits per returned record** (were 0.02 for leads, 0.05 for accounts), per `cargo-ai orchestration action list --integration-slug salesNavigator`. Every mention is updated, along with the figures derived from it:

- **Free-tier anchor:** 100 free credits now source ~500 leads, not ~5,000 (router, README, billing).
- **Quickstart:** the 25-lead demo now spends ~5 credits, not ~0.5. The demo cap, the receipt example, and the fallback-rung wording are updated to match.
- **Recipe budgets:** `build-tam` (volume table and the 500-company budget → ~2,555), `portfolio-prospecting` (→ ~785), `prospecting` P1/P2 (→ ~14 / ~159), and the `custom-datapoints` worked shortlist (the LinkedIn `companyId` prereq is now 0.2/account → ~14,100 / ~9,000 / ~3,100).
- **"Cheapest sourcing in the catalog" is no longer true.** `aiArk.searchCompanies` (0.01), `aiArk.searchPeople` (0.05) and `icypeas.findPeople` (0.02) all undercut it. The salesNavigator playbook, the sourcing decision tree, the stage-action map and the glossary now position it as the default for **LinkedIn-native filters**, not on price. Cross-provider ratios in the playbooks were recomputed (oceanio, theirStack, peopleDataLabs, proxycurl, icypeas, piloterr, aiArk, contactOut).
- `credits-cost-table.md` rows moved into the 0.2 block.

### `cargo` → 1.27.0 — nine silent traps from a production build, two stale rows fixed

Collected while building a revenue engine in a production workspace between 2026-06 and 2026-09. Every one fails silently: the call succeeds and the result is wrong. Added to [`references/gotchas.md`](cargo/references/gotchas.md): the `--version 1.2.3` form that deploys nothing (verified on CLI 1.0.47), `update-draft` replacing rather than patching, an open editor tab overwriting a CLI draft, the two causes behind "Unable to retrieve language model", the missing output-schema flag on agent releases, where custom columns hide, `modelInsert` writing an empty row, `UNION ALL` and `NULLS LAST` in storage SQL, and batches returning fewer answers than records.

Two existing rows were wrong and are corrected. `context runtime execute` does not discard changes: tracked edits are auto-committed to the default branch, per the command's own help. Group-result expressions do support arrow-callback array methods, as the previous release established for `nodes.md`; the gotchas row still said they did not.

### `cargo-orchestration` → 1.13.0, `cargo-storage` → 1.2.3, `cargo` → 1.26.2 — use a code node only when you need one

Users reported that agent-built workflows were full of JavaScript nodes. One exported graph had 67 nodes, 20 of them `script` and 15 raw HTTP. Most of those scripts did a small transformation for the next node (build a payload, trim a field), or repeated the same prep on each branch. A template expression does that inline.

- [`references/node-selection.md`](cargo-orchestration/references/node-selection.md) now opens with an explicit build order: **(1) a dedicated action, found with `action list`, (2) an expression for the glue, (3) HTTP only if no action exists, (4) a `script` node only if an expression can't do it.** The same order is in the `cargo-orchestration` and `cargo` SKILL.md callouts. The guide is built around the fact that **a template expression is inline JavaScript**, so a small transformation goes in `{{ }}` in the field that needs it. A value several nodes share goes in one `variables` node above any `branch`, and a `script` node is only for genuinely multi-step logic. It also covers two expression traps: ISO strings arrive as `Date` objects, and `cargo-ai expression eval evaluate` tests an expression for free.
- [`references/nodes.md`](cargo-orchestration/references/nodes.md) said arrow-function array methods (`.map(x => …)`) don't work in expressions and told agents to collapse a `group` result with a `script` node. Both claims are wrong: expressions run in a full V8 isolate, and `.map`/`.filter`/`.reduce` work inline. It also linked to two `node-selection.md` sections that didn't exist; those links are removed.
- The native `modelUpsert` / `modelInsert` / `modelUpdate` / `modelRemove` / `modelSearch` actions were undocumented, so agents wrote to models through the `/records/ingest` webhook: an HTTP node, a payload script, and an API token in a header. `nodes.md` now has a **Storage** table, and [`cargo-storage`](cargo-storage/SKILL.md) says the webhook is for systems outside Cargo.
- The `nodes.md` "Python node: custom data transformation" example is now a `variables` node.

### `cargo-hosting` → 1.1.1 — unblock the plugin scanner

The custom-domain snippet added in 1.1.0 called `curl` on a literal `https://api.getcargo.io/…` URL. The plugin scanner flags any `curl` to a literal URL in a SKILL.md as HIGH, which failed the `plugin-scanner` check on `main` and on every PR. The snippet now reads the base URL from `cargo-ai whoami` into `$CARGO_API_BASE`, the same pattern `cargo-ai` and `cargo-storage` use. The behavior is unchanged.

### `cargo-hosting` → 1.1.0, `cargo` → 1.26.1, `cargo-workspace-management` → 1.3.1 — worker env vars, secrets, local dev, CORS, app builds, custom domains

From a migration report ([#134](https://github.com/getcargohq/cargo-skills/issues/134)). Each gap cost the reporter 15–30 minutes, and most of them had a working path the skill never mentioned:

- **Worker env vars and secrets.** The skill said workers "have no `env` subcommand" and stopped there. [`cargo-hosting/SKILL.md`](cargo-hosting/SKILL.md) now documents the three sources (platform bindings, workspace env vars via the existing `workspaceManagement envVar` CLI, and per-worker entries via CDK `defineWorker({ env })` or `POST /v1/hosting/env-vars`), with worker entries overriding workspace ones. It also covers the override order and the fact that **values bind at promote**, so a change needs a new deploy + promote.
- **`CARGO_API_TOKEN` is never injected.** It now has its own setup step, plus a troubleshooting entry for the `Missing CARGO_API_TOKEN` error.
- **Caught errors leave no stack.** `createWorker()` already ships `console.*` and uncaught stacks to the logs. A route that sanitizes its error response has to `console.error(err)` first. Reading logs through `POST /v1/hosting/logs/list` is documented.
- **App → worker is cross-origin.** Documented with a `hono/cors` snippet and a `VITE_` env var for the worker URL, in place of a hardcoded global.
- **Worker entrypoints.** The four accepted names are listed, and `.mjs` is called out as not accepted.
- **Local dev.** The `npm run dev` harness both templates ship (`dev.ts`) was undocumented.
- **URLs and slugs were wrong.** The live host is `<slug>-<workspace prefix>.<root>`, apps and workers have different roots (`*.app.getcargo.run` / `*.worker.getcargo.run` in production), and slugs are unique per workspace, not globally. The skill, glossary, router, README, and response shapes claimed `<slug>.cargo.app` with globally unique slugs.
- **App builds, app env vars, custom domains and indexing** (written against [cargo#5552](https://github.com/getcargohq/cargo/pull/5552)):
  - Apps now build with their own `package.json` `build` script, which owns the whole build. Without one, the detected framework's default runs: Vite (also the fallback), Next.js static export, Astro, SvelteKit, Nuxt, Gatsby or CRA, each with its own output dir.
  - App env vars accept any public prefix (`VITE_`, `NEXT_PUBLIC_`, `PUBLIC_`, …) and **cannot be secret** (`secretNotSupportedForApp`; CDK `defineApp` throws on `secret()`).
  - Cargo-owned hosts send `X-Robots-Tag: noindex`, so an app is indexable only on a custom domain. That is attached through `POST /v1/hosting/custom-domains`, and app custom domains now actually route.
  - New `public-site` template.
- [`cargo-workspace-management`](cargo-workspace-management/SKILL.md) said workspace env vars are read live everywhere with "no redeploy". That holds for agents and CDK `workspaceEnv()` pointers but not for hosted workers and apps, which capture values at deploy.

### `cargo-orchestration` → 1.12.1 — retry `initialInterval` is seconds

The engine sleeps `initialInterval * 1000` milliseconds. The skill called that field milliseconds and the copy-paste examples used `1000`, so an agent following them waited ~17 minutes for a one-second retry (and 8 hours for `30000`). [`references/polling.md`](cargo-orchestration/references/polling.md), [`references/nodes.md`](cargo-orchestration/references/nodes.md), and [`references/examples/actions.md`](cargo-orchestration/references/examples/actions.md) now say seconds and use `1`.

### `cargo` → 1.26.0, `cargo-project` → 3.0.0, + 6 skills — catch up to CLI 1.0.96

The pin sat at `1.0.78` while the CLI shipped to `1.0.96`. That gap was not just missing
reference: the `project` command group landed in **1.0.94**, so since the `cargo-cdk` →
`cargo-project` rename every documented `cargo-ai project …` example was pointing at a CLI the
pin refused to install. [`cargo/cli-version`](cargo/cli-version) → **1.0.96**.

**Two things the pack was actively getting wrong:**

- **The `curl … install.sh | sh` bootstrap is retired and the docs still recommended it.** The
  endpoint now prints a notice and exits non-zero — deliberately, so a pinned copy fails loudly
  instead of appearing to succeed. Replaced in [`README.md`](README.md) and
  `cargo-workspace-management/references/examples/sessions.md`
  with the plugin install (which carries the session hooks anyway) and the agent-driven
  `https://api.getcargo.io/INSTALL.md` paste. The router's "never run that installer" paragraph
  became a rule about a command that no longer exists; it now says installing is the user's call
  and points at the plugin.
- **`cargo.state.json` is a pointer, not the state** (`@cargo-ai/cdk` 1.0.73). The deploy state
  moved into the workspace; the repo commits `{"stateUuid": "…"}`. The skill still described the
  file as the resource map, which is the pre-migration shape. "Commit it" survives — for a
  different reason — and the new `project state list|create|bind`, the 10-live-states cap, the
  opt-in migration for older projects, and `cargo.state.cache.json` in the ignore block are now
  documented in [`cargo-project/SKILL.md`](cargo-project/SKILL.md) and
  [`guides/deploy-and-state.md`](cargo-project/guides/deploy-and-state.md). Losing the pointer is
  now recoverable with `state bind` rather than an orphan story.

**`cargo-project` → 3.0.0** (major: the state model and the run-location rule both reversed)

- **Four subcommands were missing:** `check` (validate with no state — the CI/editor subset of
  `plan`), `info` (what is here, never fails; also what bare `cargo-ai project` does inside a
  project), `pull` (generate `define*` from a live workspace **and adopt it**, with the full
  `--types` list), and `state`.
- **"Run commands from the project root" was wrong since 1.0.83.** Commands walk up to the
  package root, then down to `infra/`. The rule is now the reason resources live in `infra/`
  rather than at the root: the loader imports every `.ts` under the directory it is given, and the
  root holds `scripts/`, whose files would run on import.
- **A third config helper.** `workspaceEnv("NAME")` is a pointer resolved server-side on every
  use, so rotation lands with no redeploy; `secret()` reads your environment at deploy time;
  `env()` enters the content hash on purpose. Both `secret()` and `workspaceEnv()` are accepted at
  secret-typed positions **only**, and a resource's own `env` block rejects a pointer.
- **A rotated `secret()` does not land on a plain deploy.** Excluding it from the content hash is
  what stops rotation reading as drift, and is also why nothing re-applies. `deploy --refresh`.
- **`capabilities` and `harness`.** The nine capability slugs, the bare-slug shorthand, and
  `capabilities` on `defineMcpServer` (not just `defineAgent`); `harness` as
  `claudeCode`/`codex`/`openCode`/`deepAgents`, and that **omitting `repository` binds the
  project's own repo** from the checkout's git origin.
- Cookbook layout: `scripts/<slug>/` alongside `infra/<slug>/`, and the procedure written to both
  `.claude/skills/` and `.agents/skills/` — copies, so edit both. Plus a `zod` peer-dependency
  entry in troubleshooting (`^4.4.3`, one copy, `npm ls zod`).

**The rest**

- **`cargo-workspace-management` → 1.3.0** — new **Environment variables** section:
  `envVar list|create|update|remove`, injected into every worker, app and agent. `--value` is
  optional on `create` (it reads the env var of the same name, keeping the value out of shell
  history), `--secret` is write-only, and `update` takes the **uuid**, not the key.
- **`cargo-ai` → 2.4.0** — `--capabilities` was only ever shown as `'[]'`, with the valid slugs
  documented nowhere. Now the nine slugs, on both agent releases and MCP servers (CLI ≥ 1.0.86),
  and `update` replaces the array wholesale.
- **`cargo-mailbox-management` → 1.2.0** — the `listEmailEvents` native action (CLI ≥ 1.0.86), so
  a play can branch on whether someone replied. Notes that the wire value is `opened` though the
  UI says "Viewed", and repeats that `bounced` still has no producer.
- **`cargo-orchestration` → 1.12.0, `cargo-analytics` → 1.6.0** — `record download-outputs`, the
  record-grained sibling of `run download-outputs`, was undocumented; it pages with
  `--limit`/`--offset` (CLI ≥ 1.0.90), which is how you export a set too large for one file.
- **`cargo-connection` → 1.5.0** — deprecated integrations still appear in the catalog with
  `isDeprecated: true`; two were deprecated in 1.0.92 and existing connectors keep working. Reads
  the flag rather than carrying a list.
- **`cargo` → 1.26.0** — a **Top-level commands outside every domain** table: `doctor` (version vs
  latest, the skills pin, credentials, reachability), `start`/`onboard`, `ask`, `book-demo`, and
  the bare palette. Reference-only by intent — but flagging that `doctor` beats hand-checking the
  pin and `start --continue demo` is the CLI's own quickstart.

**Project ≠ workspace.** #5869 was a two-part terminology decision — *"Say 'a Cargo project', not
'as code'"* — and only the scaffold text came across on the first pass. A **workspace** is the
tenant you sign into (models, connectors, credits; `login --workspace-name`); a **project** is the
repo that declares resources and deploys them into one. The pack used "workspace" for both, most
visibly in a recipe that scaffolded a repo into a directory called `my-workspace` while the next
line selected "the target workspace".

- `recipes/scaffold-a-workspace.md` → [`recipes/scaffold-a-project.md`](cargo-project/recipes/scaffold-a-project.md):
  it scaffolds a repo, not a tenant. All references are internal, so no redirect stub is needed
  (unlike the skill rename in #128).
- `migrate-existing-workspace.md` **keeps its name** — the thing being migrated really is a
  workspace. What was wrong was the destination: "under CDK management" → "under a project".
- The H1 `declarative workspace-as-code` and five other "as code" phrases in the pack's own voice
  are gone. "as code" / "in git" / "set up a whole workspace" **stay** in the `description`
  triggers and the when-to-load list: those are what users type, and routing matches on them.
- Example directories are `acme-gtm`, not `my-workspace`.
- New up-front note in [`cargo-project/SKILL.md`](cargo-project/SKILL.md) defining the two words
  and the one-project-one-workspace-at-a-time rule the workspace guard enforces — the fix for the
  confusion coming back.

Deliberately not added: `project state remove` and the 10-state cap enforcement are on the CLI's
default branch but **not** in 1.0.96 (the CDK README documents `remove` ahead of its release), so
the skill documents `list|create|bind` and says so. Nor the hosting build-sandbox keep-alive — an
infra fix with no surface change; the skills already say builds are async and must be polled.


### `cargo-mailbox-management` → 1.1.0, `cargo-project` → 2.1.0 — the domain half of a sending fleet

The pack documented mailboxes thoroughly and sending domains barely. `domainManagement` has no CLI surface, so the gap was invisible: nothing said how to price a domain, how many mailboxes to put on one, or what `defineDomain` can configure without replacing a zone.

- **New [`cargo-mailbox-management/references/sending-domains.md`](cargo-mailbox-management/references/sending-domains.md).** The `GET /v1/domainManagement/domains/search` availability and pricing call (undocumented until now, and `priceCredits: null` means not purchasable, not free); sizing domains by blast radius rather than capacity, since a flagged domain takes every mailbox on it; never sending from the primary domain; forwarding the apex so a lookalike is not a parked page; the `none` → `quarantine` → `reject` DMARC progression and why enforcing early blackholes your own mail invisibly; naming rules; and the two cost shapes, one-time-plus-renewal against recurring-monthly.
- **`defineDomain`'s spec was incomplete.** [`cargo-project/references/resources.md`](cargo-project/references/resources.md) listed only `adopt?` and `dnsRecords?`, so the only documented way to configure a zone was the one that replaces it. `redirectUrl`, `dmarcEmail` and `dmarcPolicy` are additive, shipped in `@cargo-ai/cdk` 1.0.77, and are now in the table and in the `defineDomain` note in [`cargo-project/SKILL.md`](cargo-project/SKILL.md).
- **New section in [`cargo-project/guides/authoring-resources.md`](cargo-project/guides/authoring-resources.md): asserting the graph without deploying.** `resetRegistry()` and `resources()` are exported and were documented nowhere. They are how you assert an invariant a type cannot express, and how you prove a refactor changed nothing by diffing the resolved specs.

Deliberately not added: the 5→40/day ramp, the `warmupStatus` machine, and `dailySendLimit` clamping already live in [`warmup-and-allowance.md`](cargo-mailbox-management/references/warmup-and-allowance.md) in more detail than the source material had.

### `cargo-project` → 2.0.0 (was `cargo-cdk`) — the `cdk` command group is now `project`

`@cargo-ai/cli` renamed `cargo-ai cdk` to `cargo-ai project` and kept `cdk` as an alias. The skill follows: `cargo-cdk/` is now [`cargo-project/`](cargo-project/SKILL.md), and every command example says `cargo-ai project …`. Unchanged on purpose: the `@cargo-ai/cdk` package and its imports, `npx @cargo-ai/cdk`, `cargo.state.json`, and the `define*` builders.

- **Needs the CLI release that ships the `project` group.** An older CLI answers `unknown command`; `cargo/cli-version` moves with it.
- **`cargo-cdk` → 2.0.0 is a redirect to `cargo-project`.** `npx skills add` never deletes an installed skill that disappeared upstream, so a plain rename would have left every existing install with a frozen `cargo-cdk` routing next to `cargo-project`. The next refresh overwrites that copy with a pointer, and a CLI that still hands off to `cargo-cdk` lands on it. It is marked with `metadata.redirect` ([`skill-redirects.mjs`](.github/scripts/skill-redirects.mjs)), so the skill count, routing evals, `llms.txt` and the Codex package skip it.
- **The approval hook gates `project deploy` and `project destroy`** alongside the `cdk` forms. Without the new pairs, the renamed deploy would have been auto-approved.
- Patch bumps for the links and command examples that pointed at the old skill: `cargo` → 1.25.1, `cargo-gtm` → 2.1.1, `cargo-hosting` → 1.0.2, `cargo-mailbox-management` → 1.0.3, `cargo-mcp` → 1.0.3, `cargo-observability` → 1.0.3, `cargo-orchestration` → 1.11.3, `cargo-segmentation` → 1.0.1.

### `cargo-orchestration` → 1.11.2, `cargo-cdk` → 1.2.4 — JS script node's `require` allowlist

The `script` node was documented as shipping `lodash`. It also allows `axios`, `cheerio`, `crypto-js`, `date-fns`, `jsonschema`, `url`, `uuid`, and `zod`. `knex` is not available. Listed in [`references/node-selection.md`](cargo-orchestration/references/node-selection.md), [`references/nodes.md`](cargo-orchestration/references/nodes.md), and [`guides/authoring-resources.md`](cargo-project/guides/authoring-resources.md) next to `js()`.

### `cargo-gtm` → 2.1.0 — the routing surfaces answer more of the questions people actually ask

Measured rather than guessed: of the 176 credits-based actions, **148 were reachable** from a routing surface (`stage-action-map.md`, the phase guides, `alternatives.md`, a recipe) and 28 were reachable only from their own provider playbook — findable if you already knew which provider to open, which is the wrong way round. This closes the gaps worth closing and leaves the rest deliberately: **154/176**.

- **Headcount had no section at all.** It is the most-asked company attribute and the first row of [`custom-datapoints.md`](cargo-gtm/recipes/custom-datapoints.md)'s feasibility gate, yet none of the four `salesNavigator.find*` actions appeared anywhere in [`stage-action-map.md`](cargo-gtm/references/stage-action-map.md). New **Headcount & workforce** section carries all four plus `companyEnrich.getWorkforce` (the only historical series), `linkedin.findCustomHeadcount` (0.5 — counts by keyword, for roles the fixed buckets don't have), and the `companyId` prerequisite that makes the cheap ones cost 0.30 on a list that arrived without one.

- **"Who works at this domain" was not a documented question.** Distinct from searching a population by title, and answered by `icypeas.scanDomain` (0.1, role addresses only) and `hunter.searchDomain` (1, named people, **max 10 per call**). New **Per-domain contact discovery** section, which also states the trap: looping `searchDomain` to build a list is the pitfall its own playbook warns about.

- **Three rungs that existed nowhere in the routing.** `rocketreach.lookupPerson` (1) and `mixrank.findPerson`/`findCompany` (4, last rung, the only phone-keyed resolution) join Enrich; `societeInfo` joins Sourcing and Enrich as **France-only** registry access — NAF code, collective agreement, filed accounts — which nothing else in the catalog reaches.

- **Hiring intent had one row.** `linkedin.searchJobs` (0.5) sits beside `theirStack.searchJobs` at the same price against a different index, and `linkedin.enrichJob` (0.25) is the per-posting drill-down after either.

- **Three new data-point rows** in `custom-datapoints.md`: lookalike companies (naming `companyEnrich.findSimilarCompanies`' **1-per-returned-row** billing, since `limit: 100` is 100 credits), per-domain contact discovery, and `aiArk.analyzePersonality` — catalog-unique, and framed as an input to *how you write* rather than a stored fact about a person.

- **What stays unrouted, on purpose.** The four LinkedIn engagement actions (`likePost`, `followProfile`, `visitProfile`, `commentPostComment`) — routing them as data points would undercut [`acceptable-use.md`](cargo-gtm/references/acceptable-use.md) §2's refusal to batch-blast them. Three `native` actions owned by other skills. `searchLeadsLegacy`, which its playbook prices at 300× its replacement. The `extract*Search` URL variants and the X engagement-graph drill-downs, which are finer grain on an already-routed surface, not separate questions. `sillage` and `piloterr` by decision.

### `cargo-gtm` → 2.0.0, `cargo` → 1.25.0 (router), `cargo-context` → 1.3.0, `cargo-connection` → 1.4.1, `cargo-orchestration` → 1.11.1 — the `cargo` provider leaves the docs

The first-party enrichment provider is no longer documented. Its playbook, its 21 priced actions, and every recipe step that led with it are gone; each one now leads with the rung the pack already named as its fallback. This is breaking for `cargo-gtm`: an agent that learned the old chains has to relearn all of them.

- **The playbook is deleted** (`cargo-gtm/provider-playbooks/cargo.md`), along with its rows in `skill-metadata.json` and `.github/data/integrations.json`, and its 21 rows in [`credits-cost-table.md`](cargo-gtm/references/credits-cost-table.md). Catalog counts follow the generated data file rather than the older hand-kept figure: **136 integrations, 176 credits-based actions of 513**.

- **The priority stack is seven providers, not eight.** `salesNavigator` / `aiArk` / `waterfall` / `FullEnrich` / `apolloio` / `theirStack` / `peopleDataLabs`. `aiArk` absorbs the firmographic role it was already cheapest at — `enrichCompany` is **0.01**, which [`stage-action-map.md`](cargo-gtm/references/stage-action-map.md) had listed as the catalog's cheapest company enrich while the recipes still led with a 0.5 action behind a 0.5 match step.

- **Substitutions, all promoted from the documented next rung.** Firmographics → `aiArk.enrichCompany` (0.01) → `companyEnrich.enrichByDomain` (0.25) → `waterfall.enrichCompany` (1). Person → `aiArk.enrichPerson` (0.1) → `waterfall.enrichContact` (2). Funding → `enrichCrm.getFunding` (1), now stated as the catalog's **only** credits-based funding action rather than a fallback. Technographics → `builtwith.getDomainSummary` (**free**) before `builtwith.enrichDomain` (1) or `theirStack.searchTechnologies` (0.5).

- **Dedupe stops being a paid step.** The `match*` actions existed to mint an id the other actions required; every replacement keys on the **domain** or a LinkedIn URL, so dedupe is now a free `storage query execute` against the workspace's own Companies / Contacts models. Recipes that spent 0.5/record to resolve an id now spend nothing.

- **The event feed has no replacement, and the recipes say so.** `fetchBusinessEvents` took a `timestamp_from`; nothing in the catalog does. [`funding-watch.md`](cargo-gtm/recipes/funding-watch.md), [`re-engagement.md`](cargo-gtm/recipes/re-engagement.md) and [`lost-deal-revival.md`](cargo-gtm/recipes/lost-deal-revival.md) are rewritten as a **diff**: re-pull, compare against the stored round date, keep what moved. That makes cadence the only cost dial, so funding-watch's default drops from daily to weekly and says why — a daily sweep re-bills unchanged data six days in seven.

- **Every credit budget was recomputed, not relabelled.** Build-TAM 2,955 → **2,210** for 500 companies + 1,500 contacts. Prospecting P2 821 → **107** for 200 verified prospects. ICP discovery 602 → **204** on 200 deals. Context bootstrap ~3 → **~1**. The custom-datapoints worked shortlist re-solves end to end (3.30/account, ~13,500 against a 12,000 balance) so its "the full fan-out does not fit" conclusion still follows from its own numbers.

- **Two data points the removal would otherwise have dropped silently.** `enrichBusinessFinancialMetrics` and `enrichBusinessRatingsByEmployees` had no entry in the substitution table above because they are not the same case. Revenue and NAICS survive — `companyEnrich.enrichByDomain` (0.25) returns them in the same call as firmographics — so [`custom-datapoints.md`](cargo-gtm/recipes/custom-datapoints.md) gains a row saying where they live. **Employee ratings have no successor at any price**, and that recipe now says so in a row of its own rather than letting the capability vanish between versions: "valuable, no obtainable source" is a line item it already treats as legitimate, and this is one.

- **CLI pin → 1.0.78** (`cargo/cli-version`, from 1.0.66).

### `cargo-billing` → 2.0.0, `cargo-orchestration` → 1.11.0, `cargo-gtm` → 1.19.0, `cargo-diagnostics` → 1.4.0, `cargo` → 1.24.0 (router) — the execution charge, which the pack said did not exist

A workspace's own numbers, reported back by a user: 419,183 orchestration executions against 481 credits of provider actions in one cycle, solving to **exactly 1 credit per 100 executions** — 90% of everything spent that cycle. The pack had told the agent the opposite, in three places that reinforced each other, so no amount of care with the cost table would have caught it.

- **The direct source.** `cargo-orchestration/references/troubleshooting.md` described `executions[].creditsUsedCount` as *"Per-node cost; agent and connector nodes are non-zero, native nodes are zero"*. The field is real and the description was accurate about the field — but read as pricing it says branches and variables are free. `cargo-diagnostics/references/play-optimize-credits.md` restated it and cited troubleshooting.md as the authority. Both now say **provider cost only**, and carry the charge that is attributed to no node.

- **The reinforcing source.** [`credits-cost-table.md`](cargo-gtm/references/credits-cost-table.md) is generated from the action catalog, which prices *actions*; structural natives (`branch`, `filter`, `switch`, `split`, `group`, `variables`, `start`, `end`) are excluded from `action list` altogether, so they appear in no price list in the repo — and "absent from the cost table" reads as free. The router's *"Everything else is free"* ([`cargo/SKILL.md`](cargo/SKILL.md)) said it outright. Corrected there and in [`actions.md`](cargo-orchestration/references/examples/actions.md): excluded from the catalog is not the same as free.

- **Estimates have two terms now** — `(provider cost × records) + (nodes × records ÷ 100)`. [`cost-discipline.md`](cargo-gtm/references/cost-discipline.md) §1 gains the formula, the instruction to measure the second term on the pilot (where it is free to observe) rather than infer it from the graph, and the rule to quote it in `CREDITS · SCOPE · CAP` whenever it exceeds ~10% of the total. It is a rounding error on an action-heavy chain and the entire bill on a step-heavy one: a 12-node routing sweep over 20,000 records is 2,400 credits with no provider call in it. Receipts now take the billing figure over an agent's own sum of action prices, because that sum structurally cannot include this.

- **`--unit` was documented as a value that returns `400`.** [`cargo-billing`](cargo-billing/SKILL.md) showed `--unit credits`; the flag accepts exactly `billing.credits`, `orchestration.executions`, `storage.records`. That matters beyond the typo: **with no `--unit`, all three units interleave in one `items[]` array**, so `{"slug":"success","count":1043}` sits next to `{"slug":"integration.peopleDataLabs.action.queryPeople","count":174}` — 1,043 *executions* beside 174 *credits*. `--unit orchestration.executions` is the only surface that shows the execution charge at all. New **"The execution charge"** section, a slug→unit table, and the `spans` cross-check (`SELECT execution_status, count() FROM spans`, which reconciles row-for-row).

- **The example slugs were invented.** `enrichment` and `ai_message` appeared in both [`response-shapes.md`](cargo-billing/references/response-shapes.md) and [`usage-metrics.md`](cargo-billing/references/examples/usage-metrics.md); the real families are `integration.<slug>.action.<action>`, `native.<action>`, `success` / `error`, and `insert`. Both files now carry a verified response. `.totalUsage`, referenced in the batch-estimate walkthrough, does not exist either — the response has one key, `metrics`.

- **New attribution step in the credit runbook.** [`play-optimize-credits.md`](cargo-diagnostics/references/play-optimize-credits.md) §2b attributes executions per workflow and per node slug, and gates the lever table on the comparison: if executions × 0.01 outweighs the provider sum, every cheaper-provider lever is noise and the only lever is node count. Tools are named as the usual reason a graph runs more nodes than it looks — a tool node costs one execution *plus* every node inside its own graph, which makes extraction a debuggability win, not a saving.

**Fixed here, now that no generator owns the header:** the table used to open *"The other 337 actions … cost no credits"* — true of provider price, false of anything that runs in a workflow. It was unfixable while the CLI generated it. [`credits-cost-table.md`](cargo-gtm/references/credits-cost-table.md) now states that those actions carry no *provider* price and points at the execution charge.

### `cargo` → 1.23.1 (router), `cargo-gtm` → 1.18.0 — generate the cost table, and stop omitting the native actions

The credits price list was hand-kept, and the first attempt to generate it read `connection integration list` — which is connector-only. Its own header claimed *"every credits-based action in the cargo catalog"* while silently omitting every billed **native** action: `sendEmail` (0.1), `modelAsk` (0.5), `fileSearch` (0.02/1k tokens). `sendEmail` is the whole outbound send path, priced at 0.1 in `cargo-mailbox-management`, and it was missing from the canonical price list.

- **Generated from `cargo-ai orchestration action list`** (`--kind connector` and `--kind native`), which spans connector, native, tool and agent — rather than `connection integration list`, where nothing can see a native action. Every billed action carries a `credits` array: `fixed` bills per call, `unit` per unit consumed, `package` per block, with `fixedCost` a base charge that **adds to** the metered rate rather than replacing it. **197** credits-based actions of the 534 the catalog exposes, up from the 145 the hand-kept table claimed and the 194 a connector-only generator found. Rows whose provider is `native` carry the `{"kind":"native","actionSlug":…}` shape in the header, since they have no integration slug to run under.

- **What the hand-kept table got wrong**, now that a generated one can be diffed against it: 145 actions listed where there are 197, four prices quoted from memory, and cost columns that concatenated every tier into an unreadable comma list (`openAi.instruct` rendered 28 numbers). Per-config pricing moves into a second section instead.

- **Two providers gained playbooks instead of staying unlisted**: `brightData` (Instagram / TikTok / Facebook / YouTube by URL, the catalog's only non-LinkedIn, non-X social coverage) and `proxycurl`. They were previously named as deliberate omissions, but an undocumented provider still appears in the cost table — so the acceptable-use framing is better stated than implied, and `brightData.md` opens with the consumer-targeting refusal that gates it. Only `openRouter` remains without one, and it has no credits-based actions to document.

- `stage-action-map.md` and `alternatives.md` point at the regenerated table and the new command.

### `cargo` → 1.23.2 (router), `cargo-orchestration` → 1.10.0, `cargo-ai` → 2.3.1, `cargo-gtm` → 1.18.1, `cargo-storage` → 1.2.2, `cargo-mcp` → 1.0.2, `cargo-mailbox-management` → 1.0.2 — pin the CLI at 1.0.66, and five commands that never existed

`cargo/cli-version` had drifted 19 releases behind npm (1.0.47 vs 1.0.66), and the bundle now documents commands that only exist in 1.0.66 — `orchestration action list` above all. The pin is what the session-start refresh installs, so leaving it meant an agent following these skills would reach for a command its CLI did not have.

- **Pin bumped 1.0.47 → 1.0.66.** Checked before moving it, not after: the CLI's whole command surface was diffed across the range, and the only removals are three billing commands (`add-payment-method`, `create-setup-intent`, `create-stripe-credits-checkout-session`) that no skill documents — `update-payment-method`, which the skills do use, replaced the first of them and is still there. Everything else in the range is additive.

- **`cargo-mailbox-management`'s version note was stale.** It warned that `mailbox get-warmup-stats` and the `--daily-target` default of 40 were "merged but not yet on npm". Both are live in 1.0.66. The note now says so, and keeps the older-CLI warning where it belongs: on an older CLI those subcommands print the group help instead of erroring, so a missing feature reads as a usage mistake.

- **`get-output-schema` no longer asks for a `config`.** [getcargohq/cargo#5740](https://github.com/getcargohq/cargo/pull/5740) makes it take an `action` plus an optional **`--data`**, the same pair `execute` takes, so the object `action list` returns pastes into all four action commands unchanged. The config-less `--action` works from the pinned 1.0.66 once that backend deploys; `--data` itself lands in CLI 1.0.67 and is marked as such wherever it appears. The gotcha row documenting the old `400` becomes a note about `--data` — which is the thing actually worth knowing, since some actions shape their output from their inputs (a HubSpot object type, a target sheet) and without it you get the generic schema. `cargo-mcp` picks up the same optional `data` on `get_action_schema`, and loses the line claiming MCP was safer than the CLI here; they now agree.

- **Five documented commands that do not exist.** Found by diffing every documented command path against the installed CLI while verifying the pin — and confirmed against 1.0.47's build too, so all five were **already broken at the old pin**. This is old debt the bump surfaced rather than caused:

  | Documented | Reality |
  | --- | --- |
  | `orchestration draft-release get / update / deploy` (18 sites) | `orchestration release get-draft / update-draft / deploy-draft` |
  | `ai template get <slug>` (6 sites) | No such subcommand — `ai template list` already returns each template **in full** (system prompt, model, temperature, actions), so filter it by slug |
  | `action execute --record` (5 sites) | `--data` |
  | `storage model list --dataset-uuid` (4 sites) | `model list` takes **no options**; every model carries `datasetUuid`, so filter client-side |
  | `storage model get-ddl --model-uuid <uuid>` | The uuid is positional: `get-ddl <uuid>` |

  Each replacement was verified against `--help` on 1.0.66, including that the flags carry over to the renamed release commands and that `deploy-draft` still has the shadowed `--version` the existing warning describes. `orchestration template get` is real and was left alone — only `ai template get` was fictional.

### `cargo` → 1.23.0 (router), `cargo-ai` → 2.3.0, `cargo-orchestration` → 1.9.0, `cargo-gtm` → 1.17.0, `cargo-connection` → 1.4.0, `cargo-mcp` → 1.0.1, `cargo-mailbox-management` → 1.0.1, `cargo-context` → 1.2.2, `cargo-quickstart` → 1.0.2, `cargo-workspace-management` → 1.2.2, `cargo-observability` → 1.0.2 — search for actions, and `config` stopped shouting

All of this is **shipped**: CLI **1.0.66** on npm. `orchestration action list` is new, and `config` split off the top-level action type (`Action` vs `ConfiguredAction`). One of those contradicted a sentence the bundle stated as fact; the other was being taught the wrong way round in 272 examples.

- **`cargo-ai mcp` with no `--server` now means something different.** It used to resolve "the workspace's only MCP server" and fail with `InvalidUsage` when there were none or several; it now bridges the platform `/mcp` (still after `CARGO_MCP_SERVER_UUID`). Same command, different server, depending on CLI version — so it is written down in [`cargo/references/gotchas.md`](cargo/references/gotchas.md) rather than left to be discovered. `cargo-ai`'s MCP section stops telling people to build a server before checking whether the platform one already covers the job, and [`cargo-mcp`](cargo-mcp/SKILL.md) gains the one `config` rule that surface needs: pass the `action` object as-is, never with a `config` — `get_action_schema` supplies the empty one itself, which makes MCP *safer* here than the CLI.

- **Search for actions; stop browsing the catalog for them.** New `cargo-ai orchestration action list <keywords>` is free, executes nothing, and covers the integration catalog, Cargo native actions, workspace tools, and agents in one call — returning a ready-to-run `action` object (`connectorUuid` resolved), the action's **credit costs**, and its autocomplete slugs. Documented in [`cargo-orchestration`](cargo-orchestration/SKILL.md) (decision tree, discovery list, quick reference) and in full — flags, ranking, response, the excluded structural natives — in [`references/examples/actions.md`](cargo-orchestration/references/examples/actions.md).

- **Its older sibling `connection action search` was never documented at all.** It shipped in CLI 1.0.36 and no skill mentioned it, so [`cargo-connection`](cargo-connection/SKILL.md) now opens with both searches and a table for choosing between them: `action list` is the default (it hands you something runnable), `action search` is the one that answers *which **paid** actions match this?* (`--credits-only`) and *what does this category offer?* (`--category`) — two filters `action list` does not have. `integration list` / `integration get` are demoted to what they are actually good at: the integration itself, and the full input schema of an action you have already picked. `cargo-gtm`'s cost-discipline reference also loses a **phantom command** — `connection integration list-actions`, which has never existed — replaced by the two real free lookups.

- **`config` is gone from every top-level action — 272 examples across 79 files.** `execute`/`execute-batch` take the action with no `config` key, which is exactly the shape `action list` returns, so a search result now pastes straight into a run. The CLI's own help says it: *"Inputs go in --data, not in the action. 'config' is optional; omit it."* Workflow **nodes**, alert `--actions`, play `healthAlertActions`, and agent / MCP-server `--actions` keep theirs — the strip was scoped to leave those untouched. Verified end to end on a free native action: `execute` with no `config` key returns `status: "success"`, `creditsUsedCount: 0`.

- **The exception, live-verified: `get-output-schema` still *requires* `config`.** Alone among the action commands it validates `configuredAction`, so the `action` object from `action list` — which carries none — fails `400 — expected record, received undefined` at `action.config`. The CLI's own `--help` examples for that command omit `config` and therefore all 400. Documented as a gotcha row and beside every `get-output-schema` example, which keep their `"config": {}` on purpose. **This is an upstream bug, not a docs problem** (`apps/backend/src/http/routes/v1/orchestration/action/getOutputSchema.ts` against `packages/cli/src/commands/orchestration/action.ts`).

- **Inputs misplaced into `config` are now dropped, not rejected.** The guard that answered `A top-level action does not use action.config…` was deleted, so the action runs with **no inputs** — a provider-side missing-field error, or an empty result, that never mentions `config`. Recorded in the router's critical rules, `cargo-connection`'s input-schema footgun, [`cargo-mcp`](cargo-mcp/SKILL.md), and the gotchas table, each naming it as the first thing to check when a call comes back empty for no visible reason.

- **Nine documents were telling agents to do exactly that.** The four LLM playbooks (`anthropic`, `openAi`, `gemini`, `perplexity`) put `model`/`advancedSettings`/`output` in the action's `config`, as did [`references/prompt-library/index.md`](cargo-gtm/references/prompt-library/index.md), [`recipes/outreach-activation.md`](cargo-gtm/recipes/outreach-activation.md) step 5, [`recipes/review-and-iterate.md`](cargo-gtm/recipes/review-and-iterate.md), and [`recipes/ads-audience-activation.md`](cargo-gtm/recipes/ads-audience-activation.md). `instruct`'s schema is unambiguous — `model` and `prompt` are *required inputs* — so those calls were already wrong under the old backend (rejected) and quietly wrong under the new one (billed at default settings, or JSON-schema output silently downgraded to free text). All nine now put inputs in `--data`/`--records`. The ads recipe also lost two `action execute-batch --model-uuid --filter` invocations against flags that do not exist, and `{{record.…}}` expressions that only resolve inside a node graph; it now fetches the segment first and shapes records with `jq`.

- **Not bumped: `cargo/cli-version`, still 1.0.47 — now 19 releases behind npm (1.0.66).** `orchestration action list` needs 1.0.66, and on an older CLI an unrecognised subcommand prints the parent group's help and **exits 0** rather than erroring, so the failure is silent. Moving the pin is a human call, so this is flagged rather than done.

### New skill — `cargo-mcp` → 1.0.0, `cargo` → 1.22.0 (router) — Cargo has a hosted MCP server now

`https://mcp.getcargo.io/mcp` is live and serves thirteen platform tools (`whoami`, `get_usage`, `search_actions`, `get_action_schema`, `autocomplete_action`, `execute_action`, `execute_action_batch`, `get_run`, `get_batch`, `list_runs`, `list_models`, `describe_model`, `query_models`) plus whatever a workspace published with `defineMcpServer`. Nothing in the bundle covered it, and the router said the opposite.

- **New [`cargo-mcp`](cargo-mcp/SKILL.md)** — the sixteenth capability skill, and the only one that documents a surface that is not the CLI. Connect (OAuth discovered from the server's own `401` challenge, or a workspace-scoped bearer), the discover → price → execute → poll spine, and the routing table for when to call an MCP tool versus shelling out to `cargo-ai`.

- **The router's MCP section was wrong.** It stated "There is no first-party 'Cargo MCP server'", which was true when written and is not now. Rewritten as a three-way disambiguation, because three separate things in this product are called MCP and they share no answers: the **hosted server** (this skill), a **workspace server** published with `ai mcp-server create` and served over stdio by `cargo-ai mcp` (`cargo-ai`), and an **MCP client attached to a Cargo agent** via `release update-draft --mcp-clients` (`cargo-ai`).

- **Three failure modes the skill exists to catch.** The token binds a session to exactly one workspace with no override, so a misconfigured client returns real records belonging to someone else and reads as success. `execute_action` fanned out record-by-record costs more than `execute_action_batch` and leaves nothing to inspect. And `query_models` is not SQL: it lists rows with a limit and an offset, so an agent that aggregates its output silently truncates.

- **Routing:** `"How do I use Cargo from ChatGPT?"` now expects `cargo-mcp` rather than `cargo-ai` in `evals/routing.jsonl`; three cases added for the new surface.

### New skill — `cargo-mailbox-management` → 1.0.0, `cargo` → 1.21.0 (router), `cargo-gtm` → 1.16.0, `cargo-cdk` → 1.2.3 — Cargo sends now

`mailboxManagement` landed in the CLI ([getcargohq/cargo#5493](https://github.com/getcargohq/cargo/pull/5493), plus warm-up stats in [#5646](https://github.com/getcargohq/cargo/pull/5646)) and nothing in the bundle covered it. It is the first domain that makes Cargo **own the inbox** — provision a mailbox on a sending domain, warm it, deliver from it, and read the replies — so the gap was not one more capability skill, it was a skill whose absence let an agent send mail with no idea what it cost or what governed it.

- **New [`cargo-mailbox-management`](cargo-mailbox-management/SKILL.md)** — the fifteenth capability skill. Six command groups (`mailbox`, `message`, `thread`, `event`, `suppression`, `pricing`), the send that is deliberately *not* in them, and four references: [`warmup-and-allowance.md`](cargo-mailbox-management/references/warmup-and-allowance.md) (the ramp arithmetic and fleet sizing), [`sending.md`](cargo-mailbox-management/references/sending.md) (the `sendEmail` action), [`response-shapes.md`](cargo-mailbox-management/references/response-shapes.md), [`troubleshooting.md`](cargo-mailbox-management/references/troubleshooting.md), and eight worked recipes.

- **The two facts an agent gets wrong without it.** A mailbox is a **recurring monthly credit charge** (100–160 per mailbox per month), not a per-record one, and `mailbox remove` is the only way to stop it — every other paid surface in the pack bills per row, so the existing cost instinct is the wrong one here. And volume is a **ramp, not a setting**: real sends go 5/day → 40/day linearly over 45 days from `warmupStartedAt`, a mailbox that never ran `start-warmup` is pinned at 5/day forever, `stop-warmup` resets the anchor to day 0, and `dailySendLimit` can only tighten it. A fleet bought today sends `5 × mailboxes` tomorrow, which is the sentence that has to be said before anyone provisions one.

- **Sending is an orchestration action, on purpose.** Delivery is the native `sendEmail` action (`{"kind":"native","actionSlug":"sendEmail","config":{}}`, inputs in `--data`, **0.1 credits fixed**) rather than a `mailboxManagement` command, so a send inherits orchestration's pacing, retry, and credit accounting instead of bypassing them. It is rate-limited per mailbox against that mailbox's own allowance, and a refused send is a **node error with a reason** — `recipientSuppressed`, `dailyLimitReached`, `mailboxNotActive` — not a thrown exception and not a silent success. Three of the reasons never succeed on retry, which is the difference between a list problem and a transient one.

- **`cargo-gtm`'s acceptable use said the pack never sends.** [`references/acceptable-use.md`](cargo-gtm/references/acceptable-use.md) §1 read *"Nothing in this skill sends mail: the outreach recipes stop at send-ready variables and hand off to the workspace's own sequencer."* That paragraph is the substance of the remedy after the OpenAI Plugins Directory rejection recorded below, and `mailboxManagement` made it false. §1 now says what is actually true — the recipes still stop at send-ready variables, and where the sequencer is Cargo's own the same three checks run first, the warm-up ramp is the ceiling, and an unsubscribe writes a suppression no later send may work around. §6 names the ramp explicitly and calls spreading one campaign across extra mailboxes what it is: the §2 evasion refusal wearing a fleet. §7 cross-references the new skill; the routing table and [`recipes/outreach-activation.md`](cargo-gtm/recipes/outreach-activation.md) point at it as the fourth handoff target.

- **Suppression is workspace-wide, automatic, and has no removal command.** Every send carries a signed `List-Unsubscribe`; a recipient using it writes a `suppression` row and the engine refuses every later send to that address, normalised so casing cannot slip one back in. Recorded alongside the honest gap next to it: **`bounced` has no producer yet** — nothing parses delivery-status notifications, so bounces write no events and do not auto-suppress. An empty bounce count is not a clean list, and the skill says so rather than letting an agent report it as one.

- **`cargo-cdk` gained `defineMailbox` and `defineDomain`** in the same CLI release and had documented neither. Both are now in the builder table, with the rules that bite: `domain`/`username`/`type` are **create-only** (a change is destroy + recreate, i.e. a new inbox at the bottom of a 45-day ramp), a deploy charges the monthly fee and polls `refreshStatus` for up to 5 minutes, and `dnsRecords` is the **whole zone, not a patch**.

- **Known gap, filed rather than papered over.** `mailbox create --domain-uuid` is required and **no `cargo-ai` command lists sending domains** — `domainManagement` has an API client and no CLI surface. The skill says so up front and gives both workarounds (the web app, or CDK `defineDomain` + `cargo.state.json`) instead of leaving an agent to guess a UUID.

- **Registration and evals.** Counts move 17 → 18 across the router, README, `AGENTS.md`, `CONTRIBUTING.md`, and the three plugin manifests; `mailboxManagement` joins `KNOWN_CLI_DOMAINS`. Seven new cases in `evals/routing.jsonl` — five positive, and two hard-tier negatives pinning the boundary the word "email" blurs: *"write me a first-touch email"* stays on `cargo-gtm`, *"what did that email-sending workflow cost"* stays on `cargo-billing`. Core tier 93/93.

### `cargo-orchestration` → 1.8.0, `cargo-diagnostics` → 1.3.0 — the ASCII diagram format, and routing "show me the workflow"

CLI 1.0.56 adds `--format ascii` to `node diagram`, so the command now renders a drawing a person can read in a terminal as well as a Mermaid block to paste elsewhere. Two gaps went with it.

- **Format selection.** `references/node-diagram.md` gains a `## The ASCII format` section: a table that picks the format by where the output is going, the legend (detour `├──┐…├──┘` vs fork `┌──┴──┐`, `┆ on failure`, `💳`, `◀━`, `↑`), and the width limit. Its closing section used to say "don't replace the diagram with an ASCII drawing; it wastes context and reads worse than the sentence" — true when the only option was hand-drawing one, wrong now that the CLI emits a real drawing, so it is replaced by the fallback for CLIs older than 1.0.56. The flag table, the JSON shape, and the `Show the graph, don't describe it` callout in `SKILL.md` all carry `--format` now.

- **Routing.** The reference documented the command well, but `cargo-orchestration`'s **description** carried no visualise vocabulary at all, and the description is the only thing an agent reads before deciding whether to load a skill. A session asked to explain a workflow therefore never loaded this skill: it fell back to `workflow list` / `release get-deployed` and reconstructed the routing by hand, which drops every `fallbackChildUuid` hop and describes a workflow that survives a provider outage as one that dies on it. The description now leads with "or show what it would run" and carries `"show me the workflow"`, `"what does this tool do"`, `"visualize this play"`, `"draw the graph"`, `"explain this workflow"`.

- **`cargo-diagnostics`** gains a fourth evidence surface (`node diagram --run-uuid <uuid> --highlight <slug>`) and the rule that a step which looks skipped is often one reached via a fallback edge, which is a different diagnosis with a different fix. Description picks up `"it went down the wrong path"`, `"this step never ran"`, `"show me what the run did"`.

- **Evals.** Six new cases in `evals/routing.jsonl` pin the split: drawing a healthy graph goes to `cargo-orchestration`, drawing a run that broke goes to `cargo-diagnostics`. Core tier 86/86.

### `cargo` → 1.20.1 (router), `cargo-gtm` → 1.14.1 — clearing the plugin scanner's gate

The listing PR at `hashgraph-online/awesome-ai-plugins#72` requires this repo to run [`hashgraph-online/ai-plugin-scanner-action`](https://github.com/hashgraph-online/ai-plugin-scanner-action) on push and pull request, and their contribution gate re-scans the repo with the same thresholds — `min_score: 80`, `fail_on_severity: high`. The first run scored **71/100** with one critical and one high finding, so the gate was failing on substance rather than on wiring. This is the substance. The bundle now scores **92/100 (A)** with zero critical and zero high findings.

- **Every `uses:` in `.github/workflows/` is pinned to a full commit SHA** with the version in a trailing comment, and new [`.github/dependabot.yml`](.github/dependabot.yml) watches the `github-actions` ecosystem weekly so the pins move on a schedule instead of never. GitHub Actions is the repo's only real dependency surface — the skills are markdown and the runnable files use only the shell and the Node standard library.
- **New [`SECURITY.md`](SECURITY.md)** — private vulnerability reporting through the repo's Security tab, an explicit in-scope/out-of-scope boundary (this bundle, not the `cargo-ai` CLI or the Cargo platform), and the hardening the repo already applies. A skill bundle installs straight into an agent, so "open a public issue" is the wrong default for a report about it.
- **The router no longer inlines the `curl … install.sh` bootstrap.** The scanner flags any `curl <url>` inside a `SKILL.md` as a risky skill instruction, and it is right to: a skill file is an instruction an agent may act on, and the one thing this paragraph has always said is that the agent must *not* run that installer itself. The guidance is unchanged and slightly sharper — the command now lives only in [`README.md`](README.md), where a human runs it.
- **`cargo-gtm/scripts/lib/common.ts` uses `execFileSync` instead of `execSync`** for its one subprocess call (`npm root -g`). Same behavior, no shell to interpret a command string, and it clears the scanner's only critical finding. Windows gets the `npm.cmd` shim by name, since without a shell there is nothing to resolve it.
- **Manifest and marketplace metadata filled in** — `repository`, `license`, and `keywords` in [`.codex-plugin/plugin.json`](.codex-plugin/plugin.json) (the root [`plugin.json`](plugin.json) already carried them), a `category` on the [`.agents/plugins/marketplace.json`](.agents/plugins/marketplace.json) entry, and a new [`.codexignore`](.codexignore) keeping repo tooling out of what a Codex install carries.
- **`plugin-scanner.yml` sets `write_step_summary: false`** and publishes the report itself. The action's own summary step is skipped when the scan exits non-zero — exactly when the report matters — so owning it means the report lands identically whether the gate passes or fails, instead of being printed twice on success and not at all on failure.

Two medium findings are left standing on purpose. `SOCIAL_ENG_ANTHROPIC_IMPERSONATION` fires on the literal string `anthropic` in `cargo-gtm`'s provider list, which is a Cargo integration slug that [`sync-trigger-slugs.ts`](.github/scripts/sync-trigger-slugs.ts) keeps in sync with the CLI — the name is correct and dropping it would make the description wrong. `DATA_EXFIL_JS_NETWORK` fires on `fetch(` in the QA script that downloads a run's outputs from a signed URL, which is the whole point of the function. Neither is a gate failure; both cost the same 8-point Cisco check, so neither is worth contorting the code for.

### `cargo-orchestration` → 1.7.0, `cargo` → 1.20.0 (router), `cargo-diagnostics` → 1.2.0, `cargo-cdk` → 1.2.2 — draw the workflow

Nothing in the bundle told an agent to show a node graph as a picture. The only nudge was one line in `interaction.md` — "a compact node-flow sketch or table beats prose" — which left the format to the model, so the plan gate asked users to approve a graph they had to reconstruct from prose. Meanwhile every surface these skills print into (Claude Code, GitHub, the Cargo docs) renders Mermaid.

- **New reference [`cargo-orchestration/references/node-diagram.md`](cargo-orchestration/references/node-diagram.md)** — when to draw one (plan gate, "what does this play do", trace reporting) and when not to (≤ 3 linear nodes), the shape/edge mapping for every node kind, marking paid nodes, and the correctness rules that separate a true diagram from a plausible one.
- **The generator is a CLI command, not a skill script.** `cargo-ai orchestration node diagram` (free, runs nothing) takes one source — `--nodes` (or `-` for stdin), `--file`, `--workflow-uuid` (`--draft` for the draft), `--release-uuid`, `--run-uuid` — and returns `{"diagram":…,"format":"mermaid","warnings":[…]}`, or the fenced block with `--raw`. Flags: `--title`, `--direction`, `--paid` (💳), `--highlight` (red). Prototyped here as a script, then moved into the CLI ([getcargohq/cargo#5580](https://github.com/getcargohq/cargo/pull/5580)); **requires CLI ≥ 1.0.54**, so the `cli-version` pin moves in the follow-up that ships with the release.
- **`slug` is not a key — two live footguns.** A shipped waterfall carries **six** nodes slugged `variables`; a play carries an `agent` and a `variables` node both slugged `classify`. A slug-keyed diagram silently merges them and reroutes every edge that touched them, so the command keys on `uuid`. Recorded as a router gotcha and in `response-shapes.md`, with the knock-on for `{{nodes.<slug>…}}` and `runContext.<slug>` ambiguity.
- **`run get` returns `nodes` **or** `releaseUuid`, never both** — inline graph for an `action execute` run, `releaseUuid` and no graph for a run from a deployed tool/play. Documented in `response-shapes.md` and as a gotcha; `--run-uuid` follows whichever the run has, so nobody has to know which kind they were handed.
- **`release get`'s documented response was a summary of the real one** — it showed `nodes[]` as `{uuid, slug, name}`. Live releases return the whole graph (`kind`, `actionSlug`, `integrationSlug`, `config`, `childrenUuids`, `fallbackChildUuid`, `position`), which is why one call is enough to draw the workflow. Corrected, including that `tool`/`agent` nodes carry `toolUuid`/`agentUuid` as **top-level** fields and have no `actionSlug`.
- **Fallback edges are drawn two different ways** because they mean two different things: `fallbackChildUuid` pointing at a *different* node is the waterfall mechanism (dashed `-. on failure .->` edge); pointing at the node's own next step just means a failure doesn't stop the run (a `↷` on the label, not a second arrow that clutters the graph).
- **Call sites wired** — the plan gate and presenting defaults in [`cargo/references/interaction.md`](cargo/references/interaction.md), the router's orchestration rules, the "validate, diagram, ask, deploy" sequence in `nodes.md` and `SKILL.md`, trace presentation in [`cargo-diagnostics/references/run-trace.md`](cargo-diagnostics/references/run-trace.md), and `cdk plan` (which shows which resources change, never what a play *does*).

Verified against a live workspace on every source the command accepts: the diagram in the reference is its own output on a real play, and it parses under mermaid 11.

### `cargo-gtm` → 1.14.0, `cargo` → 1.19.2 (router) — designing custom datapoints, not just filling them

Every recipe in the pack assumed the field was already named: `source-planning.md` sources one field you asked for, `icp-discovery.md` needs closed deals to mine. Nothing covered the blank page — *"what should we even be collecting?"* — which is where the GTM conversation actually starts, and which an LLM will happily answer with ten plausible attributes, four of which have no obtainable source at any price.

- **New [`cargo-gtm/recipes/custom-datapoints.md`](cargo-gtm/recipes/custom-datapoints.md).** Research the seller from fetched pages (not model recall) → draft candidates against the discriminator test → **gate each one on a real catalog action, its credit cost, and a probed hit rate** → present a costed shortlist with the cut list and the full-fan-out arithmetic → columns, scoring, segment, refresh cadence. The gate is the point: a candidate with no action slug is a research note, and saying so is more useful than padding the list to ten.
- **Attribute vs signal, mechanically.** In Cargo a live signal is a *tracked column diff* — the recipe ends by putting the signal-bearing attributes into `--tracking-column-slugs` at segment creation and reading the delta feed, the step whose omission makes `updatedRecordsCount` sit at `0` forever.
- **Two prompts in [`references/prompt-library/data-extraction.md`](cargo-gtm/references/prompt-library/data-extraction.md)**: `custom-attribute-extraction` (one defined attribute from page text, with a confidence band and a verbatim evidence quote — `Unknown` is a first-class answer, because an unsupported value in a scoring column is a decision made on noise) and `technology-adoption-state` (mixed evidence → `individual_usage` … `company_standard`, with a hard rule that one job posting never establishes company-wide adoption).
- **Costing that reconciles.** Every price in the recipe is credits *per account*, which for a row-billed action is not the action's unit price: `theirStack.searchJobs` at 0.5/posting is 1.50 an account at `limit: 3`, and unbounded on exactly the high-growth accounts the field exists to find. The two ID prerequisites (`cargo.matchBusiness` 0.5, a LinkedIn `companyId` 0.05) are named as per-account entry fees and recomputed per approval option, since cutting an attribute can cut its prereq too. The worked shortlist is fully explicit so the totals can be checked against it.
- First-party fields — product usage, activation, billing — are called out as structurally unavailable for net-new accounts and routed to `account-expansion.md` instead of quietly ranking customers above prospects. **Website-visitor identification is explicitly not in that group**: `snitcher` surfaces mostly-cold companies and belongs in a net-new schema; what disqualifies it from a sourced shortlist is that it is arrival-driven, not that the prospect never logged in.
- Routed from the router table, the `cargo-gtm` recipe table, the README, and `llms.txt`, with `"what data points should we collect on accounts"` added to the `cargo-gtm` triggers. The three plugin manifests follow the router to 1.19.2.

This bump also carries [`recipes/clay-to-cargo.md`](cargo-gtm/recipes/clay-to-cargo.md) from #101, which added the recipe without moving `cargo-gtm` off 1.13.0 — so 1.14.0 is the release that actually publishes it.

### `cargo-analytics` → 1.5.0, `cargo-orchestration` → 1.6.3 — what the run exports actually contain

Chasing the run-discovery report one layer down — "can I get the run context for more than one run at a time?" — turned up that the export commands were documented as something they are not. `run download` was described as returning "each run as a JSON object with status, timing, executions, and `runContext.<nodeSlug>` containing per-node outputs". It returns a signed URL to a **gzipped CSV** with one column per node slug holding that execution's `title` — the truncated summary the diagnostics runbooks call "never evidence". No `runContext`, no `executions[]`, not JSON. An agent following this skill to debug a batch got titles and believed it had outputs.

- **The `run download` section rewritten** around the real columns, with an explicit warning to treat it as a status board across many runs rather than evidence of what a node produced.
- **`run download-outputs` corrected**: `--output-node-slug` is optional (it falls back to the last executed node), not required as documented, and each row carries `input` (the first node's resolved config) + `output`. Also notes that without `--limit` the file covers every matching run of the workflow.
- **New "Getting the full `runContext` for several runs" section** answering the question directly: you can't in one call — the context is a per-run S3 object and `run get` is the only command that hydrates it. The two exports are projections; loop `run get` over the UUIDs from the discovery ladder for anything in between. Orchestration SQL is ruled out explicitly (`runs`/`spans` have no input/output columns).
- **`--is-finished` documented as what it is, not swapped out.** It maps to `finished_at IS NOT NULL`, which is **wider than `success` + `error`**: `cancelled` (`cancelRuns.ts`) and `skipped` (`launchRuns.ts`) stamp `finishedAt` too, and skipped is routine — `checkToSkipRuns` marks records skipped as ordinary dedupe behavior. Substituting statuses for the flag would silently under-report on any play that skips records. The `run download` section now shows both forms side by side with a note not to treat them as interchangeable. The flag returns `400 unrecognized_keys: isFinished` until `getcargohq/cargo#5579` reaches production, and that fix is a **backend deploy** — independent of the CLI release and of this bundle's pin — so rather than a caveat that expires on a date the bundle can't observe, `troubleshooting.md` carries a generic `400 unrecognized_keys` row that stays useful whatever the flag.
- **The partial-retry pattern in `cargo-orchestration/references/polling.md` fixed.** It piped `run download` stdout into `jq '.recordId'`, which cannot work against a signed URL to a gzipped CSV whose column is `_record_id`. Now uses `run list` (`runs[].recordId`) under 100 rows and orchestration SQL past it, plus the pilot gate before re-enrolling a failed set.
- **`response-shapes.md` gains real entries** for `run download` and `run download-outputs`, and corrects `batch download` — also a `{"url": …}`, not "streamed to stdout".
- **A `500` row added to analytics troubleshooting**: `run download` fails outright for a workflow that resolves to zero active nodes, which is not something the caller can loosen their way out of.

Verified against CLI 1.0.52 and the backend source. The underlying defects are fixed in `getcargohq/cargo#5579`; these docs describe the behavior an agent meets today.

### `cargo-diagnostics` → 1.1.0, `cargo-orchestration` → 1.6.2, `cargo` → 1.19.1 (router) — find the run when all you have is a symptom

A user testing a play in the UI editor reported twice that Claude Code "can't find the input and output of the nodes" of the run, and assumed the editor was the cause. It wasn't. `cargo-ai orchestration run list` **requires** `--workflow-uuid` and has no "most recent run" form, and `run-trace.md` § 0 — the one place that told an agent how to find a run — already assumed a `workflow_uuid` in hand. Asked to "look at the last run", an agent had nothing to call, and reported the data as inaccessible. It isn't: orchestration SQL over `runs` takes no filter at all.

- **`run-trace.md` § 0 rewritten as a discovery ladder**, ordered by what the user actually hands you rather than by what the CLI wants: no UUID at all (unfiltered `runs`, newest first), a company or domain (`record_title ILIKE '%…%'` — the column holds the record title, or the input payload for record-less runs), a play or workflow by name (`play list` → `play.workflowUuid` → filter, since `runs` has no play column). Batch-sweep exemplars still skip ahead.
- **An explicit instruction not to give up at `run list`** in both the runbook and the diagnostics routing section. This is the failure the report describes: a refusal from one command read as an absent capability.
- **Two error rows for the discovery step itself**, both hit while verifying against CLI 1.0.52: `SELECT * FROM runs` fails with `Limit for number of columns to read exceeded. Requested: 51, maximum: 50` (the obvious first probe returns an error that reads like the table is missing), and `Unknown expression identifier` for the columns agents guess at — `runs` has no `play_uuid`, `name`, or trigger-source column. The confirmed column set is listed.
- **A statement of what the editor does *not* change:** CLI, scheduled play, and UI-triggered runs all land in `runs` and are readable with `run get`. A run visible in the UI that these queries don't return is a bug to report, not a boundary to explain away.
- **Same fix at the other two doors an agent arrives through** — the `run list` caveat plus a pointer to the ladder in `cargo-orchestration/references/troubleshooting.md` § "Debugging a workflow run", and two rows in the router's [`cargo/references/gotchas.md`](cargo/references/gotchas.md) (`run list` can't find "the last run"; `SELECT *` fails on `runs`).

No CLI change is needed for any of this — the surfaces already existed, they just weren't reachable from the question a user asks.

### `cargo-connection` → 1.3.0 — `integration list --slugs`

`cargo-ai connection integration list` now filters with `--slugs` (replaces `--slug`). Documented in the skill, the integrations examples, and the list response-shape filters.

### `cargo-gtm` → 1.13.0, `cargo` → 1.19.0 (router) — acceptable-use gates after the OpenAI spam rejection

The OpenAI Plugins Directory rejected `cargo-gtm` under **Spam mass abuse**. The description was the whole case against it — *"find emails, phones and LinkedIn URLs"*, *"write cold emails"*, *"build me a list of"* — contact harvesting plus bulk cold mail, with nothing in 8,800 lines about consent, suppression, or volume. Opening the archive confirmed it: the outreach guide and the prompt library are cold-email prompts end to end. Rewording alone would have been dressing it up, so this is both halves.

- **New [`cargo-gtm/references/acceptable-use.md`](cargo-gtm/references/acceptable-use.md)**, a peer of `cost-discipline.md` at the same mandatory tier: a refusal table (undifferentiated fan-out, consumer targeting, lists with no stated origin, contacting a suppressed record, filter or identity evasion, auto-dialing, batch-blasting LinkedIn engagement actions, scraping around a licensed provider action), three free blocking checks before any outreach step — *basis*, *suppression*, *relevance* — what drafted copy must carry, and the data-hygiene obligations that follow a person out of the workspace.
- **Wired into the path an agent walks**, not filed beside it: a mandatory section in `cargo-gtm/SKILL.md` above Bootstrap, the outreach row of its routing table, a gate atop [`guides/writing-outreach.md`](cargo-gtm/guides/writing-outreach.md), a "before you start" block in [`recipes/outreach-activation.md`](cargo-gtm/recipes/outreach-activation.md) that subtracts suppression *before* enrichment (also cheaper), and the router's own `cargo-gtm` critical-rules block. The opener prompt now returns `NULL` when no signal justifies writing to that person.
- **Descriptions rewritten to be accurate rather than spam-shaped** — B2B, licensed providers, the gates stated up front, and the fact that the pack sends nothing itself. Every routing-eval trigger survives except two rewordings (`"write cold emails"` → `"write a first-touch email"`, `"find emails for these"` → `"find work emails for these accounts"`), so `evals/routing.jsonl` line 14 is worth re-running before the next upload.
- **`.claude-plugin/plugin.json` → 1.19.0.** The OpenAI directory is a submission-time snapshot — published skills do not update live — so a resubmission has to claim a new version.

### `cargo-billing` → 1.1.0 — adding a card without a human

An agent that hit the free-tier ceiling had nothing to do about it: the skill documented how to read the balance and nothing about how to pay. `cargo-ai billing subscription update-payment-method` now takes card details directly (`--card-number`/`--card-exp`/`--card-cvc`, or `--card-stdin`), tokenizes them against Stripe from the caller's machine, and sets the result — no browser anywhere in the loop. Passing no arguments keeps the old behavior: a hosted-form URL to hand to a human, polled until the card lands.

- **New "Adding a card" section** in [`cargo-billing/SKILL.md`](cargo-billing/SKILL.md) covering the three input modes, why `--card-stdin` is preferred over the flags (a card number passed as an argument is visible in shell history and to anything reading the process list), and an instruction never to invent card details or reuse a number from earlier in the conversation.
- **Decline handling is documented as a normal outcome, not an error path.** The card is verified against the issuer before it becomes the default, so `cardDeclined` arrives with the issuer's `declineCode`. On the spend-limited virtual cards agents are increasingly issued, that is the difference between "ask the cardholder to raise the budget" and "wrong card" — the agent can only tell them apart if it reads the code. `authenticationRequired` means 3-D Secure and has exactly one remedy: fall back to the hosted form.
- **Rate limit surfaced** — 10 card updates per hour per workspace, shared with setup intents — with a note that retrying a declined card is what exhausts it.
- **New response shapes and troubleshooting rows** in [`references/response-shapes.md`](cargo-billing/references/response-shapes.md) and [`references/troubleshooting.md`](cargo-billing/references/troubleshooting.md), including `get-credit-card` returning `undefined` for a free-tier workspace with no card.
- **Routing triggers added** for "add a card", "update my payment method", and "why was my card declined".

Requires `@cargo-ai/cli` ≥ 1.0.51. The bundle pin in [`cargo/cli-version`](cargo/cli-version) is 1.0.47, so this must not publish before the pin moves — otherwise the documented flags do not exist in the CLI an agent installs.

### `cargo` → 1.18.2 (router) — close the ClawHub security-audit gaps

ClawHub's automated audit of the published bundle (SkillSpector, v1.18.1) returned **Review** with five findings. Three were real documentation gaps — not behavior changes, just places where the bundle assumed the reader had the whole thing in context. Fixed here.

- **Bootstrap use-case now carries the credential warning.** [`references/use-cases.md`](cargo/references/use-cases.md) §6 opened on `workspaceManagement token create` as a bare numbered step. The "shown once → secrets manager" rule lived in ~10 other files but not this one, so an agent that loaded only the use-cases reference never saw it. Added a note covering token handling, least-privilege scoping (the bootstrap needs admin; the token that later runs plays does not), and confirming the token's scope and the invite list — steps 1 and 3, the two that actually grant access — before running them. The audit's "modifying shared state" finding.
- **The `curl … install.sh | sh` bootstrap now says what it is** in [`README.md`](README.md) and [`cargo/SKILL.md`](cargo/SKILL.md) — a network-fetched script piped to a shell, with the by-hand equivalent and a download-once-then-run recipe for anyone who wants to read the exact bytes they execute. The router additionally tells the agent never to run it on the user's behalf without asking. Both files avoid pointing readers at the private `getcargohq/cargo` repo, and `cargo-workspace-management/SKILL.md` no longer inlines the pipe-to-shell command while describing what the installer wires up.
- **The `cli-version` pin is now documented as a safety property, not only a coherence one.** The audit read job 1 as "encourages automatic remote updates", which is fair for a session-start step that installs a global npm package and rewrites the skills bundle on disk. The [pin](cargo/cli-version) is what makes it a reviewed constant rather than whatever `latest` resolved to that morning. `cargo/SKILL.md` now says so, tells the agent to surface the refresh the first time it runs rather than doing it silently, and marks the pin read-only — never bumped to work around a failing command.

The two remaining findings need no change: "external transmission to `api.getcargo.io`" is the product's own API, and the 97%-confidence "External Script Fetching" match is the same installer covered above.

### Repository — agent discoverability pass

The `description` field is the only text an agent weighs before deciding whether to load a skill; everything else in the bundle is invisible until that decision is already made. This pass rebuilds that layer and adds a test for it.

- **Every `description` rewritten to a four-part template** — job in the user's words → literal quoted trigger phrases → proper nouns → an explicit `Skip when:` pointing at the sibling skill. Previously twelve of them read as "Manage `<CLI nouns>` using the Cargo CLI", which matches a user already thinking in Cargo's object model rather than one stating a job. The template is documented in [`CONTRIBUTING.md`](CONTRIBUTING.md) and enforced by the routing evals.
- **Integration and provider names are now generated into descriptions**, not hand-maintained — [`.github/scripts/sync-trigger-slugs.ts`](.github/scripts/sync-trigger-slugs.ts) fills `cargo-gtm`'s `Providers:` list from `provider-playbooks/` and `cargo-connection`'s `Integrations:` list from a committed catalog snapshot ([`.github/data/integrations.json`](.github/data/integrations.json), 138 integrations / 50 credits-based). `--refresh` re-pulls from a logged-in CLI; `--check` gates CI.
- **Routing evals** — [`evals/routing.jsonl`](evals/routing.jsonl) (92 prompts) plus [`.github/scripts/routing-eval.ts`](.github/scripts/routing-eval.ts), wired into `skills-lint.yml`. Three tiers: structural (every description obeys the template and holds ≥5 terms unique to it), lexical (an offline ranker must put the expected skill first — gates CI), and an opt-in `--llm` tier that asks a real model to route from the descriptions alone. Deep-paraphrase cases are tagged `"tier": "hard"` and reported rather than gated, since a lexical proxy cannot judge them fairly.
- **Every skill is now bootstrappable on its own.** `skills add … --skill <one>` is a supported install path and the registry lists each skill separately, but thirteen skills' only install/login instructions were a relative link to `../cargo/references/prerequisites.md` — a file that does not exist in a single-skill install. Each `SKILL.md` gained a self-contained **Bootstrap** section (install → `login` → `whoami`), and the linter fails any skill missing one.
- **New capability skill: `cargo-segmentation`** (1.0.0) — the `segmentation` CLI domain, previously listed as uncovered while segments were load-bearing in most recipes. Covers building and sizing audiences before spending on them, the change/delta feed (`change list` → `change fetch --kinds`), and the flag traps verified against the live CLI (`segment download` takes `--model-uuid`, `change fetch` takes the *change* UUID plus `--kinds`, `updatedRecordsCount` stays 0 without `--tracking-column-slugs`).
- **Three new `cargo-gtm` recipes**: [`source-planning.md`](cargo-gtm/recipes/source-planning.md) (probe 2–3 candidate sources on 5–10 rows and cost them per *hit* before any fan-out), [`ads-audience-activation.md`](cargo-gtm/recipes/ads-audience-activation.md) (Google Ads Customer Match and LinkedIn Matched Audiences, with the never-pre-hash rule and match-rate diagnosis), and [`review-and-iterate.md`](cargo-gtm/recipes/review-and-iterate.md) (human review of judgment output, grouped corrections, permanent fixes, kept as an eval set).
- **`llms.txt` extended below skill granularity** — it now lists every recipe and provider playbook with a generated one-line summary, taking the index from 17 entries to ~80 job-named addressable URLs.
- **Router (`cargo`)**: added a *"These skills vs a workspace MCP server"* section (Cargo has no first-party MCP server — a workspace *builds* one with `ai mcp-server create` and serves it via `cargo-ai mcp`, so the routing rule is scale and reproducibility, not capability), added the `cargo-segmentation` entry, and cut ~80 lines of per-skill summaries that restated each skill's own `description`. Critical-rules content kept in full.
- **`cargo-workspace-management`** description now carries the feedback vocabulary ("report this bug to Cargo", "send feedback") — previously reachable only from inside the skill body, so the report channel never triggered.
- **Linter additions**: self-contained-bootstrap check, skill-count claims in prose validated against the tree, and `doctor` / `mcp` added to the known CLI domains.
- **The 100-credit free tier is now stated where an agent meets it** — README opening, router install section, [`prerequisites.md`](cargo/references/prerequisites.md), `cargo-quickstart` (the demo spends ~0.5 of the 100, so it reads as a look around rather than a purchase decision), `cargo-billing` (a *what 100 credits buys* table), and the generated `llms.txt` install block. [`cost-discipline.md`](cargo-gtm/references/cost-discipline.md) now requires receipts on a new account to be framed against the free tier — "12.4 spent, 87.6 of your 100 free credits left" is actionable where a bare balance is not. There is no purchase gate between install and first value, and nothing said so.
- **Repo metadata**: keyword-dense README opening ahead of the logo, [`CONTRIBUTING.md`](CONTRIBUTING.md), a job-shaped GitHub description, and twelve additional high-intent topics.

### `cargo-gtm` → 1.12.0 — priority provider stack goes 6 → 8 (`aiArk`, `apolloio`)

- **`aiArk` and `apolloio` promoted into the priority stack** ([`cargo-gtm/SKILL.md`](cargo-gtm/SKILL.md) §5). Both already had playbooks and reference-table rows, but sat in the long tail where the routing docs never led with them. They now sit in the §5 table between `cargo`/`waterfall` and `FullEnrich`/`theirStack` respectively, with a paragraph making the pick input-driven rather than preferential: **`aiArk` wins whenever a LinkedIn URL is in hand** (`enrichPerson` 0.1 → profile **+ verified email**, `findMobilePhone` 0.5, both billing 0 on a miss; `searchCompanies` 0.01/record is the cheapest search in the catalog), **`apolloio` is the 1-credit niche-coverage rung** promoted per-batch when a pilot shows Apollo hits where `cargo` (2) and `waterfall` (2) miss. Neither displaces `salesNavigator` for plain at-scale sourcing or `cargo` native for match-verified firmographics.
- **Recipe spine rewired** (§6): step 1 gains `aiArk.searchCompanies`/`searchPeople` for lookalike seeds and filters salesNavigator can't express; step 3 leads with `aiArk.enrichPerson` on URL-anchored rows (ahead of `linkedin.enrichProfile` 0.25, which returns no email) and ends on `apolloio` for the residue; step 5 (`FullEnrich.findEmail`) now explicitly runs **only on rows step 3 left without an email** — the cost trap this promotion introduces. Added a phone note: `aiArk.findMobilePhone` (0.5) is the first rung before the 3–7 tier, with §3's guarded-lever rule still applying.
- **"Already holding identifiers" callout rewritten** to lead with `aiArk.enrichPerson` and `aiArk.reverseLookup` (0.05, email/phone → profile), keeping `linkedin` as the no-email-needed branch.
- **Reference tables reconciled** so nothing calls a priority provider an alternative: [`stage-action-map.md`](cargo-gtm/references/stage-action-map.md) marks the six aiArk/apolloio rows `✅`, adds the missing `apolloio.enrichPerson` (1, **3** with `revealPhoneNumber`) rows to Enrich — Person and Find phone, and carries a "check step 3 before paying here" note above the Find email table; [`alternatives.md`](cargo-gtm/references/alternatives.md) splits person-enrichment and phone into *URL-in-hand* vs *name+company* goals with the aiArk/apolloio actions in the **Priority** column.
- **Guides and recipes follow the spine**: [`enriching-and-researching.md`](cargo-gtm/guides/enriching-and-researching.md) (default chains, waterfall order, coalesce table), [`finding-companies-and-contacts.md`](cargo-gtm/guides/finding-companies-and-contacts.md) (decision tree + provider table), [`prospecting.md`](cargo-gtm/recipes/prospecting.md), [`build-tam.md`](cargo-gtm/recipes/build-tam.md) (a 0.01-credit budget-first sourcing row — ~50 credits for 5,000 companies vs ~250), [`portfolio-prospecting.md`](cargo-gtm/recipes/portfolio-prospecting.md), and [`agents/execution-plan-creator.md`](cargo-gtm/agents/execution-plan-creator.md).
- **Playbook lead paragraphs corrected** where they now contradicted stack membership: `aiArk` and `apolloio` (both said they were outside the stack), `prospeo` (was "cheapest phone finder in the priority stack" — now the cheapest *landline/DID* one, behind aiArk's mobile rung), `rocketreach` (now explicitly outside the stack, reached only after Apollo misses), `oceanio` (lookalikes now route to `aiArk` at 0.01 first; oceanio keeps the technographic / cross-filtered angle).
- **`prospecting.md`'s connectivity preflight deliberately unchanged** — `aiArk` and `apolloio` credits actions run on cargo's managed connection, so an empty `connector list` doesn't mean unavailable; added a comment saying so, and noting that apolloio's other nine actions *do* need your own Apollo API key.

### `cargo` → 1.18.0 (router)

- Priority-stack recap under `cargo-gtm` updated to the 8 providers, with the URL-in-hand callout leading on `aiArk.enrichPerson` (0.1, profile + verified email) instead of `linkedin.enrichProfile` (0.25). [`references/glossary.md`](cargo/references/glossary.md)'s **priority stack** entry updated to match.

### Repository — brand domain is `getcargo.ai`

- **`owner.url` / `author.url` → `https://getcargo.ai`** in `.claude-plugin/marketplace.json`, `.cursor-plugin/marketplace.json` and the root `plugin.json`. These three were the only places still pointing the *brand* link at `getcargo.io`; `README.md` already used `getcargo.ai`, as does `docs.getcargo.ai`.
- **`app.getcargo.io` and `api.getcargo.io` deliberately left alone.** `app.getcargo.ai` and `api.getcargo.ai` do not resolve (`Could not resolve host`), while `app.getcargo.io` serves 200 and `api.getcargo.io` is the live API host the CLI targets. Rewriting those would turn every UI link the skills surface into a dead link and break the `curl https://api.getcargo.io/install.sh` bootstrap.

### Repository — marketplace listing prerequisites

- **`LICENSE` (MIT)** — the Cursor marketplace requires every listed plugin to be open source, and a public repo with no license file is legally all-rights-reserved. This unblocks review.
- **`assets/logo.svg`** — the official Cargo mark on brand black (`#111111`), sized as a 256×256 square marketplace icon. Referenced from `.cursor-plugin/plugin.json` via the `logo` field, per Cursor's "logo committed to the repo and referenced by relative path" checklist item.
- **`displayName: "Cargo"`** on both Claude manifests (`plugin.json` and the `marketplace.json` entry) — renders "Cargo" in the `/plugin` picker instead of the bare `cargo` slug, disambiguating from Rust's build tool without touching the slug. Requires Claude Code ≥ v2.1.143 (the README already requires ≥ v2.1.154). Deliberately **not** added to `.cursor-plugin/plugin.json` (Cursor's manifest has no such field) or the root `plugin.json` (Agent Plugins is a closed schema — `additionalProperties: false`); `.codex-plugin` and `.agents` already carry it as `interface.displayName`.
- **Root `plugin.json`** — an [Agent Plugins 1.0.0](https://agent-plugins.org/specification) portable manifest (`$schema` + `name` required; closed ten-field schema). Cursor's checklist requires Agent Plugins to conform to the published schemas. Note that the spec discovers skills from a `skills/` directory, which this repo does not use — see the PR for why that move is deferred.

### New skill — `cargo-observability` → 1.0.0

- **New capability skill for the `observability` CLI domain** (`cargo-ai observability alert …` / `event …`), covering the alerts feature just shipped in the backend/api. An alert is a scheduled threshold check: it measures a **scope** (`spans` / `runs` / `records` / `orchestrationQuery` / `storageQuery` / `model`), compares it to a **threshold** (`metric` + `gte`/`lte` + `value`), and on breach fires **actions** (the shared orchestration `Action[]`) each as its own run, recording an **event**.
- [`cargo-observability/SKILL.md`](cargo-observability/SKILL.md) documents every command (`alert list/get/create/update/remove/preview`, `event list`), the "**preview before create**" discipline, the scope/threshold/action model, `observability:read`/`observability:write` permissions, and cost discipline (actions fire as billable runs; a scheduled alert re-bills on every breach).
- [`references/scopes-and-thresholds.md`](cargo-observability/references/scopes-and-thresholds.md) — the full scope↔threshold compatibility matrix, every scope filter field, per-metric meanings and units (telemetry `errorRate`/`duration`/`credits`/`count`; `query`; model `recordsCount`/`recordsShare`/`freshness`/`syncDuration`), and the empty-window-vs-real-zero rule.
- [`references/alert-lifecycle.md`](cargo-observability/references/alert-lifecycle.md) — cron windows + ClickHouse indexing lag, the **at-most-once** firing guarantee (a sustained breach re-fires per tick, never on the same rows twice), the dead-man's-switch rule, and the full `{{alert.*}}`/`{{event.*}}` templating context.
- [`references/examples/recipes.md`](cargo-observability/references/examples/recipes.md) — seven copy-paste recipes: error-rate pager, credit-budget guard, p95 latency, dead-man's switch (`count lte 0`), model freshness, empty-model, and custom SQL-query alerts.

### `cargo` → 1.17.0 (router)

- Routes the new `cargo-observability` skill: capability-skills table row, a full recap under "Skill details", a dependency rule (proactive counterpart to `cargo-diagnostics`), and a box in the relationship diagram. Skill counts updated (15 → 16 skills; twelve → thirteen capability skills), and `defineAlert` added to the `cargo-cdk` builder list. Plugin manifests (`.claude-plugin` / `.codex-plugin` / `.cursor-plugin`) bumped to 1.17.0 to mirror the router, and the linter's `SKILL_DIRS` gains `cargo-observability`.

### `cargo-cdk` → 1.2.0

- **Documents the `defineAlert` builder** (the declarative front for the observability domain). [`references/resources.md`](cargo-project/references/resources.md) gains a Builders-table row and a "Notes on specific fields" entry: the scope↔threshold matched pair (TS narrows the metric menu by `scope.kind`), scope wiring by handle (`workflow`/`connector`/`tool`/`agent`/`model`), the `{ ref, config }` action wrapper with the typed `alertConnectorAction`/`alertToolAction` helpers and `{{event.*}}`/`{{alert.*}}` templating, and the slugless-identity note (state uuid, like a play).
- [`guides/authoring-resources.md`](cargo-project/guides/authoring-resources.md) gains an Observability example wiring an alert to a `definePlay` handle with an agent action. [`SKILL.md`](cargo-project/SKILL.md) §6: `alert` added to the slugless "commit `cargo.state.json`" resources, and a new critical rule that a `defineAlert` whose actions call paid nodes re-bills on every breach (preview the threshold; prefer cheap notification actions). Cross-links to [`cargo-observability`](cargo-observability/SKILL.md) for the scope/threshold matrix and firing semantics.

### Batch sample gate (cross-skill)

- **Never enroll a full batch on the first attempt.** `batch create` / `action execute-batch` fan out across every record in the source, so a config mistake and the full bill arrive together. Every surface that can launch one now requires the same three steps: count the pool for free (`segment get` → `recordsCount`, a storage `count()`, `wc -l`), run a **10–20 record sample** through the exact workflow and config, then ask the user to approve the full enrollment with **both** the record count and the credit estimate in the question. Approval of the sample is explicitly not approval of the full run.
- Applied in [`cargo-orchestration/SKILL.md`](cargo-orchestration/SKILL.md) (new "The sample gate" section with per-data-kind sampling mechanics — `kind: "filter"` + `limit`, `recordIds`, sliced `records`, truncated CSV — plus the note that `kind: "segment"`/`"change"` have no limit and can't be sampled directly), [`cargo-gtm/references/cost-discipline.md`](cargo-gtm/references/cost-discipline.md) §1 (pilot → **sample**: 1–3 rows proves a config, 10–20 records proves a hit-rate), [`cargo/references/interaction.md`](cargo/references/interaction.md) §1, [`cargo/references/gotchas.md`](cargo/references/gotchas.md), and [`cargo-cdk/SKILL.md`](cargo-project/SKILL.md) §6 (a deployed play's first batch, and the per-run re-bill of a scheduled one).
- Aligned the downstream surfaces that quoted the old 1–3 row pilot: the execution-plan agent (both the role spec and the plugin mirror), `recipes/build-tam.md`, and `recipes/save-as-play.md` (play sample raised from 1 record to 10–20, with the reminder that a scheduled play's estimate is per-run).

### `cargo-orchestration` → 1.6.1

- **Fixed the play-triggering recipe, which could never work.** Every example told the agent to take `segmentUuid` from `play list` and pass it to `batch create --data '{"kind":"segment",...}'`. That UUID is the play's internally generated segment, whose record count is never populated, so the batch is always rejected — as `segmentLinkedToPlay`, or as a misleading `noRecords` on older backends that sends you off debugging a filter that was never the problem. Switched every play example to `{"kind":"filter","modelUuid":"<play.modelUuid>","filter":{"conjonction":"and","groups":[]}}`, which queries the model directly and enrols every row by default. Touches `SKILL.md` (quick reference, both compatibility blocks, "Create a batch"), `references/examples/plays.md`, `references/examples/templates.md`, and `references/polling.md`.
- Documented that `{"kind":"segment"}` is for **standalone** segments from `segmentation segment list` only — the kind itself is not broken, only the instruction to feed it a play's generated segment.

### `cargo-orchestration` → 1.6.0

- New **"The sample gate"** section under "Create a batch": count-first commands, how to build a 10–20 record sample for each data kind, the confirmation format carrying record count + credit estimate, and when the gate may be skipped (free *and* small, or scope already approved this session). Callouts added to the decision flowchart and to `action execute-batch`.

### `cargo` → 1.17.1 (router)

- New **"Triggering a play"** row in [`references/gotchas.md`](cargo/references/gotchas.md) covering the `play.segmentUuid` trap above.
- `references/glossary.md` (`segmentUuid`) and `references/uuid-flow.md` now distinguish standalone segments from a play's generated one, and list `play list` as a source of `modelUuid`.

### `cargo` → 1.16.0 (router)

- Router recap for `cargo-orchestration` gains the batch sample rule; new gotcha row ("Never enroll a full batch first"); [`references/interaction.md`](cargo/references/interaction.md) §1 gains a standing batch gate that holds even when a batch arrives through `cargo-orchestration` or `cargo-cdk` with no GTM framing.

### `cargo-cdk` → 1.1.0

- New critical rule: a `definePlay`/`defineTool` graph with paid nodes gets a 10–20 record sample run (or `batch create --file` test-run) before full enrollment or before a schedule is enabled — a scheduled play re-bills every node on every run.

### `cargo-gtm` → 1.9.0

- **Cost gate is now sample-first for batches** — §1 of [`references/cost-discipline.md`](cargo-gtm/references/cost-discipline.md) renamed pilot → sample and split by shape (1–3 rows for one action's config, 10–20 records before any batch), and the approval message must state the record count alongside the credit estimate. See the cross-skill entry above.
- **New `aiArk` (AI Ark) provider playbook.** Added [`provider-playbooks/aiArk.md`](cargo-gtm/provider-playbooks/aiArk.md) for the newly released AI Ark integration (slug `aiArk`, category `enrichment`). All six actions are credits-based and run on cargo's managed connection: `enrichPerson` (0.1 — full profile **+ verified email** from a LinkedIn URL, bills 0 on no-email), `reverseLookup` (0.05 — email/phone → profile), `analyzePersonality` (0.05 — OCEAN/DISC + selling guidance, catalog-unique), `findMobilePhone` (0.5 — the cheapest phone rung), `searchPeople` (0.05/record), and `searchCompanies` (0.01/record with lookalike-domain seeds — cheapest company search in the catalog). Documents the nested filter-group shape (`peopleInfo`/`jobRole`/`industry`/`employeeSize`/… with `_or`/`_not` keys and autocomplete-backed enums) and the per-record billing cap.
- **Wired AI Ark into the routing surfaces:** SKILL.md §11 provider list (Sourcing & company-data specialists), `references/stage-action-map.md` (new cheapest rungs for company search, person enrich, and phone), `references/alternatives.md` (person-enrich / phone / account-search swaps), and `references/credits-cost-table.md` (six new rows). Catalog action count 141 → 145.

### `cargo-connection` → 1.2.0

- New **"Reading an action's input schema — and where the inputs go"** section: an action's inputs live at `actions.<slug>.config.schema`; for top-level `action execute`/`execute-batch` the values go in `--data`, **not** the action `config` (documents the `A top-level action does not use action.config` error); and identity-driven actions (`connectProfile`, `visitProfile`, `extractEventAttendees`) need `identityIds` from the `listIdentityIds` autocomplete (a `must match format "uuid"` error means it's missing).

### `cargo-gtm` → 1.8.0

- **Surface the "already have identifiers" path.** The priority stack is sourcing-first, which hid the cheapest URL-anchored enrich. Added a callout after the provider table and a `linkedin.enrichProfile`-first branch to the ENRICH step of the recipe spine: LinkedIn URL → `linkedin.enrichProfile`/`enrichCompany` (0.25), event URL → `linkedin.extractEventAttendees`, email → `leadMagic`/`contactOut` — before the pricier `waterfall.enrichContact` (which keys on email or name+company, not a URL).
- **Removed the `proxycurl` provider playbook.** The Proxycurl API has been sunset (live calls return `API_SUNSET`); dropped the playbook, its `credits-cost-table` rows, and its `skill-metadata` entry. Use `linkedin.enrichProfile`/`enrichCompany` (0.25, URL-anchored) or `peopleDataLabs` instead.

### `cargo` → 1.15.0 (router)

- Priority-provider-stack line now points agents holding LinkedIn/event URLs straight to `linkedin` (cheapest URL-anchored enrich) rather than the sourcing-first stack — the miss that prompted these edits.
- Catalog action count updated 141 → 145 (the six new `aiArk` credits-based actions; proxycurl's two were already dropped).

### `cargo-gtm` → 1.6.1

- Import recipe step 5 now points at schema-as-JSON exports as the mapping input for rebuilding source-tool logic, citing [ClayMate Lite](https://github.com/GTM-Base/claymate-lite) for Clay tables (third-party MIT extension, with a review-before-loading caution). Explicit exception to the no-competitor-names convention, approved 2026-07-10.

### `cargo-gtm` → 1.7.0

- **Provider playbooks: 20 → 43 — every credits-based provider covered.** Twenty-three more playbooks grounded in `connection integration get`: the LLM tier (`anthropic`, `openAi`, `gemini`, `perplexity` — per-model cost tiers and bulk-vs-judgment routing), verification/contact long tail (`bouncer`, `neverBounce`, `dropcontact`, `enrichley`, `enrowio`, `reverseContact`, `rocketreach`, `forager`, `cleon1`, `mixrank`, `kitt`), enrichment (`companyEnrich`, `enrichCrm`, `societeInfo`, `snitcher`), and sourcing/signal (`piloterr`, `g2`, `theSwarm`, `linkup`). The §11 read-first gate now covers the whole credits catalog; the "no playbook → alternatives.md" fallback remains only for own-key integrations.
- **Fixed by the grounding pass:** model ids not in the anthropic connector enum (`claude-haiku-4-5` → `claude-3-5-haiku-latest`, `claude-sonnet-5` → `claude-sonnet-4-6` across `outreach-activation`, the prompt library, and `writing-outreach`); `temperature` mis-nested in `instruct` config examples (belongs in `advancedSettings` with `maxTokens`); stale LLM costs (the 0.006 tier is `gpt-5-nano`, not `gpt-4o-mini`; `gpt-4o` is 0.5, not 0.03; anthropic Sonnet is 0.2, not 2; costs are per 1k-token package). Prompt-library sampling guidance now defers to the anthropic playbook for per-model rules.

### `cargo` → 1.14.0 (plugin bundle)

- **Native subagents (Claude Code plugin).** New root [`agents/`](agents/): `cargo-execution-planner` (costed stage-by-stage GTM plans, pilot-first, budget-reconciled — read-only) and `cargo-list-builder` (parallel sourcing fan-out; executes only the exact pre-approved action per slice, returns rows to a file). Both `model: haiku`, canonical role specs stay in `cargo-gtm/agents/` so every channel keeps them.
- **Opt-in statusline.** New [`hooks/cargo-statusline.mjs`](hooks/cargo-statusline.mjs) — `<model> | ⬢ cargo <workspace> · <credits> credits · CLI <pin-state>`. Render path never touches the network (cache + detached refresh, every failure degrades to showing less); statuslines are user-level config so the README documents the one-line `settings.json` wiring. `cargo-gtm` → 1.5.0 (list-builder agent + §2 fan-out routing).

### Repository-wide (WS3)

- **Machine-readable skill metadata.** Every skill now ships a generated `skill-metadata.json` — a typed catalog of its documents (`entrypoint`/`recipe`/`guide`/`reference`/`provider-playbook`/`prompt-library`/`agent`/`script`/`fixture`, with titles and per-playbook providers) plus a deterministic content hash for drift detection. Generated by the new [`.github/scripts/skills-metadata.mjs`](.github/scripts/skills-metadata.mjs) (`--write` to regenerate); `skills-lint.mjs` imports the checker, so stale or hand-edited metadata fails the existing lint gate — the catalog can't silently drift from the tree.

### `cargo-gtm` → 1.6.0

- **Import recipe.** New [`recipes/import-gtm-data.md`](cargo-gtm/recipes/import-gtm-data.md) — bring GTM data from any external tool into Cargo: CSV-first export, column mapping with a `source_tool_id` idempotency key, batch load, the free QA-script audit on arrival, selective rebuild of recurring logic as plays (stage-action-map + prompt-library reuse), and a 10-row pilot-gated parity check before any rebuilt play goes live. Deliberately tool-agnostic: no per-tool extractors or name mappings.

### `cargo-gtm` → 1.4.0

- **Prompt library.** New [`references/prompt-library/`](cargo-gtm/references/prompt-library/) — ~40 named, parameterized LLM prompts across six sharded files (personalization, lead-scoring, company-research, qualification, signal-analysis, data-extraction) with a grep-first `index.md`. Every entry carries a variables list, model guidance (haiku vs sonnet), and an explicit output contract so downstream nodes can parse. Router §12 instructs: search the index before authoring any prompt from scratch; load only the shard you need.

### `cargo-gtm` → 1.3.0

- **Provider playbooks: 6 → 20.** Fourteen new per-provider deep dives grounded in `connection integration get` output: sourcing/company-data (`linkedin`, `proxycurl`, `apolloio`, `oceanio`, `datagma`), email/contact specialists (`hunter`, `prospeo`, `icypeas`, `findyMail`, `leadMagic`, `contactOut`, `zeroBounce`), research/scraping (`firecrawl`, `serper`). Each carries the action table with credit costs, real config-shape examples, input quirks, cost traps, and its place in the recipe spine.
- **Read-first gate.** Router §11 now opens with a hard stop: no paid action against a covered provider until its playbook is open — one playbook read is cheaper than one failed paid call. Linter gains the matching drift guard: every playbook on disk must be catalogued in `cargo-gtm/SKILL.md`.
- **Fixed:** `recipes/linkedin-url-lookup.md` documented `findProfileUrl` inputs as `firstName`/`lastName`/`companyName`/`companyDomain` — the live schema takes `fullName` (required) + `companyName` only. Caught while grounding the playbooks in `connection integration get`; known-stale rows in `credits-cost-table.md`/`stage-action-map.md` (`prospeo.verifyEmail` no longer exists; `serper.*` now 0.05, not 1) are flagged for the next table regeneration.

### `cargo-gtm` → 1.2.0

- **Executable QA layer.** New [`cargo-gtm/scripts/`](cargo-gtm/scripts/) — four deterministic, fixture-tested TypeScript scripts (Node ≥ 22.18 native type-stripping, zero deps in file mode) that replace in-context row checking: `validate-emails.ts` (free syntax/risk/duplicate cull before paid `verifyEmail`), `select-current-role.ts` (current role from an experiences array; catches job changers), `validate-linkedin-names.ts` (name↔profile match; catches same-name decoys), and `contact-accuracy-audit.ts` (final per-row `SEND/VERIFY/REVIEW/REMOVE` stamp). Each supports `--input` files — CSV, JSON array, or raw `execute-batch` output (`{"results": [...]}` unwraps automatically) — or **API mode** (`--workflow-uuid`, fetching outputs via `@cargo-ai/api` with the CLI's stored login), plus a `--fixtures` self-test; `validate-emails.ts` and `contact-accuracy-audit.ts` also take `--json` to emit rows for `jq` chaining, and duplicates are `recommendation: skip` so they never reach paid verification. The recipes' verify chains build the paid batch from the culled output, merge statuses back onto **all** rows before the audit (never pre-filter to `valid`), and hand only `audit_action == "SEND"` rows downstream. Doctrine in [`references/contact-accuracy.md`](cargo-gtm/references/contact-accuracy.md): *run the script, don't re-derive its logic in-context*. Wired into the router (new §8, spine step 8) and the `prospecting` / `outreach-activation` recipes' verify steps.
- **CI fixture gate.** `skills-lint.yml` gains a `qa-script-fixtures` job (Node 22) running every `cargo-gtm/scripts/*.ts --fixtures` on push/PR — `validate-linkedin-names.ts` enforces precision ≥ 0.95 / recall ≥ 0.85; the others require exact-match on every case.

### Repository-wide

- **ClawHub publish loop caught up.** `clawhub-publish.yml` was missing three shipped skills — `cargo-quickstart`, `cargo-content`, and `cargo-hosting` were lint-covered but never published. All fifteen skills (including the new `cargo-diagnostics`) are now in the publish loop.
- **Stale counts fixed.** `AGENTS.md` still described "ten skills (one outcome + nine capability)"; the router frontmatter said thirteen and its body said 13 while `README.md` said fourteen. All three now use the same framing: fifteen skills = router + onboarding + outcome + twelve capability. `README.md`'s ClawHub prose also said `--owner getcargohq`; the workflow publishes under `cargo-ai`.
- **Interaction conventions.** New shared reference [`cargo/references/interaction.md`](cargo/references/interaction.md): the plan gate (design approval before building a node graph or deploying, complementing the cost gate's spend approval), real choices presented with a recommended default (never pick silently between providers/actions), and presenting defaults (narrate, summarize instead of dumping raw JSON, conclusion first, always surface the `app.getcargo.io` URL). Linked from the router, `cargo-gtm`, `cargo-orchestration`, and the new diagnostics runbooks.
- Note: `cargo` 1.7.0 shipped without a changelog entry (terminal-experience quick wins — quickstart routing, cost discipline, save-as-play, anti-drift); recorded here for the version trail.

- **Claude Code plugin channel.** The repo now doubles as a Claude Code plugin marketplace: [`.claude-plugin/marketplace.json`](.claude-plugin/marketplace.json) + [`.claude-plugin/plugin.json`](.claude-plugin/plugin.json) (repo root as the skills scan root — no restructuring; plugin version mirrors the router's, linter-enforced). Install with `/plugin marketplace add getcargohq/cargo-skills` → `/plugin install cargo@cargo` (Claude Code ≥ v2.1.154). README documents the **pick-one-channel** rule: plugin and `skills add` both register the skills, so use one.
- **Prompt-free safe CLI calls.** New [`hooks/approve-cli.sh`](hooks/approve-cli.sh) — an allow-only `PreToolUse` hook (wired by the plugin) that auto-approves `cargo-ai` / `npx @cargo-ai/cli` calls, including pipelines through read-only helpers, after a quote-aware structural pass that rejects chaining/redirection/substitution/env-assignment. Credentials (`login`/`logout`), token minting (`workspaceManagement token`), report egress (`workspaceManagement report`), `cdk deploy`/`destroy`, and any `remove`/`delete` never auto-approve. Allow-only: it can skip a prompt, never override a deny rule.

- **CLI version pinning.** New [`cargo/cli-version`](cargo/cli-version) — a single-line semver pin, the source of truth for which `@cargo-ai/cli` the skills were written against. It lives *inside* the router skill so it ships with `skills add` and the ClawHub bundle, letting session hooks read it locally (`~/.claude/skills/cargo/cli-version`) with zero extra network calls. Consumers (SessionStart hook, install.sh, the refresh snippets in these docs) install `@cargo-ai/cli@$(cat …cli-version || echo latest)` — the pin is a coherence optimization, never a gate: unreadable pin → `latest`. The CLI release pipeline PRs pin bumps to this repo; merging is the deliberate skills+CLI promotion. Linter now asserts the pin exists and is bare semver, and that every skill's `openclaw` install block stays `@cargo-ai/cli@latest` (frontmatter pinning would cost 14 bumps per CLI release; the session hook converges to the pin right after bootstrap).

- **Codex + Cursor plugin targets.** One plugin source now fans out to three coding agents: new [`.agents/plugins/marketplace.json`](.agents/plugins/marketplace.json) (Codex marketplace) and [`.cursor-plugin/marketplace.json`](.cursor-plugin/marketplace.json), with [`.codex-plugin/plugin.json`](.codex-plugin/plugin.json) / [`.cursor-plugin/plugin.json`](.cursor-plugin/plugin.json) manifests kept in version lockstep with the router (linter-enforced across all three). The approval hook is wired per target — `PreToolUse` (Claude Code) via plugin.json, `PermissionRequest` (Codex) via [`hooks/codex-hooks.json`](hooks/codex-hooks.json), `beforeShellExecution` (Cursor) via [`hooks/cursor-hooks.json`](hooks/cursor-hooks.json) — reusing `approve-cli.sh`'s existing per-agent verdict dispatch.
- **Plugin-bundled session-lifecycle hooks (Claude Code).** New `hooks/session-start.sh`, `hooks/session-checkpoint.sh`, `hooks/session-end.sh` wired into the Claude plugin's `SessionStart`/`Stop`/`SessionEnd`, so plugin-channel users get pinned-CLI refresh and session logging without the installer. Each script defers (`exit 0`) when the installer's counterpart exists at `~/.claude/hooks/`, so installer + plugin never double-register a session; the plugin's `session-start` reads the pin from the plugin root and deliberately does **not** run `skills add` (the plugin owns the skills — a parallel `skills add` would duplicate them).

- **Plugin self-update.** The plugin's `session-start.sh` now also refreshes the plugin itself (`claude plugin marketplace update cargo` + `claude plugin update cargo@cargo`, detached so session start is never blocked; takes effect next session) — the plugin channel's equivalent of the installer's `skills add` refresh, with zero duplication by construction. Paired with the installer refactor (`install.sh` now installs the **plugin** on Claude Code instead of scaffolding standalone hooks, migrates legacy scaffolding away, and keeps `skills add` only as the no-plugin fallback), the plugin is the single source of truth for everything agent-facing; README's Claude Code section documents the new flow.
- **Agent-portable docs.** The pinned-install command in `cargo/SKILL.md` (session job 1) and `references/prerequisites.md` no longer hardcodes `~/.claude/skills/…` — the pin is read from the skill directory the agent loaded, whatever the agent (the hardcoded path silently degraded Codex/Cursor to `@latest`). Session-row examples in the manual path are agent-neutral ("Agent session"), job 1 now says to skip `skills add` when the skills came from a plugin, and the permission-prompts note covers all three agents' hook events.

- **Lifecycle scripts are single-sourced (dual-mode).** The three session-lifecycle scripts under `hooks/` are now the ONLY copies — the installer's fallback channel downloads them instead of embedding its own heredocs (which had already begun to drift). Each script auto-detects its channel from its location: a copy at `~/.claude/hooks/` runs in **standalone** mode (refreshes the skills bundle, reads the pin from the `skills add` install, no plugin self-update), any other location runs in **plugin** mode (pin from the plugin root, plugin self-update, no `skills add`); an explicit `plugin|standalone` first argument overrides. The plugin copy still defers when a standalone copy exists, so exactly one lifecycle ever runs. Log lines carry the mode (`session-end(standalone): …`) for diagnosability.

### `cargo` → 1.13.0

- Version bump carrying the dual-mode lifecycle scripts into the plugin bundle (no doc changes).

### `cargo` → 1.12.0

- Session job 1 and `references/prerequisites.md` made agent-portable (bundle-local pin path, neutral session titles, per-agent permission-hook events); the three-jobs callout now names the plugin's bundled hooks as the first automation source.

### `cargo` → 1.11.0

- Installation section now points at the agent-plugin channel (Claude Code, Codex, Cursor) with the pick-one-channel rule.

### `cargo` → 1.10.0

- Session job 1 reordered: `skills add` first, then `npm install -g "@cargo-ai/cli@$(cat ~/.claude/skills/cargo/cli-version …)"` — plus a "why the pin" note and how to move it. `references/prerequisites.md` install section now uses the pinned form.

### `cargo` → 1.9.0

- New "Permission prompts (Claude Code)" section in `references/prerequisites.md`: what auto-approves, the four categories that always prompt and why, and the rule that prompts are not to be dodged.

### `cargo` → 1.8.0

- **Register the `cargo-diagnostics` skill.** Counts bumped to 15 skills / twelve capability, capability-table row, full recap, and a dependency-rule bullet (when a run fails or "succeeds but looks wrong", load diagnostics). Frontmatter description updated to the fifteen-skill framing, now counting the router itself.
- **Interaction conventions registered.** New `references/interaction.md` + a pointer next to the glossary line.

### `cargo-diagnostics` → 1.0.0 (new)

- **New capability skill: after-the-fact forensics** over runs, batches, and credit spend — the interpretation layer on top of `run get`, `orchestration query execute`, and `billing usage get-metrics`. `SKILL.md` routes by symptom (one run vs many runs vs cost) across three runbooks:
  - `references/run-trace.md` — explain one run end-to-end: `executions[]` path, `runContext` as source of truth, branch routing via `nodeChildIndex`, per-node credits/timing, symptom table, and a conclusion-first presentation format.
  - `references/batch-error-sweep.md` — size the problem, find where failures concentrate (per-node spans SQL), distinguish concentrated defects from rate-limit spread and provider coverage, pick exemplar runs for the trace, and decide fix vs re-run vs report.
  - `references/play-optimize-credits.md` — attribute spend workflow → node → provider (SQL + billing metrics, billing wins on disagreement), quantify credits wasted on errored runs, then apply levers cheapest-first (filter earlier, provider swap, model/`maxSteps`, stop-early, waterfall reshape, phone off by default), proving savings through the pilot gate.
- Runbooks link the existing surfaces (`cargo-orchestration` queries/troubleshooting, `cargo-billing` cost levers, `cargo-gtm` cost discipline/credits table/alternatives/waterfall strategy) instead of duplicating them.
- CI wired: added to `skills-lint.mjs` `SKILL_DIRS` and the `clawhub-publish.yml` publish loop; routed from the `cargo` router (linter-enforced).

### `cargo-gtm` → 1.1.1

- Hand-off pointer to `cargo-diagnostics` when a run/batch misbehaves (sweep before re-running anything paid), and a pointer to the new shared interaction conventions.

### `cargo-orchestration` → 1.5.1

- References callout pointing at `cargo-diagnostics` for the ordered forensic runbooks built on `run get` / orchestration SQL.

### `cargo-billing` → 1.0.2

- Cost-levers table now points at the diagnostics attribution runbook (`play-optimize-credits.md`) for finding which node/provider dominates spend before picking a lever.

- **Session lifecycle moved to the installer.** The Claude Code `SessionStart`/`SessionEnd` hooks that keep `@cargo-ai/cli` + the skills bundle current and log each session to `workspace_management.sessions` are now scaffolded by the Cargo bootstrap installer (`curl -fsSL https://api.getcargo.io/install.sh | sh`, interactive prompt, opt out with `CARGO_INSTALL_HOOKS=0`). Removed the hand-rolled hook-scaffolding recipes from `cargo/SKILL.md`, `README.md`, and `cargo-workspace-management/references/examples/sessions.md`; those docs now point at the installer. The agent's three-session-jobs guidance stays as the manual fallback, and reporting (job 2) is unchanged — it can't be automated.
- **Per-turn session checkpoint hook.** Documented the new `Stop` hook the installer scaffolds alongside `SessionStart`/`SessionEnd`: it checkpoints the session row at the end of each assistant turn (latest user request + timestamp, derived with `jq`, **no** LLM call, no `--finished`, throttled via `CARGO_CHECKPOINT_INTERVAL`, default 45s), so a session that never reaches `SessionEnd` no longer stays stuck on `"Session in progress."`. The `SessionEnd` hook now also resolves the `claude` binary from Node/version-manager bin dirs and logs to `$CARGO_SESSION_LOG` (default `~/.claude/cargo-session.log`) so a placeholder summary is diagnosable. Updated `cargo/SKILL.md`, `README.md`, `cargo-workspace-management/SKILL.md`, and `sessions.md`; also corrected the opt-out env var to `CARGO_INSTALL_HOOKS=0` (was mis-documented as `CARGO_INSTALL_NO_HOOKS=1`).
- **Shared prerequisites reference.** Extracted the duplicated install / login / output-conventions block from every capability skill into [`cargo/references/prerequisites.md`](cargo/references/prerequisites.md). Each capability skill now links to it instead of redefining ~16 lines of boilerplate. No behavior change for agents — the canonical setup is the same — but a single place to keep it correct.
- **CHANGELOG.** This file. Per-skill version bumps are now recorded here so consumers can see what changed between two pinned versions.
- **CI skill-lint.** Added [`.github/workflows/skills-lint.yml`](.github/workflows/skills-lint.yml) and [`.github/scripts/skills-lint.mjs`](.github/scripts/skills-lint.mjs). Runs on every push and PR; validates SKILL.md frontmatter shape, JSON snippets inside fenced code blocks, internal markdown links, and that bash examples reference real `cargo-ai` domains. Catches drift before it reaches users.
- **Skill-lint domain list refreshed.** Added the CLI domains that shipped since the lint was written — `content`, `expression`, `hosting`, `revenue-organization`, `system-of-record`, `user-management`, plus `init`/`version` — so valid examples no longer warn.
- **New capability skill: `cargo-content`.** The `content` CLI domain (files + libraries) is now its own skill rather than living inside `cargo-ai`, matching the repo's one-skill-per-CLI-domain convention. File/library command docs, the `examples/files.md` walkthrough, response shapes, and troubleshooting moved into `cargo-content/`; `cargo-ai` keeps the attach-to-agent wiring and cross-links to `cargo-content`.
- **New capability skill: `cargo-hosting`.** The `hosting` CLI domain (apps, workers, deployments) graduates from the router's "CLI domains without a dedicated skill yet" table into its own capability skill. `SKILL.md` documents the `init → create → deploy → promote` lifecycle for Vite SPA apps (served on `*.cargo.app`) and edge workers, with `examples/{apps,workers,deployments}.md`, `response-shapes.md`, and `troubleshooting.md`. The router (`cargo`) and `README.md` register it: skill counts bumped (router 10→11 skills, README 11→12), capability-table row + recap added, and `hosting` removed from the no-skill-yet table.
- **New capability skill: `cargo-cdk` (declarative).** The `cdk` CLI domain — the Cargo CDK (`@cargo-ai/cdk`), a code-first IaC framework — gets its own skill, authored outcome-style with a Level 2/2.5/3 hierarchy because it spans every resource type. `SKILL.md` sets the declarative-vs-imperative decision model and the `init → types → plan → deploy → destroy` lifecycle; `guides/{authoring-resources,deploy-and-state,typed-config}.md` (L2), `recipes/{scaffold-a-workspace,add-connector-and-model,build-an-agent,migrate-existing-workspace,deploy-from-ci}.md` (L2.5), and `references/{resources,commands,troubleshooting}.md` + `references/examples/full-workspace.md`. The router (`cargo`) and `README.md` register it: skill counts bumped (router 11→12 skills, README 12→13), a "Declarative (CDK) vs imperative (CLI)" decision block + capability-table row + recap + a cross-cutting box in the dependency diagram. CI wired: `cargo-cdk` added to `skills-lint.mjs` `SKILL_DIRS` and the `clawhub-publish.yml` publish loop, and `cdk` added to the lint's `KNOWN_CLI_DOMAINS`.

### `cargo-hosting` → 1.0.0

- Initial release. Covers `hosting app`, `hosting worker`, and `hosting deployment` (CLI 1.0.22): scaffolding from templates, creating app/worker slots, building+uploading deployments, and promoting to the live URL.
- `references/response-shapes.md` pins the real `App` / `Worker` / `Deployment` shapes (incl. the `kind` app/worker discriminant, `promotedDeployment`, and `chargedUntil`) and the deployment `status` enum (`pending`/`building`/`success`/`error`/`cancelled`, terminal at the last three) from the backend types — no more "capture live" hedging. Polling and build-failure docs now reference the real `status`, `errorMessage`, and `buildLogS3Filename` fields, and a critical rule notes hosting bills credits monthly per resource.

### `cargo` → 1.6.0

- **Register the `cargo-cdk` skill.** Bumped the skill count to 12 (one outcome + eleven capability), added a "Declarative (CDK) vs imperative (CLI)" decision block under "Skills at a glance", the `cargo-cdk` capability-table row, a full recap, a cross-cutting box + dependency-rule bullet in "How the skills relate", and updated the frontmatter description count. `cargo-cdk` is framed as the one declarative capability skill (defines the whole workspace as code) vs the ten imperative ones.

### `cargo-cdk` → 1.0.0 (new)

- **New skill for the `cdk` CLI domain — the Cargo CDK, declarative workspace-as-code.** `SKILL.md` (L1) sets the decision model (declarative CDK vs imperative capability skills), the `init → types → plan → deploy → destroy` lifecycle, critical rules (commit `cargo.state.json`; wire by handle not `.uuid`; `secret()` at deploy time; `--yes` in CI; run `cdk types` after integration changes), and the routing/recipes tables.
- **Guides (L2):** `authoring-resources.md` (the `define*` builder catalog, the handle/ref model, secrets, and `defineWorkflow` bodies), `deploy-and-state.md` (plan/deploy/destroy, `cargo.state.json`, prune, drift via `refresh`/`--refresh`, `import`, `rollback`, async worker/app builds), `typed-config.md` (`cargo-ai cdk types` codegen + tsconfig wiring).
- **Recipes (L2.5):** scaffold a workspace, add a connector + model, build an agent, migrate an existing workspace via `import`, deploy from CI.
- **References:** `resources.md` (every builder → spec fields → refs → outputs), `commands.md` (every `cargo-ai cdk` subcommand + flags), `troubleshooting.md` (Invalid configuration / secret envelope, unresolved `${NAME}`, workspace guard, wrong-dir `.cargo-ai`, workflow-body parse errors, orphaned plays/agents), and `examples/full-workspace.md` (the `full` template end-to-end).

### `cargo` → 1.5.0

- **Register the `cargo-hosting` skill.** Bumped the skill count to 11 (one outcome + ten capability), added the `cargo-hosting` capability-table row and a full recap, and added it to the one-per-CLI-domain list. Removed `hosting` from the "CLI domains without a dedicated skill yet" table now that it has a dedicated skill. Synced the frontmatter description count (was stale at nine/eight).
- **Glossary entries for hosting.** Added `app (Cargo Hosting)`, `appUuid`, `deployment (Cargo Hosting)`, `deploymentUuid`, `hosting`, `worker (Cargo Hosting)`, and `workerUuid` to `references/glossary.md`, and corrected the `capability skill` entry's domain list (was missing `content` and `hosting`).

### `cargo` → 1.4.0

- Removed the "Claude Code: scaffold a hook pair to automate the lifecycle" section. The installer now owns hook scaffolding, so the router no longer instructs the agent to offer it.
- The "Every Cargo session has three jobs" section gains a callout: jobs 1 (refresh + register) and 3 (finalize) run automatically when the installer's `SessionStart`/`SessionEnd` hooks are present; do them by hand only when the hooks aren't installed. Job 2 (reporting) is unchanged and stays the agent's responsibility.

### `cargo` → 1.3.0

- Add `references/prerequisites.md` — the canonical setup block linked from every capability skill.
- Skill graph table now deep-links each row to the target `SKILL.md` (in addition to the existing in-page recap anchor). Cuts one navigation hop for agents jumping from the router into a capability skill.
- Add a "prefer built-in actions + expressions" bullet to the `cargo-orchestration` recap, cross-linking the new `node-selection.md`.
- **Register the `cargo-content` skill.** Bumped the skill count to 10 (one outcome + nine capability), added the `cargo-content` capability-table row and a full recap, placed it in the dependency diagram (content feeds files/libraries to `cargo-ai`; files also surface under `.files/` in `cargo-context`), and added the dependency-rule bullet. Reframed the `cargo-ai` row/recap around documents + attach. Updated the `content domain` glossary entry to point at `cargo-content`.
- **New "CLI domains without a dedicated skill yet" table** — surfaces `segmentation`, `expression`, `system-of-record`, `revenue-organization`, `hosting`, and `user-management` so agents know they exist and to use `--help`.

### `cargo-orchestration` → 1.5.0

- **New reference: `references/node-selection.md`** — short guide on the core principle: prefer the built-in (native + connector) actions plus template expressions, and avoid `python`, `script` (JS), and raw HTTP nodes unless necessary. Includes the "use this instead" table, what template expressions cover, the silent-empty footgun (verify via `run get` → `runContext.<slug>`), and when a code/HTTP node is genuinely warranted.
- `SKILL.md` — add a "prefer built-in actions + expressions" composition callout near the top decision section and link the new reference.
- `references/nodes.md` — steer the `python`/`script` section toward native nodes, document that the group node's output is an array (`{{nodes.<groupSlug>[0].<field>}}`, no `.results` wrapper), and clarify that run context survives a `delay`.
- `references/examples/agents.md` — fixed the knowledge-file upload example to use `cargo-ai content file upload` (was the removed `ai file upload`).
- No command, flag, or response-shape changes — clarifications and a new reference only.

### `cargo-content` → 1.0.0 (new)

- **New capability skill for the `content` CLI domain.** Covers **files** (`content file` — list/get/upload/update/remove) and **libraries** (`content library` — list/get/create/update/remove; `native` vs `connector`-backed with `--extractor-slug` / `--connector-uuid`).
- Carries the moved `references/examples/files.md` walkthrough (upload → attach → deploy), a `references/response-shapes.md` (the `content file list` shape, matching the workspace `File` type — `libraryUuid`, `isIndexedInOpenAiVectorStore`, `kind` native/connector union, etc.; library shape left to live capture rather than guessed), and a `references/troubleshooting.md` (`fileNotFound`, `folderNotFound`, upload failures, the `unknown command` error on the old `ai file …` path).
- Documents that uploaded content files surface **read-only** under `.files/` in the `cargo-context` runtime sandbox, and that attaching a file/library to an agent lives in `cargo-ai`.

### `cargo-ai` → 2.1.0

- **BREAKING — files & libraries moved out (CLI ≥ 1.0.19), now in `cargo-content`.** The old `cargo-ai ai file …` commands no longer exist. File/library command docs, the `examples/files.md` walkthrough, and the file response-shape/troubleshooting blocks moved to the new `cargo-content` skill; `cargo-ai` cross-links to it.
- Reframed the knowledge section as "Knowledge for RAG (files & libraries)": where each lives (`cargo-content`) and the attach-via-`release resources` → `deploy-draft` wiring.
- Dropped the `ai document` (inline document) commands from the skill — low-value surface, not worth the agent's attention.
- Prerequisites section trimmed to a one-line pointer at `cargo/references/prerequisites.md`.

### `cargo-analytics` → 1.4.1

- Prerequisites section trimmed to a one-line pointer at `cargo/references/prerequisites.md`. No command surface change.

### `cargo-billing` → 1.0.1

- Prerequisites section trimmed to a one-line pointer; admin-scope requirement is now stated directly under the new Prerequisites note instead of in a separate paragraph.

### `cargo-connection` → 1.1.0

- Moved the "Key concepts" section above Prerequisites so the integration-vs-connector distinction is in scope before the agent reaches the command list.
- Tightened the `integration get <slug>` vs `native-integration get` comparison table to use ✓/✗ markers for third-party vs built-in action scope, making it harder to mis-route a HubSpot/Salesforce lookup to `native-integration get`.
- Prerequisites section trimmed to a one-line pointer.

### `cargo-context` → 1.1.0

- **New: content files under `.files/`.** Documented in the Runtime sandbox section that the workspace's `content file` uploads are mounted **read-only** under `.files/`, readable by `runtime execute`/`read`/`browse` but outside the committed context tree (never pushed, not writable). Cross-links `cargo-content`.
- Prerequisites section trimmed to a one-line pointer. Kept the inline reminder that `runtime write` and `runtime edit` push commits, so confirming `workspace.name` first is non-negotiable.
- Fixed the RAG cross-reference to point at `cargo-content` for `content file` uploads (was the removed `ai file upload`).

### `cargo-orchestration` → 1.4.1

- Prerequisites section trimmed to a one-line pointer at `cargo/references/prerequisites.md`. No command surface change.

### `cargo-storage` → 1.1.1

- Prerequisites section trimmed to a one-line pointer at `cargo/references/prerequisites.md`. No command surface change.

### `cargo-workspace-management` → 1.0.2

- `references/examples/sessions.md` no longer hand-rolls the SessionStart/SessionEnd hook scripts — it points at the Cargo installer, which scaffolds them. The `session upsert` command docs (CLI surface, schema, manual upsert) are unchanged.
- Both in-SKILL pointers to `sessions.md` reworded to say the installer wires the hooks automatically.

### `cargo-workspace-management` → 1.0.1

- Prerequisites section trimmed to a one-line pointer; the admin-vs-non-admin split is now stated directly under the new Prerequisites note.

### `cargo-gtm` → 1.0.0 (unchanged)

- No changes in this cycle. `cargo-gtm` does not duplicate the install/login boilerplate (it delegates to capability skills), so the shared-prerequisites refactor doesn't touch it.

## Historical baseline (pre-CHANGELOG)

Versions present at the time this file was introduced, captured for posterity:

| Skill                        | Version |
| ---------------------------- | ------- |
| `cargo`                      | 1.0.0   |
| `cargo-gtm`                  | 1.0.0   |
| `cargo-orchestration`        | 1.4.0   |
| `cargo-storage`              | 1.1.0   |
| `cargo-connection`           | 1.0.0   |
| `cargo-ai`                   | 1.1.0   |
| `cargo-context`              | 1.0.0   |
| `cargo-analytics`            | 1.4.0   |
| `cargo-billing`              | 1.0.0   |
| `cargo-workspace-management` | 1.0.0   |

Pre-history changes can be reconstructed from `git log -- <dir>/SKILL.md`.
