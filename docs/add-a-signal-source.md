---
title: Change Radar
subtitle: Adding a Signal Source
document: CR-SRC-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: The maintainer adding a new public source of change signals
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---
# Add a signal source

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=add-a-signal-source) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=add-a-signal-source)

How to add a new public source of change signals to Change Radar, such as a Learn page, a release-notes page, an RSS or Atom feed, or a JSON API, without writing a new flow. This follows ADR 0014: sources are data (a `crdr_feed` row and a feed profile), and one generic collector per kind reads them.

Allow about an hour for a source that fits one of the six kinds. A source that doesn't fit needs its own adapter: see "When none of the kinds fits" at the end.

## Before you start

- Work in your development environment. Nothing here touches the tenant beyond reading a public URL.
- The source must be **public** and must **not need sign-in**. Community sources ship with `active = false` until someone has reviewed them.
- Have the engine tests passing: `pwsh -File engine/Invoke-FeedTests.ps1`.

## 1. Decide the kind

| Kind (`crdr_feed.crdr_kind`) | Use it for | One signal per | Example in `seed/feeds.csv` |
|---|---|---|---|
| `learnpage_tables` | a Learn page whose table lists dated rows, such as retirements or lifecycle states | table row | `ML-CS`, `ML-CSM`, `ML-PR` |
| `learnpage_sections` | a Learn page of dated sections, each listing items, such as release notes | item in a section | `M365RN` |
| `rss` | an RSS 2.0 or Atom feed | feed item | `CSBLOG`, `UK-DUAA` (Atom) |
| `webpage_sections` | an undated page edited in place (a Learn licensing page), a page whose sections hold dates in their text (the deprecations page), or an event's Book of News | heading section | `CS-BILLING`, `PP-CHANGES`, `BON-IGNITE26` |
| `pdf_changelog` | a PDF with a change log table at the end (a licensing guide) | change log row | `LIC-CS` |
| `json` | a JSON API, or a SPARQL endpoint that answers in JSON (ADR 0028) | item in the response | `US-FR`, `EU-AIA`, `AZ-AI` |

Then choose the **horizon rule** (`crdr_horizonrule`), which says how a signal's date places it on the radar:

- `lifecycle`: the date is when something happens, such as a retirement. Future dates are Imminent or Future, and past ones are Shipped.
- `released`: the date is when something shipped. The signal is Now on the day and Shipped after it.
- `published`: the date is when it was written, such as a blog post. These are informational and never need action.

Learn pages are watched by their `git_commit_id`. A collector only reparses a page when that id changes, and records it as the feed's marker. RSS feeds are **forward-only**: the marker is the newest item date seen, because Microsoft's CDN can serve stale copies of a feed (observed 2026-11-22). An item older than the marker is never re-added. JSON feeds are **not** gated by a marker: an act can be added to a legislation database later with an older date, so each run reads the profile's `sinceDays` window, and the upsert writes only what is new or changed.

**If a page moves** (ADR 0038): `learnpage_tables` and `learnpage_sections` collectors follow up to 3 redirects, only over `https` on the same site, and the collection run notes `address redirects to <address>`. `webpage_sections` and `rss` collectors don't follow: they read whatever headings or items they find, so the wrong page or feed would look like new changes. Their run fails and names the new address. A `json` collector doesn't follow either: its run fails with the HTTP status and doesn't name the new address, so open the old one to find it. Either way, put the new address in `seed/feeds.csv`. Signals keep their ids, so nothing is raised twice.

## 2. Write the row and the profile

Add one row to `seed/feeds.csv`:

| Column | Notes |
|---|---|
| `key` | Short and unique, upper case, such as `PPRN`. It prefixes every signal's external id, so never change it after the first run. |
| `name` | What people see, in British English. |
| `kind`, `horizon_rule` | From step 1. |
| `url` | The public page or feed. |
| `products` | Semicolon-separated product names for the signals, such as `Microsoft Copilot Studio`. |
| `active` | `false` until step 5. |
| `profile` | The profile file name in `seed/feed-profiles/`, usually `<key>.json`. |
| `description` | One line, with the ADR or reason. |

Then write the profile, `seed/feed-profiles/<key>.json`. The keys it can use depend on the kind:

