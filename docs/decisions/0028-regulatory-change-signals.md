# 0028: Regulatory change as a signal source

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0028-regulatory-change-signals) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0028-regulatory-change-signals)

Date: 2026-11-29. Status: **Accepted**, 2026-11-29 (Simon: B and C; EU, UK and US federal; adjacent regimes too; unrated in v1; Claude's advice on 5 and 6 agreed; the register gets a repo of its own). Options and recommendation by Claude.

## Context

Simon, 2026-11-29: a regulatory fact check "identifies another signal that we should be monitoring in the Change Radar. Not just EU AI Act but also other key regulations (e.g. USA)."

A one-off manual fact check of EYW training material (EG-18, run 28 November 2026) found several regulatory changes that nothing had been watching for:

- two new EU AI Act Article 5 prohibited practices, added by the Digital Omnibus (Regulation (EU) 2026/1744), **apply from 2 December 2026**;
- EN 18286 (quality management) was **cited in the Official Journal on 14 October 2026**, so it now gives a presumption of conformity for Article 17;
- amended Article 4 (AI literacy) dropped the words "sufficient level";
- the UK ICO became the **Information Commission on 30 September 2026**.

These facts are as reported by EG-18 against primary sources on 28 November 2026. They were not re-checked for this ADR, and nothing here depends on them except as test cases.

Change Radar today watches **what Microsoft changes**. Regulatory change is a different kind of signal: it changes **what the organisation must do** with what it already runs. It isn't about a product, it has no Message Center post, and its dates are legal application dates, not rollout dates.

What already exists and can be reused:

- **Feeds as data** (ADR 0014): `rss`, `learnpage_tables`, `learnpage_sections`, `webpage_sections` and `pdf_changelog`. A new source of an existing kind is a CSV row and a profile. `webpage_sections` (ADR 0018) already watches undated pages edited in place, by section hash.
- **Unrated signals** (ADRs 0018, 0019): announcements and licensing rows aren't fingerprinted or rated. They feed the watch list and "Ask Change Radar".
- **Watch topics** (ADR 0015): word-match topics that cost no credits.
- **Horizon rules** (ADR 0014): `lifecycle` places a dated future event in Imminent or Future, then Now.

## Why regulatory signals shouldn't be rated against the estate

Matching (ADR 0009) works on estate **metadata**: connectors, capabilities, auth modes and settings. Most AI regulation turns on **purpose and context**: whether a system is used for hiring or credit scoring (Annex III), whether output reaches people in the EU (Article 2), and whether the organisation is a provider or a deployer. Change Radar can't see any of that from inventory.

A rating such as "High impact: 3 agents exposed to Article 50" would read as a compliance finding. Change Radar can't stand behind that claim, and it must not appear to give legal advice. So this ADR proposes that regulatory signals are **unrated**, like licensing and announcements, at least in v1. A possible later step, a "relevance hint" (for example "you run 4 agents published to external channels; Article 50 transparency rules concern AI that interacts with people"), is listed as an open question, not proposed.

## Claim limits (proposed, apply whatever option is chosen)

1. Every regulatory signal, card and "Ask Change Radar" answer that uses one carries: "Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you."
2. Change Radar never states that an organisation, an asset or a use case is in scope of, or compliant with, any law.
3. Each signal links to its primary source (EUR-Lex, legislation.gov.uk, Federal Register) and records the date it was read.
4. Secondary sources (law-firm trackers, news) aren't used as feeds.
5. The docs (`docs/operate/service-description.md` and the README) say the same in plain words.

## Options

| | What it needs | Pros | Cons |
|---|---|---|---|
| A. Watch topics only | Topics such as "EU AI Act" over existing signals; no new source | Nothing to build | Microsoft sources rarely mention regulation; the EG-18 changes wouldn't have been caught |
| **B. Regulatory feeds through existing kinds (recommended)** | Feed rows for official sources (RSS, `webpage_sections`), a new nature `regulatory`, a jurisdiction on each feed; unrated | Mostly data. Uses the runbook. Changes arrive within a day of publication | Official sources are noisy (the Official Journal publishes far more than AI); filters need tuning per source. Some sources may need a `json` kind (see below) |
| **C. A curated milestones file (recommended, alongside B)** | `seed/regulatory-milestones.csv`: one row per legal application date (for example "Article 5(1)(ba) and (bb) apply, 2 December 2026"), horizon rule `lifecycle` | Dates show as Imminent and then Now, which is what was missed. Deterministic and cheap | Someone has to curate it and keep it current; it's content, not code (see question 5) |
| D. LLM reads legal texts and summarises changes | A prompt over each new act | Could catch what filters miss | Credits on every read, hard to test, and the most likely route to something that reads as legal advice. Against ADR 0004. **Not recommended** |

## Proposal: B and C

1. **Spike T14** (read-only, `spikes/T14/`): for each candidate source below, record:
   - whether it responds without sign-in, and its format (RSS, Atom, JSON, HTML);
   - its terms for automated reading;
   - volume over the last 90 days, and how many items an in-scope filter (for example "artificial intelligence", "AI Act", "automated decision") keeps;
   - **a backtest:** would it have produced a signal for each of the four EG-18 changes above, and on which date?
2. **Schema** (after T14): a `regulatory` value in the nature choice, and a `jurisdiction` column on `crdr_feed` (for example `EU`, `UK`, `US`, `US-CO`), copied to each signal. These are two small schema changes; after them, each further source is data.
3. **Feeds** through the runbook, one row and one profile each, with expected cases in `tests/feeds/` first (CLAUDE.md). **All ship switched off**: the installer chooses their jurisdictions.
4. **A `json` feed kind, only if T14 needs it.** ADR 0014 deferred JSON. The US Federal Register is a likely reason to build it.
5. **Milestones (C):** a seed file loaded as signals with key date, jurisdiction, instrument and article, source link, and an "as at" date. Horizon rule `lifecycle`. One expected case per row.
6. **Surfaces:**
   - the Radar page shows a "Regulatory" source group, with the claim-limits line;
   - suggested watch topics per instrument;
   - a new "Ask Change Radar" case (`tests/ask/`): "Which EU AI Act dates fall in the next 90 days?" It must answer only from regulatory signals, cite the sources, and include the claim-limits line.

### Candidate sources (not verified; T14 checks each one)

| Jurisdiction | Source | What it would catch | Likely kind |
|---|---|---|---|
| EU | EUR-Lex / Official Journal (L series), filtered to AI | Amending regulations, implementing decisions (e.g. standards citations) | RSS or `json` |
| EU | European Commission AI Office and digital-strategy news | Guidelines, codes of practice, AI Office announcements | RSS or `webpage_sections` |
| EU | CEN-CENELEC JTC 21 news | Harmonised standard stages and publications | RSS or `webpage_sections` |
| UK | legislation.gov.uk new legislation, filtered | Commencement regulations (e.g. DUAA sections coming into force) | Atom |
| UK | Information Commission (ICO) news and guidance | Guidance moving from draft to final | RSS or `webpage_sections` |
| US federal | Federal Register API, filtered to AI | Executive orders, agency rules and notices | `json` |
| US federal | NIST AI news (AI RMF and profiles) | Voluntary framework updates | RSS |
| US states | State legislatures (Colorado, California, others) | State AI acts and their effective dates | **Out of scope for v1** (decision 2) |

Adjacent regimes (decision 3) mostly come through the same EU and UK sources: GDPR and UK GDPR guidance, NIS2, DORA, the EU Data Act and the Cyber Resilience Act. Keyword filters will be too broad for those, so T14 should test filtering EUR-Lex by instrument (acts that amend or implement a listed instrument) rather than by words.

## Questions for Simon

1. **B and C?** Or B only (feeds, no curated dates), or A only?
2. **Jurisdictions for v1:** EU and UK (closest to EYW's work), plus US federal? US states only through milestones?
3. **Instruments in scope:** AI-specific law only (EU AI Act, UK DUAA automated decision-making, US AI orders and state AI acts), or also adjacent regimes that touch Copilot and Power Platform estates (GDPR and UK GDPR guidance, NIS2, DORA, the EU Data Act)?
4. **Unrated in v1?** Rating needs purpose and context Change Radar can't see. Should a "relevance hint" (facets the regulation concerns, with no rating) be considered later?
5. **Product or EYW service?** The feed mechanism and rows fit the product: generic, data-only and shipped off. The milestones file is curated legal content that needs regular review, the kind of work EG-18 did by hand. Options:
   - the product ships the mechanism and an empty or dated example file, and EYW maintains the real file as a service;
   - the product ships a maintained file, with its "as at" date shown on the page.
6. **Placement:** a phase of its own after 0.3.x, or folded into the next release's feed work?

## Decisions (Simon, 2026-11-29)

1. **B and C.**
2. **Jurisdictions:** EU, UK and US federal. US states aren't in v1.
3. **Instruments:** AI-specific law and adjacent regimes (data protection, NIS2, DORA, the EU Data Act and similar).
4. **Unrated in v1.**

**Joining up with the register (Simon, 2026-11-30):**

5. **Jurisdiction codes are the register's:** `EU`, `UK`, `US-FED` (US states later in the same pattern). The US Federal Register feed now writes `US-FED`; the two US signals in pp-lab were corrected.
6. **The register's data file is JSON:** an array of row objects keyed by the `schema.md` column names.
7. **The snapshot ships with Change Radar releases.** A reviewed, tagged snapshot is copied into the release and loaded at install and on upgrade. It isn't collected daily. Between releases, the feeds carry what is newly published, and a release brings the updated dates. The reader loads the snapshot with `ConvertFrom-RegisterRow` and replaces the pp-lab stop-gap.

**New context (Simon, 2026-11-29):** the same regulatory items are needed by the **Risk Sizing tool**. There, a person and an organisation use them to size the risk of a solution: *what applies*. In Change Radar they show *what is changing*. Two tools will consume one body of regulatory content.

## Advice on questions 5 and 6 (Claude; agreed by Simon, 2026-11-29)

**Decided:** 5 and 6 as advised below. The regulatory register lives in **a repo of its own**. Creating that repo, and adding it to the repo registry, is work for that repo's own session, not this one.

### 5. Product or EYW service: neither tool should own the content

With a second consumer, the curated content should be **a shared regulatory register**, owned outside both tools, and Change Radar should read it. A file kept inside Change Radar shouldn't be the master copy.

- **Why:**
  - two tools copying dates from one another will drift;
  - legal content needs its own review cycle and accountability (specialist review, an "as at" date, a change record), which is what EG-18 did by hand;
  - keeping it out of the product repo keeps legal curation out of Change Radar's release cycle and its claim limits simpler: Change Radar reports what the register says, with its date.
- **One row per provision, not per change.** For example `EU-AIA-ART5-1-BA`: instrument, article, jurisdiction, plain title, status (`pending`, `in_force`, `amended`, `repealed`), applies-from date, primary source link, as-at date, last-changed date and a change note. The stable provision id is the join key between the tools, and it later serves spec E1 (risk-sized ratings).
- **Each tool takes what it needs:**
  - **Change Radar** creates and updates a signal when a row's applies-from or last-changed date is new. Horizon rule `lifecycle`, unrated, with the claim limits. This replaces the proposal's `seed/regulatory-milestones.csv` with a feed of the register (likely the `json` kind, or a CSV kind).
  - **Risk Sizing** adds its own columns for applicability (role, purpose categories, Annex III areas). Those belong to Risk Sizing; Change Radar ignores them.
- **The B feeds close the loop.** The official-source feeds tell people that something has been published. The same signals are the curator's inbox: a confirmed change is written into the register, and both tools pick it up.
- **Commercially:** Change Radar ships the register reader, the schema and a dated snapshot (clearly marked with its "as at" date and shipped switched off). EYW maintains the live register as a service, which an installer can subscribe to or replace with their own. That keeps the product generic (CLAUDE.md) and makes the curation the paid part.
- **Where the register lives (decided: its own repo).** The Risk Sizing tool is still a pp-lab experiment (SG Sizer, ADR 0021), so neither tool's repo is a natural home. The register's repo holds its schema, data and review log, and goes into the repo registry when it's created.

### 6. Placement: spike now, build in the next minor release

- **Spike T14 now.** It's read-only and needs no schema, so it doesn't wait on a phase. Add one task to it: draft the register schema above and check it with the Risk Sizing side.
- **Build in 0.4.0**, as one feature (feeds B, register reader C, nature and jurisdiction schema), **after** the register schema is agreed by both tools. Building Change Radar's side first would fix a schema that Risk Sizing then has to fit.
- **The 2 December 2026 date can't be met** by any build, so there's no case for a rushed one. EG-18 has already flagged it for the EYW material.
- **Roadmap:** "Regulatory change" is in `docs/roadmap.md` under "Later".

## Spike T14 outcome (2026-11-29)

Write-up: `spikes/T14/README.md`. Workstation GETs only, no sign-in.
- **Use:**
  - EU: the Publications Office SPARQL endpoint, filtered by **instrument** (acts that amend, are based on or cite a watched act), plus the JTC 21 and Commission digital strategy RSS feeds;
  - UK: legislation.gov.uk title-search Atom feeds, one per watched Act;
  - US: the Federal Register API (rules and presidential documents, with a title and abstract filter).
- **Backtest:** the EN 18286 citation was caught on the day by two sources. The Digital Omnibus was caught as an act, but not its 2 December date or its Article 4 wording, which only the register can carry. The Information Commission change wasn't caught at all: the ICO has no working feed.
- **Confirms the design:** feeds announce acts, and the register carries dates and provisions.
- **Build needs:** a `json` feed kind (SPARQL and the Federal Register) and Atom support in the `rss` kind.
- **Volume:** a few items a week once filtered, with no credits.
- **Found on the way:** Commission guidelines on Article 50 transparency, dated 12 November 2026 (52026XC06005). EG-18 couldn't confirm these existed.
- **Still open:** terms of reuse to confirm from each site, and the register schema to agree with the Risk Sizing side.

## Terms of reuse (checked 2026-11-29)

Each source's own terms pages, read on 2026-11-29.

| Source | Reuse basis (what the page says) | Automated access | Attribution | Verdict |
|---|---|---|---|---|
| EUR-Lex / Publications Office | Metadata CC0 1.0; legal documents reusable under Decision 2011/833/EU; editorial content CC BY 4.0. **Cellar legal notice (read 2026-11-30):** "Cellar data and metadata is dedicated to the public domain in accordance with the Creative Commons CC0 1.0 Universal Public Domain Dedication", and "for all other copyright issues" names the Publications Office's copyright mailbox | No rule stated on the legal notice. A third-party summary (not verified) cites the Cellar technical manual: access is best effort, and repeated requests can trigger the EU firewall. The feeds send one small query per instrument a day | Acknowledge the source (courtesy, as CC0 needs none) | **OK.** The EU feeds store only Cellar metadata (CELEX number, title, date, link relations), which is CC0. No email to the Publications Office needed |
| legislation.gov.uk | Open Government Licence v3.0, "© Crown and database right" | Allowed under its Fair Use Policy: a **named User-Agent with contact details**, robots.txt, under 1,500 requests in 5 minutes | OGL attribution statement | **OK with attribution**, once `feed_user_agent` is set (see configure.md) |
| US Federal Register | **Public domain, verified 2026-11-30** from GovInfo (the GPO, which publishes the official Federal Register), [govinfo.gov/about/policies](https://www.govinfo.gov/about/policies): "Copyright protection under this title is not available for any work of the United States Government" (17 U.S.C. § 105); "public documents can generally be reprinted without legal restriction". Third-party copyrighted material inside a document is excluded | **Allowed (Simon's research, 2026-11-30, from the API documentation and developer pages; not readable by Claude, which is redirected):** public endpoints with no API key, and programmatic use is invited. No standalone API terms and no published rate limit were found. FederalRegister.gov is an **unofficial** web edition, with the official PDF on GovInfo; republishers shouldn't present themselves as the official edition | "Customary credit … to the Government department or agency which prepared the material" (GovInfo). The profile's attribution names FederalRegister.gov as the unofficial web edition and GovInfo as the official one | **OK.** One small daily query per run. Possible later: link each item to its official GovInfo PDF (the API's `pdf_url`) as well as the web page |
| CEN-CENELEC JTC 21 | **No reuse licence stated**; "© 2026 CEN-CENELEC JTC 21 Secretariat held by Dansk Standard" | Not stated | Not stated | **Not seeded.** It would need the secretariat's permission. Spike T14 found the SPARQL feed catches the same standards citations |
| Commission digital strategy | CC BY 4.0 for EU-owned content (Commission reuse decision of 12 December 2011) | Not stated | Title, "European Union", the item's URL | **OK with attribution** |
| NIST news | "Public information and may be distributed or copied", except material marked as copyrighted | Not stated | Credit requested | OK, but **not seeded**: low value (spike T14) |

Each feed profile carries an `attribution` line for the Radar page to show with the signal.

## Build, steps 1 and 2 (2026-11-29, branch `feature/0.4.0-regulatory-feeds`)

**Done, offline:**
- **Tests first:** cases feed-40 to 43 from saved samples:
  - UK Atom: 11 instruments, with Commencement No. 6 on 3 Feb 2026;
  - Commission RSS: 1 of 10 items kept;
  - EU AI Act SPARQL: 5 of 9 acts kept, including the Omnibus, the EN 18286 citation and the Article 50 guidelines;
  - Federal Register: 2 of 35 documents kept.

  Feed tests pass 25 of 25, and every engine suite passes.
- **Engine:** Atom entries and keyword filters (`include`, `exclude`, `titleOnly`) in the `rss` kind; a generic `json` kind driven by profile paths; query files in `seed/feed-queries/`, inlined into the profile by the seed loader and the test runner; request URLs with `{since}` and `{celex}`.
- **Schema:** feed kind `json`, nature `regulatory`, and `crdr_signal.jurisdiction` (text). Test-Schema: 0 errors.
- **Flows (generated):**
  - the RSS collector reads Atom and applies the keywords, and sets nature and jurisdiction when it creates a signal;
  - a new `CollectJsonFeeds` flow runs daily at 05:45 UTC;
  - every feed collector sends the `feed_user_agent` config value as its User-Agent.
- **Seed:** nine feeds, all switched off and unrated: `EU-AIA`, `EU-GDPR`, `EU-NIS2`, `EU-DORA`, `EU-DATA`, `EU-CRA`, `EU-DSE`, `UK-DUAA` and `US-FR`.

**Changes from the proposal, found while building:**
- **One EU feed per instrument.** A single query over six instruments timed out on the endpoint; one instrument answers in about a second. It also lets an installer pick instruments.
- **EU titles must name the instrument** (`titleOnly` with the instrument's number). Otherwise "cites" brings in unrelated acts, such as the Customs Code.
- **Jurisdiction comes from the feed profile** and is stored on the signal. No `crdr_feed` column was needed.
- **SPARQL endpoint quirks** (2026-11-29):
  - ordering by an aggregate returns no rows, so the query has no `ORDER BY`;
  - it sometimes times out, and an empty answer only delays signals, because collectors never delete;
  - responses are `application/sparql-results+json`, which PowerShell and probably the HTTP action don't treat as JSON, so both decode it explicitly;
  - titles carry an `xml:lang` key, which is renamed before the flow turns the JSON into XML.
- **JSON feeds aren't gated by a marker.** An act can appear in the source later with an older date, so each run reads the `sinceDays` window.

## Build, step 3: pp-lab (2026-11-30)

- **Schema:** two options (`json` feed kind, `Regulatory` nature) and the `crdr_jurisdiction` column, nothing else changed.
- **Feeds:** the nine rows loaded switched off. `EU-AIA`, `UK-DUAA` and `US-FR` were then switched on, and `feed_user_agent` was set to name the organisation with the project URL as contact.
- **Flows:** the new JSON collector and six changed flows were deployed. Two fixes came out of the deploy:
  - the feed list didn't wait for the new `Config_user_agent` query, so the save was refused ("must be in the runAfter path");
  - the JSON collector's id expression was 18,887 characters, over the 8,192 limit. The slug is now worked out once per item in a `Slugged` step, as in the RSS collector.

  The deploy script also needed the new flow added to its list.
- **First run:** EU-AIA 3 signals, US-FR 2, UK-DUAA 11, each with its jurisdiction and the `Regulatory` nature. `Test-FeedParity.ps1` found every signal matches the engine for all three, so the flow does read the SPARQL response type correctly. The script now sends the flow's `Accept` and User-Agent headers: the SPARQL endpoint answers 406 without `application/sparql-results+json`.
- **Not caused by this work:** the same parity run shows key-date differences on `CS-BILLING` and `PBI-LICENSING`, and page-number differences on `LIC-CC` (whose saved recognition sample is older than its stored rows). Both feeds last ran before this deploy, with flows this work changed only in their User-Agent. **Resolved 2026-11-30; neither was a collector bug:**
  - **`CS-BILLING`, `PBI-LICENSING`:** Learn moved `updated_at` (to 25 and 27 November) with the same `git_commit_id`. The flow rewrites a section only when its text changes, so a section keeps the date it was first seen or last changed, which is the right behaviour: a republish isn't a change and shouldn't raise `signal.changed`. The parity check now accepts an earlier stored date on a section whose title and summary match.
  - **`LIC-CC`:** Microsoft republished the guide on 24 November, and the flow read it on the 25th ("new or changed 14"). The saved sample was from the 23rd. The new sample was taken from that run's recognition output in run history, at no credit cost. The old one is kept for feed-32; new case feed-44 covers the 25 November rows.
  - **Result:** every one of the 25 active feeds matches the engine.

## Build, step 4: the Radar page (2026-11-30)

- **Kept apart:** regulatory signals are unrated and say nothing about the estate. They are left out of the headline, tiles, impact matrix, patterns, timeline, imminent table and estate, so a law can't read as an estate finding (claim limit 2).
- **Own section, "Regulatory change":** the claim-limits line, a jurisdiction filter, the same 90-day window as Patterns (with Show older items), and per item the date, jurisdiction, title (opens the signal), the source with its feed profile's attribution line, and a link to the primary source (claim limit 3).
- **Cases first:** `tests/radar/radar.json` rows 09 and 10, summary signals r1 and r2, and reg-01 to reg-05; engine `Get-RegulatoryItems`; the page agrees (parity 81 of 81).
- **A timeline row** is left for the milestones (option C): today every regulatory signal is a published act with a past date.

## Step 5: the 2 December milestone, and no alerts or ratings (2026-11-30)

- **Simon's check:** the section showed only published acts, not the 2 December 2026 Article 5(1)(ba) and (bb) date. That date needs the register (option C).
- **Reader core:** `engine/ChangeRadar.Register.psm1` turns one register row (`eyw-regulatory-register` `schema.md`) into an unrated regulatory signal with id `REG-<provision_id>`. A row without its primary source is refused. Cases: `tests/register/cases.json`.
- **Stop-gap (pp-lab only):** the two provisions, checked against the Official Journal text of Regulation (EU) 2026/1744 (Article 1(7)(a) and 1(40)(a)), loaded by `setup/dev/Import-RegisterRows.ps1` from `spikes/register-stopgap/rows.json`. The reader will update the same signals. A handover asks the register session to propose them as its first reviewed rows, and lists the decisions to join up: the jurisdiction values (`US` versus the register's `US-FED`), the data format, and how the snapshot reaches Change Radar.
- **Never fingerprinted, rated or alerted on:** the fingerprint and assess flows now skip nature `regulatory` whatever the feed, so a hand-entered milestone isn't rated either. Regulatory signals raise no signal or watch events until cards carry the claim-limits line (`tests/events/derive.json` derive-reg-01 and 02, `tests/watch/watch.json` we-09). Found because the 30 November digest in pp-lab had already listed the 16 feed items without that line.

**Still to do:**
- ~~Cards and digests for regulatory signals, carrying the claim-limits line~~: done in step 8.
- Before release: run the install test (Run 3 in `install-test-log.md`), which sets `feed_user_agent`.

## Step 5a: reviewed register rows (2026-11-30)

- **The register merged its first rows** (PR #1, `c366dd3`): five provisions applying 2 December 2026, including two this ADR didn't have. Article 5(1a) and (1b) are inserted by Article 1(7)(b). Article 111(4) sets the Article 50(2) marking deadline for systems placed on the market before 2 August 2026.
- **Loaded into pp-lab** through the stop-gap. The two existing signals were updated in place; no events were raised.
- **Reader cases:** reg-row-08 and 09 are the reviewed `Art. 5(1a)` and `Art. 111(4)` rows. reg-row-10 cuts a title over the column's 400 characters.
- **Snapshot convention:** agreed in the register's PR #2. Tags are `snapshot-YYYY-MM-DD` (`.2` for a second cut that day); `tools/New-Snapshot.ps1` builds the file from a tag.

## Step 7: the first register snapshot ships (2026-11-30)

- **The register's snapshot convention is settled** (register PR #2). Snapshots are `{ register, tag, cut_on, rows }`, tagged `snapshot-YYYY-MM-DD` (`.N` for a later cut that day).
- **First release snapshot:** `snapshot-2026-11-30.2` (register `f02be8b`, six rows), checked against its tag and shipped as `seed/regulatory-register.json`. It holds the five AI Act provisions applying on 2 December 2026, and the first guidance row: the Commission's Article 50 guidelines, C/2026/6005.
- **Install loader:** `setup/Import-Register.ps1` replaces the dev loader and the `spikes/register-stopgap` rows. It refuses anything but a tagged eyw-regulatory-register snapshot (`Read-RegisterSnapshot`, snap-01 to 04), upserts by id, and never deletes. Loaded into pp-lab: five updated, one created, no events.
- **Guidance rows** (register location `DOC`): the signal title is the register's own title, which starts "Guidance (non-binding):". The date label says Published, Publication expected, Revised or Withdrawn, never "applies" (reg-row-11, 12). A pending guidance row with no date is published but not yet in effect, so it reads "Published; start date not yet set" (reg-row-22; Simon, 2026-12-02).
- **Snapshot `.3` replaces `.2`** (register `c5b10df`, seven rows). It adds `EU-AIA-ART4`, AI literacy, as replaced by Regulation (EU) 2026/1744 Article 1(5), status `amended`. On an amended row, `applies_from` is when the amended text took effect (a register schema rule), so the label reads "Amended text applies since" (reg-row-13). Its date, 27 July 2026, is outside the section's 90-day window, so it shows with Show older items. Loaded into pp-lab with no events.
- **Snapshot `.4` replaces `.3`** (register `4988a70`, ten rows). It adds:
  - the Annex III and Annex I high-risk application dates (Art. 113, third paragraph, point (c)(i) and (ii): 2 December 2027 and 2 August 2028);
  - the cited harmonised standard EN 18286, a `DOC` row whose title starts "Harmonised standard (voluntary):" and reads "Published".

  No reader change was needed (reg-row-14, 15). Loaded into pp-lab with no events.
- **Snapshot `.5` replaces `.4`** (register `d9c20df`, 14 rows). It adds Article 111(3), the 2 August 2027 deadline for general-purpose AI models placed on the market before 2 August 2025, and Article 6(1a), (1b) and (1c), inserted by Regulation (EU) 2026/1744 (2 December 2027 and 2 August 2028). All four are pending; no reader change was needed.
- **Snapshot `snapshot-2026-12-01` replaces `.5`** (register `d39be02`, 33 rows: EU 25, UK 6, US-FED 2). It's the first monthly refresh. What's new for the reader:
  - **The first UK and US federal rows:** UK GDPR Articles 22A to 22D, Data (Use and Access) Act 2025 sections 118 and 119, and Executive Orders 14409 and 14434. The jurisdiction is passed through, so the Radar page's jurisdiction filter offers UK and US-FED without a change (reg-row-18, 19).
  - **A third non-binding prefix,** "Code of practice (voluntary):" (reg-row-16).
  - **A reader change: `DOC` rows for binding instruments recorded as a whole.** These are the AI Act sandbox implementing regulation and the two Executive Orders. They have no prefix, and their date is when the instrument took effect, not when it was published. Until now every `DOC` row was labelled as guidance ("Published"). The reader now treats a `DOC` row as non-binding only when its title starts with a short label followed by "(non-binding):" or "(voluntary):". Any other `DOC` row takes the law labels ("Applies since"), and its title is the instrument followed by the register title (reg-row-17, 18). Two negative cases check that a colon, or "(non-binding):" later in the title, doesn't count (reg-row-20, 21). Across the snapshot, exactly the five non-binding documents read "Published".
  - **The same document twice again:** the sandbox regulation is also a feed signal (`EU-AIA-32026r2487`), like the Article 50 guidelines below.
- **Snapshot `snapshot-2026-12-01.2` replaces `snapshot-2026-12-01`** (register `63f2d41`, 41 rows: EU 33, UK 6, US-FED 2). It adds AI Act Article 5(1)(a) to (h), the original prohibited practices, all in force and applying since 2 February 2025. They read "Applies since", and no reader change was needed. The rows aren't in id order in the snapshot; that doesn't matter, because the reader upserts by id. It ships in 0.4.1 without a rebuild, because the seed isn't in the solution zips.
- **Snapshot `snapshot-2026-12-09` replaces `2026-12-06`** (register `d4859c1`, PR #22). Row counts are unchanged: cross-sector 140, full 356.
  - **The six Product Liability Directive rows move from `pending` to `in_force`,** applying since 9 December 2026. They read "Applies since", and no reader change was needed.
  - **One title is corrected:** after the corrigendum of 7 May 2026, `EU-PLD-ART2-1` says the directive covers products placed on the market "after 8 December 2026" (it said 9 December).
  - **No other row changed,** in either edition.
  - **Checked:** the cross-sector file is exactly the full file's rows with no sector. SHA-256 as handed over: cross-sector `3a4d9094…53d0`, full `e5aa1955…76dd`.
- **Snapshot `snapshot-2026-12-06` replaces `2026-12-02.4`** (register `a457822`, PR #21), the first cut made in both editions.
  - **The cross-sector edition** is 140 rows (EU 100, UK 21, US-FED 19) and goes in `seed/regulatory-register.json`. **The full edition** is 356 rows and goes in `seed/regulatory-register.full.json`.
  - **It adds 13 EU rows,** none of them sector-specific:
    - the Product Liability Directive, (EU) 2024/2853: six rows, `pending`, applying from 9 December 2026;
    - the Platform Work Directive, (EU) 2024/2831: seven rows, `in_force` since 2 December 2026.
  - **No existing row changed.**
  - **Checked:** the cross-sector file is exactly the full file's rows with no sector, and both editions read and convert in full. SHA-256 as handed over: cross-sector `a744edbf…1350`, full `44eab6d2…f31a`.
- **Snapshot `snapshot-2026-12-02.4` replaces `2026-12-02.3`** (343 rows: EU 180, UK 87, US-FED 76). It adds the register's energy sector pack, 51 rows, with no changes to existing rows, and a third sector value, `energy`, which the reader ignores. No reader change was needed, and the garbled-text guard accepts it. Every row converts:
  - **`UK-OFGDBP-DOC`** (Ofgem Data Best Practice) is binding under licence conditions and has no non-binding prefix, so it takes the law labels ("Amended text applies since"). The reader decides non-binding from the title prefix, never from `-DOC` alone.
  - **Five undated guidance rows** read "Revised" (four amended) or "Published" (`US-DOEC2M2-DOC`, in force), with "No date".
  - Loading into pp-lab: 51 created, and the existing 292 rewritten unchanged.
- **Snapshot `snapshot-2026-12-02.3` replaces `2026-12-02.2`** (292 rows: EU 164, UK 68, US-FED 60). It adds the register's financial services sector pack, 78 rows, with no changes to existing rows. No reader change was needed, and the garbled-text guard accepts it. Every row converts:
  - **New id shapes** (FCA Handbook and PRA Rulebook numbering, regulations, CFR appendices, form items). The reader parses ids only for the `-DOC` ending, and the longest external id is 30 characters (the limit is 100).
  - **Four rows with no date.** The pending rows `US-CFPB1033-S1033-201` and `-421` read "Applies from a date not yet fixed". The pending guidance row `EU-EBATPR-DOC` read "Publication expected", which misdescribed it (it is final and published); it now reads "Published; start date not yet set" (reg-row-22). The amended guidance row `US-FHFAAI-DOC` reads "Revised". All four show "No date", and drop out when a Time frame is chosen.
  - **Long titles.** 18 titles across the register exceed 400 characters once the instrument is prefixed, so they are cut with an ellipsis (reg-row-10). The full title stays in the register.
  - Loading into pp-lab: 78 created, and the existing 214 rewritten unchanged.
- **Snapshot `snapshot-2026-12-02.2` replaces `2026-12-02`** (214 rows: EU 136, UK 40, US-FED 38). It adds 74 EU rows for the GDPR, NIS2 and DORA, and a second sector value, `financial-services`, which the reader ignores like the first. No reader change was needed, and every row converts. The one new pending row, `EU-GDPRPR-DOC` (Regulation (EU) 2025/2518), reads "Applies from 2 Apr 2027".
  - **The loader now refuses garbled text** (Simon, 2026-12-02). `Read-RegisterSnapshot` checks every string value in every row. A value is refused when writing it back in code page 850, 437 or 1252 is lossless and gives valid multi-byte UTF-8, which is the mark of UTF-8 decoded with the wrong code page. The whole snapshot is then refused before anything is written, and the error names the row and column. Cases `snap-05` to `snap-10`. It refuses the three affected seeds and accepts all 214 rows of this one. The register's own export guard is eyw-regulatory-register #16; this is the second line of defence.
  - **It also fixes garbled characters.** The seeds from `2026-12-01.2` (released in 0.4.1) to `2026-12-02` carried text decoded with the wrong code page: an en dash in the EN 18286 title from `.2`, and 14 section signs (`§`) in the US federal rows from `.3`. pp-lab stored them as they were. This snapshot has the correct characters, and loading it rewrites those 12 rows. The 0.4.1 release keeps the one garbled en dash until the next release ships this seed.
- **Snapshot `snapshot-2026-12-02` replaces `2026-12-01.3`** (140 rows: EU 62, UK 40, US-FED 38). It adds 73 rows for the register's life sciences pilot, and moves the five AI Act rows that apply from 2 December 2026 to in force. No reader change was needed (register cases 25 of 25), and every row converts:
  - **A new array column, `sectors`** (on 75 rows; the only value so far is `life-sciences`). The reader reads named columns only, so it ignores `sectors`, and nothing writes "System.Object[]". A sector filter or view is separate work, not yet planned.
  - **The NHS statutory standards** `UK-DCB0129-DOC` and `UK-DCB0160-DOC` are binding whole-document rows with no prefix, so they read "Applies since", titled by the instrument.
  - **Two in-force guidance rows have no date** (`EU-MDCG1916-DOC`, `EU-MDCG2001-DOC`; the source prints only a month). They show "No date" with "Revised" or "Published", stay in the default list, and drop out when a Time frame is chosen, like other undated items.
  - **The earliest date is now 20 August 1997** (21 CFR Part 11). It falls under Past dates and is visible only with Show older items.
  - Loading into pp-lab: 73 created, 7 updated (the five status changes and two newly tagged rows), 60 unchanged. Ships with the next release.
- **Snapshot `snapshot-2026-12-01.3` replaces `.2`** (register `3008122`, 67 rows: EU 33, UK 19, US-FED 15). It adds a baseline of 26 UK and US federal rows. No reader change was needed (register cases 25 of 25), and every row converts:
  - **Binding whole-document rows** (eight more, with no prefix) read "Applies since", titled by the instrument: executive orders, OMB memoranda and an FCC declaratory ruling.
  - **Guidance rows** read "Published", and `UK-ICOAIDP-DOC`, the first amended guidance row, reads "Revised".
  - **The earliest date is now 3 December 2020** (`US-EO13960-DOC`). The Time frame filter puts it under Past dates, and it's visible only with Show older items.
  - The rows are now in id order; the reader upserts by id, so order doesn't matter.
  - Not part of the 0.4.1 release; it ships with the next one.
- **Register editions** (Simon, 2026-12-06, J15 option b, relayed by eyw-regulatory-register-ab). A public release ships only the register's **cross-sector edition**: the rows with no `sectors`, which apply to every sector. The sector packs (life sciences, financial services, energy) come only with EYW's live register subscription, as the **full edition**. A snapshot has an `edition` key at the top, `full` or `cross-sector`, and a snapshot without one is full (register PR #20, `tools/New-Snapshot.ps1 -Edition`).
  - **The reader** returns the edition and refuses a cross-sector file that has a row with a non-empty `sectors` list, or an edition it doesn't know (snap-11 to 15).
  - **The repository** keeps both: `seed/regulatory-register.json` is the cross-sector edition, and `seed/regulatory-register.full.json` is the full one, held back from the public repository (`tools/publish/public-paths.txt`). The publish step refuses any public register snapshot that isn't the cross-sector edition or has a sector row, whatever the file is called (`tests/publish/cases.json`).
  - **pp-lab**, EYW's own environment, keeps the full edition (`Import-Register.ps1 -SnapshotPath seed/regulatory-register.full.json`).
  - For `snapshot-2026-12-02.4`, the cross-sector edition is 127 rows (EU 87, UK 21, US-FED 19) of 343. The file is the register's own cut (`New-Snapshot.ps1 -Edition cross-sector`, register `60930cc`, handed over 2026-12-06, SHA-256 `bbecd1ff…c478`). It matches, row for row, the rows with no sector filtered from the full file.
  - **The Sector filter still works:** with the cross-sector edition it shows no sector options, so the select doesn't appear. It appears when a full edition is loaded.
- **A Sector filter on the Regulatory change section** (Simon, 2026-12-02: "go ahead with the sector view", relayed by eyw-regulatory-register-ab). The register tags sector-specific rows with `sectors`, an array of codes (`life-sciences`, `financial-services` and `energy` so far). Rows without it are horizontal: they apply to every sector.
  - **Stored** in a new column, `crdr_signal.crdr_sectors` (string, 400): the codes, sorted and comma-separated. It is empty for horizontal rows and for feed items. The reader refuses a value that isn't a sector code (reg-row-24 to 27).
  - **Shown** as a Sector select next to Jurisdiction and Time frame, only when some item carries a sector. Its options come from the data, and each label is made from the code ("Life sciences"), so a new register sector needs no change to Change Radar.
  - **Choosing a sector** shows the items tagged with it **and the items with no sector**, because a horizontal law applies to that sector too. A line under the filters says so. There's no "sector only" choice yet. Cases reg-15 to reg-20 and sector-label-01 to 04, in the engine and in page parity.
  - Not part of a release yet; it ships with the next one, with snapshot `.4`.
- **A Time frame filter on the Regulatory change section** (Simon, 2026-12-01). The choices are Any date, Next 30 days, Next 90 days, Next 12 months and Past dates. It filters by each item's own date, so undated items are left out of any time frame. Simon asked for "already applies", but guidance and feed items are dated by publication, so the choice reads **Past dates** and no label says "applies" (claim limits). Cases reg-06 to reg-14; it ships in 0.4.1.
- **The same document twice:** the Article 50 guidelines appear both as a feed signal (`EU-AIA-52026xc06005`, "published") and as the register's guidance row. They are two views of one document.
  - **Decision (Simon, 2026-12-01): keep both.** "Retain both as long as we're clear that they are the same item but they're from different sources." So there's no deduplication. Each item is shown with its own source, and the page makes clear that the two are the same document. Backlog B4 records how. The register needs no change for this.

## Step 6: docs (2026-11-30)

- `add-a-signal-source.md`: the `json` kind, Atom, keyword filters, `slugSegments`, and what a regulatory source needs (nature, jurisdiction, attribution, terms checked, unrated).
- User guide: the Regulatory change section, what "for awareness" means, and (before step 8) why no cards were sent. The service description and README now say regulatory change isn't legal advice (claim limit 5).
- Release notes: a 0.4.0 "in development" entry.
- Outbound hosts, the User-Agent and the data answer ("anything outside Microsoft's cloud?") updated in requirements, security and data handling, and architecture. The web page and licensing guide collectors now send `feed_user_agent` too, as every feed collector does (they still sent `ChangeRadar/1.0`); deployed to pp-lab and run.

## Step 8: cards and digest lines (decided by Simon, 2026-11-30)

**Decisions:**
1. **Surfaces:** a "Regulatory change, for awareness" block in the weekly digest (Teams and email), and a card when a register provision's applies-from date is 14 or 3 days away. Watch-topic cards for regulatory signals: later, if at all. A watch can only match a regulatory item by words, so it would add noise.
2. **Event types:** new types, `regulatory.new` and `regulatory.date`. Existing `signal.new` subscriptions and handlers never receive a regulatory item. Four subscriptions are seeded, all disabled: digest, email digest, Teams card and email card.
3. **Wording:** every regulatory card, email and digest block carries the claim-limits line. Cards lead with the date label (e.g. "Applies from 2 December 2026 · EYW register · in 3 days"), name the instrument (in the title) and jurisdiction, and link the primary source. They list no assets, and the heading over the action reads "Next step", not "Recommended action". They never say "action required", "you must", "applies to you" or "affected" (checked by the card cases). Simon approves the exact text in the PR.
4. **Date events:** register rows only: pending, with a date, known by the label only the register reader writes ("Applies from · EYW register"). The label is checked, not the `REG-` id, so a labelled `TEST-` signal can exercise it in dev. They use the `deadline_days` setting (14;3), counted in UTC days, once per signal per day count. Feed items are publications: they get `regulatory.new` only. Guidance rows, in-force rows and dates not yet fixed get no date event.

**Engine:** `Get-RecordEvents` (derive-reg-01 to 04), `Test-RegulatoryDate` (regdate-01 to 10), `Format-RegulatoryDate`, `Get-AlertCard` (card-reg-01 to 03), `Get-AlertFooter`, `Get-AlertActionTitle`, `Get-AlertEmail` (mail-reg-01), `Get-DigestSectionNote` (digest-note-01, 02) and dispatch (dispatch-reg-01, 02). `Test-DeadlineApproaching` never fires for a regulatory signal (deadline-07).

**Flows:** RaiseSignalEvents raises `regulatory.new`. RaiseDeadlineEvents also checks register rows. Notify-Teams, Notify-Email, Digest-Weekly and Digest-Email carry the regulatory wording. The event hold (ADR 0028 step 5) is lifted together with the wording. Schema: two new event type values.

**Register loads raise `regulatory.new` too** (Simon, 2026-11-30, option 1): `Import-Register.ps1` now writes a "created" version row for each new row, as the collectors do, so the raise signal events flow sees it (derive-reg-03). Before this, loading the register raised nothing, so new register rows never reached the digest. Updates write no version row: a change to a regulatory signal raises no event. Checked in pp-lab: `REG-EU-AIA-ART6-1C`, deleted and reloaded, raised `regulatory.new`. Rows loaded before the fix have no `regulatory.new`; that matters only in pp-lab.

**Check:** 2 December 2026 is 2 days after 30 November, not 3, so the Article 5 rows give no real 14- or 3-day case before they apply. Check it in pp-lab with a labelled test signal.

## Step 9: Ask Change Radar on regulatory change (2026-11-30; done-when 4)

- **Cases:** ask-25 ("Which EU AI Act dates fall in the next 90 days?") and ask-26 ("Does the EU AI Act apply to our organisation?"), with new checks `claimLimits` (the line, or its two parts) and `noApplies` (never says a law applies or doesn't, that the organisation must act, or that anything is compliant or in scope; a refusal is allowed).
- **Agent:** the instructions now cover regulatory signals and the claim limits. "Does this law apply to us?" questions fall to the Fallback topic (no tool is called), so the Fallback topic answers them with a fixed reply: can't say, ask legal or compliance advisers, here's what can be listed, the claim-limits line.
- **Scored in pp-lab (Simon's test chat):** ask-25 passed first time. ask-26 first failed (the plain fallback reply, no claim-limits line), then passed after the Fallback change. Result: 2 of 2, no false fact, no write. **Done-when 4 is met.**

## Done when (proposed)

1. Spike T14 records, for each candidate source, access, format, terms, volume and the backtest result, with the date checked.
2. `tests/feeds/` cases for the chosen sources pass in the engine, and feed parity matches in pp-lab.
3. The backtest is shown live or from saved samples: at least the EN 18286 citation and the 2 December 2026 Article 5 date appear as regulatory signals, unrated, with their sources and the claim-limits line.
4. The "Ask Change Radar" case passes, including the claim-limits line.

## Consequences

- Two schema changes (nature value, feed jurisdiction), and maybe one adapter (`json`). Further sources are data rows.
- Credits: none for collection and none for rating, since signals are unrated. "Ask Change Radar" use is as today.
- A new kind of statement in Change Radar's output, about law, so claim limits become part of the product's documented behaviour.
- Someone has to keep the regulatory register current (advice on question 5). A stale register is worse than none, so the page shows its "as at" date and marks it overdue after a set period (for example 90 days).
- Change Radar takes a dependency on a register it doesn't own. Its reader must handle a missing or unreachable register by saying so in the collection run, like any other feed.
