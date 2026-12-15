---
title: Change Radar
subtitle: Release Notes
document: CR-REL-01
version: "0.4.0 draft"
date: 30 November 2026
status: For review
audience: Whoever installs or upgrades Change Radar
owner: Simon Owen
release: Change Radar 0.5.1
intro: keep
breaks: none
---
# Releases

> **For:** whoever installs or upgrades Change Radar. **Kind:** reference.
> Each release is a set of managed solutions (Core, Handlers and the optional Ask agent since 0.3.0) built by `setup/dev/New-Release.ps1` from the commit named. Check a download against its SHA-256 before importing. Newest first.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=releases) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=releases)

## 0.5.1 (15 December 2026)

Built from commit `aacc06b`. ChangeRadarCore: 20 tables, 20 flows, 4 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.5.1_managed.zip` | 380 KB | `cb659aa3f09d8e3d3c8d220efb199a4652fc37a099079e164106a4655caed3b1` | 2 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.5.1_managed.zip` | 28 KB | `5ee77b94b0896155e51f73e11b44605e8654ebb6f9df6b6bf78ad0f0bcd7e097` | 35 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.5.1_managed.zip` | 36 KB | `b3944a6537c978b17c11b19a20e09cf494620f32bf299225b9a0bfda60af5fb5` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**What's new:**

A patch release. It keeps collecting when Microsoft moves a page, and shows which of your assets two deprecations will remove. **Microsoft deletes unmanaged developer environments from 15 January 2027**, so upgrade in time to see what's in yours.

- **Learn feeds follow a moved page** (ADR 0038). Microsoft moved the Microsoft 365 Copilot release notes, and the `M365RN` feed has failed since 9 December 2026 in every installation that uses it. Learn table and release notes feeds now follow a redirect on the same site. Web page and RSS feeds still fail, because they can't tell a wrong page from the right one, but the run names the new address. `Test-Install` reports both, with the fix. The `M365RN` address is corrected too.
- **Microsoft's Power Platform deprecations page is a source** (ADR 0035): feed `PP-CHANGES`, switched off until you choose it. It's rated, so it adds about 12 signals to fingerprint and rate.
- **Exposures for unmanaged developer environments** (ADR 0036): every app, flow, agent and AI prompt in one is listed against the deprecation, with the environment named. The environments are marked as suspended from 15 December 2026, which is a warning only, and deleted from 15 January 2027. Making one a managed environment keeps it.
- **Exposures for Dataverse for Teams environments** (ADR 0037), which Microsoft deletes from 30 October 2027.
- **New exposures are normally rated the same morning.** Matching could start up to an hour late and overlap rating, so a new exposure could wait a day. It now starts at 06:00 UTC, 30 minutes before rating, and the estate inventory starts at 04:00. If matching takes longer than 30 minutes, or the rating cap is reached, a new exposure can still wait a day.
- **Environment group rules no longer count as assets.** Microsoft's inventory began to return them in December 2026. The next estate inventory run removes any already stored.
- **The regulatory register snapshot** is `snapshot-2026-12-09`: six Product Liability Directive rows are now in force.

**Known limits:**
- **The Teams environment exposures haven't been proved on a live tenant.** Microsoft doesn't document how the inventory names these environments, so the rule accepts three likely spellings. If yours has another, its assets get no exposure; nothing false is raised.
- **Prompts are found only in the environments listed in `detail_environments`**, as before.

**Solution checker review:** the same findings as 0.5.0, reviewed in 0.2.0 and 0.3.0.

**Upgrading from 0.5.0:** follow [`install.md`](install.md#upgrade), with the scripts and `seed/` folder from this release. No flow, table, role or connection is added. The steps that matter for 0.5.1:
1. Upgrade ChangeRadarCore with `--stage-and-upgrade`, then import ChangeRadarHandlers and ChangeRadarAsk if you use them, all with `--async`.
2. `setup/Import-MatchingData.ps1 -Apply`: adds two vocabulary values. It skips the two new manual fingerprints until their signals exist.
3. `setup/Import-Feeds.ps1 -Apply -Activate PP-CHANGES`: corrects `M365RN` and adds the deprecations page, switched on. It resets each seeded feed's name, address, products and profile to the release's, so read the plan first if you've changed one.
4. `setup/Import-Register.ps1 -Apply`, if you use the register: updates 140 signals and creates none.
5. **After `PP-CHANGES` has run once (05:35 UTC) and before 05:30 UTC the next day,** `setup/Import-MatchingData.ps1 -Apply` again, to attach the manual fingerprints. The exposures appear after the next match run.
6. **After the next morning's runs** (the last starts at 06:30 UTC), `setup/Test-Install.ps1`. A feed that failed before the upgrade, such as `M365RN`, shows FAIL until it has run again.

Install test Run 6 upgraded a 0.5.0 environment this way, then imported the final build over it: `Test-Install` passed every check, and the developer environment exposures matched a separate count from the inventory.

## 0.5.0 (7 December 2026)

Built from commit `24aee67`. ChangeRadarCore: 20 tables, 20 flows, 4 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.5.0_managed.zip` | 375 KB | `3fb9690541dbff00264c9e2dcc425538c0d85d043931905f20446231ef52b196` | 2 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.5.0_managed.zip` | 28 KB | `2281cfc52936bd1e29ee4c5a19c999ce29a65c7e4f246ed9caef365a016cc544` | 35 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.5.0_managed.zip` | 36 KB | `70299edf0da2f012e036d87db35806496a1947e079350283c74cc33218054c0b` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**What's new**:

Until 0.4 Change Radar found what's changing and matched it to your estate. 0.5.0 arranges those changes by what they mean for you and for the role you play. Deciding what to act on, when and how stays with people: Change Radar shows the picture and never makes the decision.

- **The Radar page is rebuilt around six outcomes** (ADR 0029 to 0031): **Keep running**, **Obligations**, **Value**, **Capability**, **Adoption** and **Estate**, with an **Overview** radar (outcomes as sectors, time as rings, risks and must-dos pushing, opportunities pulling) and a **Home** for each role.
- **Viewing as:** Platform Admin, CoE Lead, Governance and compliance, Architect, Business sponsor or FinOps. It sets where you land, the time range (Now, 90 days or 12 months) and the order of the outcomes, and hides nothing. Your browser remembers it.
- **Keep running** shows the review queue against a target: new exposures reviewed within 2 working days, Critical within 1 (ADR 0030), both settings. **Needs you** lists incidents, action items and changes with exposures waiting.
- **Obligations** groups changes by risk area and carries Regulatory change, now with jurisdiction, sector and dates (This range, Past dates, Any date). **Estate** shows technical debt. **Value** shows opportunities and cost watch. **Capability** shows the capability needs the coming changes point at. **Adoption** shows what reaches end users and makers.
- **What lands when,** at the foot of each outcome, is a column chart by week or month, stacked by rating; select a column to list it, or switch to the **Matrix**. Lists show as **Cards** or a **Table**.
- **The same document from two sources says so** (backlog B4): a regulatory document from a feed and from the EYW register stays in both places, and each says where else it comes from.
- **Ratings use one hue,** light to dark from Low to Critical, always with the rating in words, and cards show **Why it matters here**: the estate rating's reasons and recommended action, labelled as an AI assessment.
- **The outcome rules and the capability map are settings** (`seed/outcome-rules.csv`, `seed/capability-map.csv`, one setting per row), so admins can tune them; `configure.md` explains the format. Their behaviour is described by `tests/outcomes/outcomes.json`.
- **A Change Radar Viewer role** (ADR 0033): reads every Change Radar table and changes nothing, for the people who follow the outcomes without triaging. `Test-Install` checks it.
- **The regulatory register snapshot** is `snapshot-2026-12-06`, the cross-sector edition: 140 rows (EU 100, UK 21, US federal 19), up from 41. Sector-specific rows come only with EYW's live register subscription.
- **The documents** describe the routines by role and outcome (user guide section 2), the new page (section 3.1), the Viewer role, the settings and rules, and licensing for the new readers.

**Solution checker review:** the same findings as 0.4.1, reviewed in 0.2.0 and 0.3.0.