**`learnpage_tables`**
- `surface`: where the change happens, used in titles ("retires from *prompts in Copilot Studio, Power Automate and Power Apps*").
- `retiredWithinDays`: rows already retired more than this many days ago are skipped.
- `tables`: one entry per table shape:
  - `requires`: the header texts that identify the table. Tables are matched by their headers, never by position. Every table that has them is read, so a list the page splits into several tables is read whole (from 0.6.0; before that, only the first such table was read). 0.6.0 left three limits here (ADR 0013, addendum of 23 December 2026). From 0.6.1 the engine and the collector treat each in the same way (ADR 0044; tested in memory). In a test environment, 0.6.1's upgrade trial ran the collector on the three Learn table feeds: two stored their count, and the third gave the heading gap described below. 0.7.0's upgrade trial ran it again, and all three stored their count, the third reading its heading's month with no day (install test, run 9, step 7). The other cases haven't been seen in a live environment:
    - **A model listed in two matching tables** is taken once, from its first row in scope in page order: a row retired longer ago than `retiredWithinDays` is passed over.
    - **`dateFrom: "heading"`** gives each table its own date: with a `headingPrefix`, from the nearest place the prefix appears before that table; without one, from the nearest `h2` or `h3` heading before it. A heading holds a date where an English month name is followed by a day of one or two digits, a comma and a four-digit year ("March 1, 2027"), or, with no day, by a four-digit year ("March 2027"), which is read as the first of that month and is due in that month: the rows don't count as retired until the month ends (from 0.7; ADR 0044, item 5). A table whose heading holds no such date gives the gap `page shape changed: no date in the heading before the table`, and its rows aren't read; other matching tables are. As for any `page shape changed` gap, the page isn't recorded as read, the gap repeats each day, and the feed is reported as stopped after 48 hours (step 6), until the heading holds a date again or you correct the profile. `-AcceptEmptyPage` doesn't clear it. Use it only where the heading holds one date: the engine and the collector take the first month of the year that the heading names, not the first in the text, so "December 2026 – January 2027" gives 1 January 2027, and a heading that names another month before the dated one ("May or June 2027") gives the heading gap (from 0.7; ADR 0044, item 5).
    - **A model or date column the profile names but the table doesn't have** (Microsoft renamed it, say) gives one gap for that table, `page shape changed: no column '<name>' in a table with headers …`. That table's rows aren't read; other matching tables are. As for any `page shape changed` gap, the page isn't recorded as read, the gap repeats each day, and the feed is reported as stopped after 48 hours (step 6).
  - Two limits remain. A date cell that is there but can't be read as a date: the engine gives the gap `unreadable date` for that row and reads the rest, but the collector's run fails for that feed, which is reported as any failed run is. And a column other than the model and the date (`status`, `replacement` and so on) that the page no longer has: the rows are read without it, and nothing says so.
  - `columns`: which header holds `model`, `date`, `status`, `replacement` and so on.
  - `status`: a fixed status when the table has no status column.
  - Optional: `dateFrom: "heading"` with `headingPrefix`, when the date is in the heading above the table; and `split`, when one cell lists several items.
- `fingerprintScope`: facets added to every rule fingerprint, such as `{"resource_type": ["prompt"]}`.
- `migrationNote` (model feeds): one sentence on what Microsoft does on the date, added to rating and deadline cards.

**`learnpage_sections`**
- `sinceDays`: only sections dated in the last N days.
- `areas`: section areas in scope; `areaProducts` maps an area to a product name.
- `titleKeywords`: an item outside those areas is still kept if its title contains one of these words.

**`rss`** (RSS 2.0 and Atom)
- `label`: a short label shown with each signal, such as `Blog`.
- **Atom:** read as is. An entry's link is the one with no `rel`, else `rel="alternate"` of type `text/html`, else the first. Its date is `published`, else `updated`; its summary is `summary`, else `content`.
- `slugSegments`: how many trailing path segments of the entry id (Atom) or link make the signal id. The default is 1; legislation.gov.uk needs 3 (`uksi/2026/82`), so instruments from different years don't collide.
- **Keyword filters** (also for `json`):
  - `include`: keep an item only if its title or summary contains one of these words or phrases (case ignored). Leave it out to keep every item.
  - `titleOnly`: `true` to look for `include` words in the title only. Use it for legislation, where a summary can mention a law in passing.
  - `exclude`: drop an item whose title or link contains one of these, such as `correction slip` or `/events/`.

**`json`** (ADR 0028, spike T14)
- The row's `url` is the request. `{since}` in it becomes today minus `sinceDays` (yyyy-MM-dd).
- `sinceDays`: the window each run reads (default 90).
- `items`: the dotted path to the list of items in the response, such as `results` or `results.bindings`.
- `fields`: the dotted path, within one item, to its `id`, `title`, `date`, `link` and `summary`. A date-only value stays a date; one with a time is read as UTC.
- `linkPrefix`, `summaryPrefix`, `summarySuffix`: text put before the link, and around the summary.
- **SPARQL:** `queryFile` names a file in `seed/feed-queries/`, and the row's `url` ends in `query=`. The loader puts the query into the profile. `{celex}` in the query becomes the profile's `celex`, and `{since}` the window start. Lines starting with `#` are left out. Keep `ORDER BY` out of the query: the EU endpoint returned no rows with it (observed 2026-11-29).
- **The response:** the collector also reads media types it doesn't treat as JSON, such as `application/sparql-results+json`.
- **A rated example that ships switched off:** `AZ-AI`, Azure updates on AI services (from 0.6.0; ADR 0042). Its items are fingerprinted and rated, and each rated item costs AI credits, so its row has `active` = `false` and the installer chooses. Its request filters by Microsoft's "AI + machine learning" category and by `{since}`, and its profile's `exclude` leaves out items with Databricks in the title. Its address was observed, not documented by Microsoft (`docs/decisions/verified-facts.md`, checked 2026-12-22).