**Upgrading from 0.4.1:** upgrade ChangeRadarCore with `--stage-and-upgrade`, then import ChangeRadarHandlers and ChangeRadarAsk, all with `--async` ([`install.md`](install.md#upgrade)). No flow is added. Then:
1. `setup/Import-Config.ps1 -Apply`: adds the two triage target settings and the outcome rules and capability map (24 settings). Settings you've changed are kept.
2. `setup/Import-Register.ps1 -Apply`: loads the new snapshot, creating 99 signals and updating 41.
3. Give the **Change Radar Viewer** role to anyone who should read the page without triaging. Each of them needs a licence with premium Power Apps use rights to open the app ([`costs-and-licensing.md`](costs-and-licensing.md)).

Install test Run 5 upgraded a 0.4.1 environment this way: `Test-Install` 60 of 60, and the Radar page checked in a browser against an independent record.

## 0.4.1 (1 December 2026)

Built from commit `8217917`. ChangeRadarCore: 20 tables, 20 flows, 3 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.4.1_managed.zip` | 342 KB | `03f34437bf5abde2eb593aaf269b5599f72d71569ea6f4470e57ad9e799c6269` | 2 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.4.1_managed.zip` | 28 KB | `94cae04370b2de1b55151f32cd658bae93fbbc064550692b52892d49d1a99f1f` | 35 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.4.1_managed.zip` | 36 KB | `89985028400fc24b53fc983ebd9d6566ae136760c011358b7314f100fb4e074d` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**What's new**:

- **A Time frame filter on the Radar page's Regulatory change section,** next to Jurisdiction: Any date, Next 30 days, Next 90 days, Next 12 months or Past dates. It goes by each item's own date (applies from, published, or the feed's date) and leaves items without a date out. It says "Past dates", not "already applies", because guidance and feed items are dated by publication.
- **The EYW regulatory register snapshot is refreshed** to `snapshot-2026-12-01.2`, the first monthly refresh: 41 rows (EU 33, UK 6, US federal 2), up from 14. It adds the AI Act's original prohibited practices (Article 5(1)(a) to (h), applying since 2 February 2025), the first UK rows (UK GDPR Articles 22A to 22D, Data (Use and Access) Act 2025 sections 118 and 119), the first US federal rows (Executive Orders 14409 and 14434), and a code of practice.
- **Binding instruments recorded as a whole are labelled correctly.** The register reader used to label every whole-document row "Published", as if it were guidance. It now does that only for rows whose title starts with a non-binding prefix, such as "Guidance (non-binding):" or "Code of practice (voluntary):". The AI Act sandbox regulation and the two Executive Orders read "Applies since".
- **`setup/Import-Config.ps1 -FeedUserAgent`** sets `feed_user_agent`, the contact the feed collectors send. It refuses a value without a web address or an email address (install test, run 3).
- **`setup/Import-Feeds.ps1 -Activate` and `-Deactivate`** accept a comma list passed as one string, as `pwsh -File` passes it, and refuse an unknown key before changing anything (install test, run 3).
- **The documents cover regulatory change throughout:** the cards guide, data protection, the risk register (R17: a regulatory item read as legal advice; R18: a source blocks requests), AI use, the approval checklist, prerequisites, troubleshooting and costs. The technical reference is regenerated. Security and Data Handling now names the User-Agent the collectors actually send.

**Solution checker review:** the same findings as 0.4.0, reviewed in 0.2.0 and 0.3.0.

**Upgrading from 0.4.0:** upgrade ChangeRadarCore with `--stage-and-upgrade`, then import ChangeRadarHandlers and ChangeRadarAsk, all with `--async` ([`install.md`](install.md#upgrade)). No flow is added, so nothing new needs switching on. Then run `setup/Import-Register.ps1 -Apply` to load the new snapshot: it creates 27 signals and updates 14, and each new one appears in the next digest's Regulatory change block if that subscription is on.

## 0.4.0 (30 November 2026)

Built from commit `2d909f6`. ChangeRadarCore: 20 tables, 20 flows, 3 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.4.0_managed.zip` | 341 KB | `68c9c67aebda0061026e5d59f261615885e7566f7631264833d596ba68dbdae6` | 2 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.4.0_managed.zip` | 28 KB | `d3c86d04fc3912a2740af29f37a661ad3c995dbacae01be880890c7b477932bb` | 35 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.4.0_managed.zip` | 36 KB | `88cb4e81cc8989e687bb854e63b362a6fea9e9609ae81da820d1acee4f64b8f7` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**What's new**:

- **Regulatory change** (ADR 0028). Change Radar can now follow changes in law alongside Microsoft's changes. Nine sources ship, **all switched off**:
  - **EU AI Act and five adjacent EU laws** (GDPR, NIS2, DORA, the Data Act and the Cyber Resilience Act): acts that amend, implement or cite each one, from the EU Publications Office;
  - **European Commission digital strategy news**, matched on regulatory words;
  - **UK Data (Use and Access) Act 2025:** new instruments, from legislation.gov.uk;
  - **US Federal Register:** rules and presidential documents on AI.
- **A Regulatory change section on the Radar page:** newest first, with each item's jurisdiction, its source's attribution, a link to the official text, and the line "Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you." A jurisdiction filter and Show older items come with it.
- **Regulatory items are never rated or fingerprinted,** and aren't counted in the headline, tiles, matrix, timeline or estate. Change Radar shows what has changed in law; it never says whether a law applies to you.
- **Regulatory cards and a digest block** (ADR 0028 step 8). Two new event types:
  - `regulatory.new`: a new regulatory item, shown in the weekly digest's "Regulatory change, for awareness" block;
  - `regulatory.date`: a card 14 and 3 days before a register provision starts to apply.

  Both carry the claim-limits line and never list assets. Existing subscriptions never receive them. Four new subscriptions ship **disabled**: digest, email digest, Teams card and email card.
- **A new feed kind, `json`,** for JSON APIs and SPARQL endpoints, with a new collector flow, **Collect JSON feeds** (daily, 05:45 UTC).
- **The RSS collector now reads Atom feeds** and supports keyword filters (`include`, `exclude`, `titleOnly`) for both kinds. See [`add-a-signal-source.md`](add-a-signal-source.md).
- **A new setting, `feed_user_agent`:** the User-Agent every feed collector sends. legislation.gov.uk's fair use policy requires one that names you and gives contact details, so set it before switching the UK feed on. See [`configure.md`](configure.md).
- **The EYW regulatory register ships with the release** as `seed/regulatory-register.json`, a reviewed, tagged snapshot (`snapshot-2026-11-30.5`, 14 rows). It holds the dates when provisions start to apply, which the feeds can't carry:
  - **EU AI Act, applying from 2 December 2026:** Article 5(1)(ba), (bb), (1a) and (1b), and the Article 111(4) deadline for marking AI-generated content;
  - **the high-risk application dates:** 2 December 2027 for Annex III systems and 2 August 2028 for Annex I, with the Article 6(1a) to (1c) classification rules that apply from the same dates;
  - **the 2 August 2027 deadline** for general-purpose AI models already on the market (Article 111(3));
  - **the AI literacy duty** (Article 4), as amended from 27 July 2026;
  - **voluntary or non-binding documents:** the Commission's Article 50 guidelines and the cited harmonised standard EN 18286.

  Load it with `setup/Import-Register.ps1`. It shows in the Regulatory change section, unrated, and a provision that's new in a snapshot appears in the next digest's Regulatory change block.
- **Ask Change Radar answers questions about regulatory change** (ADR 0028 step 9). It lists the items and dates. Asked whether a law applies to your organisation, it says it can't tell you, points you to your legal or compliance advisers, and gives the claim-limits line.

**Schema:** four new choice values (feed kind `json`, nature `regulatory`, event types `regulatory.new` and `regulatory.date`) and one new column (`crdr_signal.crdr_jurisdiction`). No existing data changes.

**Upgrading:** after importing the solutions, run `setup/Import-Register.ps1 -Apply` to load the register snapshot, and `setup/Import-Feeds.ps1` to add the nine feeds (switched off). To use one:
1. Set `feed_user_agent` (for the UK feed).
2. Switch the feed on with `Import-Feeds.ps1 -Activate <key> -Apply`, for example `-Activate EU-AIA,UK-DUAA`.

**Terms of reuse** for each source are recorded in ADR 0028, and the Radar page shows each source's attribution. The EU Publications Office's metadata is public domain (CC0), the Commission's site is CC BY 4.0, and legislation.gov.uk is under the Open Government Licence. US Federal Register documents are US Government works, in the public domain; its API is public and needs no key. Change Radar labels FederalRegister.gov as the unofficial web edition, with the official PDF on GovInfo.

## 0.3.1 (27 November 2026)

**Documentation only.** The solutions are unchanged: install or upgrade with the 0.3.0 files below.

**What's new**:

- **The Copilot Credit cost of a prompt call is now checked against billing,** not just calculated from the rate card (ADR 0027). A call bills 0.1 Copilot Credits for every 1,000 tokens or part of one, about 0.41 on average, so the planning figure of 0.46 a call in the requirements and costs documents holds. The figures themselves don't change.
- **Which credits a call spends depends on how it's called.** The nightly cloud flows use AI Builder credits while any are left. Agent flows, and anything calling a prompt through the Dataverse API (such as a test script), bill Copilot Credits straight away. Agent flows also bill their actions, so the pipeline stays in cloud flows. The requirements, costs, runbook and developer guide now say so.
- **The prompts stay on GPT-6 Sol,** with GPT-6 Luna as the tested fallback. On the 24 test cases, run twice, Sol and Luna each passed 43 of 48 and GPT Chat Latest 37 of 48. All three billed at the basic rate in November 2026. This is to be checked again after the prompt model changes of 2 December 2026.

## 0.3.0 (24 November 2026)

Built from commit `ec2e279`. ChangeRadarCore: 20 tables, 19 flows, 3 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.3.0_managed.zip` | 326 KB | `5d459cf663b4e10dca6b537e2c844024f90f266efbb24a01ceca6fa953248de1` | 2 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.3.0_managed.zip` | 27 KB | `28d268a2139c0366d5bd1a937524b42ee2247d1fee1934cce4e7e9dbba6d8ff5` | 35 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.3.0_managed.zip` | 35 KB | `64041e56c269f9104c1d50778b837cc38daa8677b15a22479517bebbae2ff53e` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**Upgrading from 0.2.0** (proved in the install test environment, run 2): import **ChangeRadarHandlers first**, then upgrade ChangeRadarCore **with `--stage-and-upgrade`**, then ChangeRadarAsk. The handler flows keep their ids, their on or off state and their history; see [`install.md`](install.md#upgrade).

**Solution checker review:** Core's two findings are the false positives reviewed in 0.2.0. Handlers' 35 are one rule, `meta-include-missingunmanageddependencies`: Handlers depends on Core's tables by design (ADR 0023), and the upgrade proved they resolve when Core is installed.

**What's new**:

- **Alerts are their own solution, ChangeRadarHandlers** (ADR 0023). Core installs alone, needing only Dataverse and Power Platform for Admins V2 connections; Teams and Outlook are needed only with the handlers.
- **Every handler arrives switched off**, and `setup/Set-Handlers.ps1` switches a handler's flow and its subscriptions together. Subscriptions are seeded disabled.
- **A Handler template** and a guide (`extend.md`, "Add a handler") for writing your own.
- `Test-Install.ps1` checks handlers and runs left queued; deployment settings come as one template per solution.

## 0.2.0 (24 November 2026)

Built from commit `797fd63`. ChangeRadarCore: 20 tables, 23 flows, 3 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.2.0_managed.zip` | 349 KB | `d50e35bb481a2035d5c0ed3653a6c7f900eaa1930b294b759a2ed4351ee07dc4` | 2 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarAsk_0.2.0_managed.zip` | 35 KB | `43b5846946affae2cc53c8329a222efef2547af1de4fcae6090dd54b077755a1` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**Solution checker review:** both findings are false positives. Each flow writes a column its own trigger doesn't watch: the readable summary flow is triggered by `crdr_summary` and writes `crdr_summarytext`; the override flow is triggered by the two override columns and writes who and when.

**What's in it**. The first packaged release, proved by a clean install in a new environment (`install-test-log.md`, run 1, findings 1 to 24):

- **Signals** from Message Center, service health, the public roadmap and 22 seeded web sources (Learn pages, blogs, licensing guides), with horizons, fingerprints and plain-English summaries.
- **Your estate** (apps, flows, agents, prompts and their solutions) matched against the signals, rated for impact, and shown on the Radar page by horizon, priority and solution.
- **Alerts** to Teams for service incidents, High or Critical ratings, deadlines, model changes and watch list matches, and a weekly digest; email versions ship switched off.
- **Ask Change Radar** (optional solution), a Copilot Studio agent that answers from your Change Radar data, as the person asking.
- **Roles:** Change Radar User and Change Radar Admin for people, Change Radar Reader for the read-only reader app.
- **Credit safeguards:** per-run caps on fingerprinting, rating and estate assessment, a two-week catch-up for a new install's backlog, demo data off by default. See `requirements.md` section 3 for an estimate.

**Since the install test:** an already-resolved incident no longer raises an "incident opened" card; the Reader role reads exactly the solution's tables; a separate cap on estate assessments; the form script runs in strict mode.