**`webpage_sections`** (ADR 0018, ADR 0019, spike T11)
- **Which page and marker:**
  - `marker`: `git_commit_id` (Learn) or `dateModified` (a page's `ld+json`, as on the Book of News).
  - `contentStart` and `contentEnd`: plain text that bounds the content, usually `<main` and `</main>`.
- **Which sections count:**
  - `unit`: `all` (every section, for Learn pages) or `leaf` (only the deepest headings with a body, for the Book of News).
  - `minChars`: the shortest section body, in characters of HTML.
  - `skipTitles`: headings that are page furniture, such as `In this article`, `Feedback` and `Try Instant Summaries`.
  - `scopeHead` and `scopeBody`: up to 12 words each. A section is in scope when its heading path or its body contains one. Leave both out to keep everything.
- **How signals look:**
  - `idFrom`: `title` or `path` (the parent headings and the title). Use `path` when titles repeat across the page.
  - `titlePrefix`, `label`, `keydate` (a fixed date; otherwise Learn's `updated_at`), `confidenceLabel` and `nature`.
- **Dated sections** (ADR 0035, the Power Platform deprecations page, `PP-CHANGES`):
  - `unit: "h2"`: a section runs to the next `h2`, so its `h3` and `h4` parts stay in its summary.
  - `keydateFrom: "body"`: each section is dated by the latest date in its text ("November 15, 2026", or "April 2026" read as the 1st), with a lifecycle horizon.
  - `keepWithinDays`: leaves out undated sections and those whose latest date is older than this.
  - `actionRequired`: `true` marks every signal from the feed as Action required.
- **Summary and changes:** the summary is the section's HTML, and the Readable summary flow makes the text. A changed section updates its signal, which raises `signal.changed`.
- **Unrated:** set `unrated` to `true` in `seed/feeds.csv` when the source's signals shouldn't go to the LLM.
- **First run:** a feed's first run is silent: no version rows, so no events or cards.

**`pdf_changelog`** (ADR 0019, spike T12)
- `guideName`, `label`, `nature` and `confidenceLabel`.
- `rowAlign`: `top` when the cells line up with the top of the date cell, or `middle` when the date sits in the middle of the row (the Power Platform guide).
- **How it reads the guide:** it follows the fwlink's `Location`, HEADs the PDF, and runs AI Builder text recognition only when `Last-Modified` changes.
- **How rows are rebuilt:** from the "Appendix X: Change Log" page to the end. Columns come from the Page, Change, Action and Date header positions, and a row ends at its date cell.
- **Saved recognition output:** keep the output (trimmed to the change log pages) in `tests/feeds/samples/licensing-guides/`. Parity uses it, because reading again costs credits.

**A regulatory source** (ADR 0028), such as a legislation database or a regulator's news, also needs:
- **Profile:** `nature: "regulatory"`, `jurisdiction` (the register's codes: `EU`, `UK`, `US-FED`), and an `attribution` line the Radar page shows with each item.
- **Row:** `unrated` = `true`, `horizon_rule` = `published`, `active` = `false`.
- **Terms checked first:** read the source's terms for reuse and automated reading, and record them in ADR 0028's terms table. A source with no reuse licence isn't added.
- **A named User-Agent where the terms ask for one** (legislation.gov.uk does): the installer sets `feed_user_agent` ([`configure.md`](configure.md)).
- **What Change Radar does with it:** regulatory signals are never fingerprinted or rated. They appear in the Radar page's Regulatory change section and, if their subscriptions are switched on, in the digest's Regulatory change block and in date cards (ADR 0028 step 8), always with the line "Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you."
- **Primary sources only:** official legislation, the official journal or the regulator itself, never a law firm's tracker or the news.

If every signal from the source belongs to one theme, or has a fixed nature (such as a retirement that Microsoft migrates automatically), add a row to `seed/theme-rules.csv`. The columns are `match` (`feed`), `value` (the key), `theme` (from `seed/themes.csv`), an optional `nature` and a `description`. A rule wins over the LLM's rating. Leave the source out of the rules if its signals vary.

## 3. Capture a sample

Save the page or feed as it is today into `tests/feeds/samples/` (or `tests/models/pages/` for model tables), for example `tests/feeds/samples/<key>.html`.

- Keep it as fetched. Don't tidy the HTML: the oddities are what the tests protect against. For example, the release notes once had an item whose title was not the first bold text (test `feed-10`).
- Public Microsoft pages hold no tenant data, but check anyway. Remove anything that names a person or an organisation.

## 4. Write the expected cases first

Add cases to `tests/feeds/cases.json` **before** turning the feed on (tests before rules). Each case names the feed, the sample and what the engine must produce:

```json
{ "id": "feed-11", "note": "What this case protects", "feed": "PPRN", "sample": "samples/pprn.html",
  "expect": { "count": 12, "gaps": [],
    "signals": { "PPRN-some-item": { "title": "...", "keydate": "2026-12-01", "horizon": "imminent", "actionrequired": false,
                                     "datelabel": "...", "products": "...", "url": "..." } } } }
```

- Check the **count** against the page by eye, and list at least two signals in full: one ordinary, and one edge case (a missing date, a cell with two items, a retired row).
- A Learn page without the expected tables or dated sections gives the gap `page shape changed: …`, and the page isn't recorded as read, so the gap repeats each day until you fix the address or the profile.
- From 0.6.1 a `learnpage_tables` case can give the count the feed stored at its last read, as `"options": { "lastInScope": 5 }`, and expect the count this run would store, as `"inScope": 3` (or `null` when the run leaves it alone). Add a case for the page with a column renamed, and one for the page with nothing left in scope (ADR 0044; cases `feed-51` and `feed-53` to `feed-71` are examples). `pwsh -File engine/Invoke-FeedFlowTests.ps1` then runs the generated Learn tables flow on every such case, in memory, and compares it with the case and with the engine.
- Add a **near miss**: a row or item that must not become a signal (out of scope, too old, the wrong table). An RSS feed has none, because every item is a signal; its "must not happen" is an old item coming back, which the forward-only marker prevents and the parity check in step 6 shows.
- For a model source, also add lifecycle fingerprint cases to `tests/models/models.json`. Every model spelling on the page must map to a row in `seed/vocabulary.csv` (`allMapped`, expected gaps 0). An unknown model is a gap, never a guess: add the model with its spellings to the vocabulary.

Run `pwsh -File engine/Invoke-FeedTests.ps1` (and `Invoke-ModelTests.ps1` for models). Fix the **profile** until the cases pass. Change the engine only if the source needs something no profile key can express, and then add a case for the new behaviour as well.

## 5. Turn it on in your development environment

1. Set `active` to `true` in `seed/feeds.csv`. That records your intent for future installs.
2. Load the feeds: `pwsh -File setup/Import-Feeds.ps1 -EnvironmentUrl <url> -ExpectedEnvironmentName '<name>'`, then again with `-Apply`. It upserts by key and writes the profile JSON into `crdr_feed.crdr_profile`.
   - By default a **new** feed is created switched **off**, whatever the seed says (`-UseSeedActive` takes the seed's `active` column for new feeds), and an existing feed's on or off state is never changed. Both are installer choices. To switch it on, run the import again with `-Activate <key> -Apply` (or `-Deactivate <key>` to switch one off).
   - From 0.6.0, when a Learn page feed's profile changes, the import clears the feed's marker, so its next run reads the page again even if the page hasn't changed. The collector still skips a row it already holds for the same date, so a profile change that only rewords a row shows once that row's date changes.
3. No flow changes are needed: the collector for its kind picks the row up on its next daily run (Learn tables 05:15, Learn sections 05:20, RSS 05:25, web page sections 05:35, licensing guides 05:40, JSON 05:45 UTC). To run it now, use `setup/dev/Invoke-FlowRun.ps1` with the collector's workflow id.
4. If you added a theme rule, the assess flow applies it at 06:30 UTC. To apply it now: `pwsh -File setup/dev/Test-RuleThemes.ps1 -EnvironmentUrl <dev url> -Backfill`.

## 6. Check the first run

- **Collection run:** the feed's row in the Collection runs view shows the item count, and lists any **gaps** (unmapped models, tables not found). A gap is a reason to fix the profile or vocabulary, never to ignore it. From 0.6.0 the Check sources flow also watches every feed that's switched on: one that goes 48 hours (by default) without a good run is reported as stopped, on the Radar page and, if those subscriptions are on, by card or email (`collection.stopped`). A run that says `page shape changed` isn't a good run.
- **A Learn tables feed that reads nothing (from 0.6.1, ADR 0044):** each feed remembers how many rows were in scope the last time it read its page (the feed row's `crdr_lastinscope` column, "In scope when last read"; no view or form in the app shows it yet). When a later run reads the page, finds no fault of its own in any table, and has nothing in scope where it had some before, it records `page shape changed: nothing in scope (N when last read)`, and the feed is reported as stopped like any other. If the page really has nothing due, accept it: `pwsh -File setup/Import-Feeds.ps1 -EnvironmentUrl <url> -ExpectedEnvironmentName '<name>' -AcceptEmptyPage <key>`, then again with `-Apply`. That sets the stored count to 0, so the next run is a good one. A feed that has never read a row is never flagged this way.
- **Parity:** `pwsh -File setup/dev/Test-FeedParity.ps1 -EnvironmentUrl <dev url> -Feed <key>` compares the stored signals with the engine on today's page. It must report no differences. For an RSS feed, a retry may be needed if the CDN served a stale copy.
- **Model sources:** `pwsh -File setup/dev/Test-ModelFingerprints.ps1 -EnvironmentUrl <dev url>` checks the rule fingerprints. Then `Test-ExposureParity.ps1` checks the exposures after the 06:00 match.
- **Look at it:** open two or three of the new signals in the app. Check that the title reads well, the date and horizon are right, and the readable summary makes sense.
- **Readable summaries:** `pwsh -File setup/dev/Test-ReadableSummaries.ps1 -EnvironmentUrl <dev url>` must report no differences. A new source can bring HTML the readable text doesn't yet handle. For example, the Power Platform blog uses numeric entities such as `&#8217;` for a curly apostrophe. Add a case to `tests/text/readable.json`, extend the table in `engine/ChangeRadar.Text.psm1` (the flow takes it from there), regenerate and deploy the flows, then rewrite the stored text with `-Rewrite`.

New signals raise `signal.new` events, which go into the Monday digest. A new regulatory signal raises `regulatory.new` instead, never `signal.new`: it goes only to the digests' Regulatory change block, if those subscriptions are switched on. A changed regulatory signal raises no event. (`regulatory.date`, the date cards, is raised by the daily check of the EYW register's provisions, not by a feed.) Ratings and fingerprints follow on the next daily runs, within the per-run caps (`rating_max_per_run`, `fingerprint_max_per_run`).

## 7. Record it

- If the source needed a decision (scope, a new kind of profile key, a theme rule), add a short note to the relevant ADR, or a new one in `docs/decisions/`.
- Commit the row, the profile, the sample and the cases together.

## When none of the kinds fits

Some sources fit none of the kinds: a page that needs a different reading, an API whose items aren't one list, or a service that needs a token. These need their own adapter (ADR 0014, option A):

- an engine function in `engine/ChangeRadar.Feeds.psm1`, written against expected cases first;
- a collector flow generated by `solutions/design/flows/New-CollectorFlows.ps1`, and a parity check;
- for an authenticated source, the permissions it needs, recorded in `docs/governance/permissions-and-data.md` and agreed before anything is created.

Once this runbook has been used twice for real, it becomes a Claude Code skill (`add-signal-source`; ADR 0014, point 8).
