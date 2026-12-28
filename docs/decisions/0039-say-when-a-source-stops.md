# 0039: Say when a source stops

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0039-say-when-a-source-stops) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0039-say-when-a-source-stops)

Date: 2026-12-15. Status: **Accepted** (Simon, 16 December 2026: "merge 101", after a merge request that named these choices; recorded on the pull request). Written as a design, and built for 0.6.0: see "Built so far" at the end.

## Context

Feed `M365RN` failed every morning from 9 to 15 December 2026, in two environments. Change Radar recorded each failure and told nobody. It was noticed from a Power Automate email about failing flows.

A source that has stopped looks the same as a quiet week: no new changes. That's the one thing a change radar shouldn't leave unsaid.

What exists today:
- **Every collector writes a collection run** (`crdr_collectionrun`), with any failure in its name or its gaps. Someone has to open the list to see it.
- **`Test-Install.ps1` reports failures** (ADR 0038), when someone runs it.
- **The runbook asks an admin to look** at collection runs.
- **Alerts** go out through events, subscriptions and handlers (ADR 0011). No event covers Change Radar's own health.

## Decision

1. **A new core flow, "Check sources", runs every 4 hours,** at 02:00, 06:00, 10:00, 14:00, 18:00 and 22:00 UTC, with the minute set. It reads and writes only Change Radar's own tables, through the Dataverse connection that's already there. It uses no AI prompt and needs no new connection.
2. **"Source" means everything `Test-Install.ps1` expects to run:** each feed that's switched on, service health, Message Center, roadmap, estate inventory, horizons, fingerprint, match and assess, and Dataverse detail if `detail_environments` is set.
3. **A new table, `crdr_sourcestatus`, holds one row for each source:** its state, when it was first watched, its last good run, its latest error, when it stopped, when it was last reported and when it was last checked. The row is removed when the source is no longer expected (a feed switched off or deleted, or Dataverse detail once `detail_environments` is emptied), so switching it on again starts a new count. Nothing records this today: the collectors update the feed's own row on every run, so its last change says nothing about when it was switched on.
4. **A source has stopped when it has gone too long without a good run,** counted from the start of its last good run or from when it was first watched, whichever is later:

   | Sources | Limit | Judged | Reported |
   |---|---|---|---|
   | Service health (every 15 minutes), Message Center (hourly) | 6 hours | At every check | 6 to 10 hours after the last good run |
   | Everything else (daily) | 48 hours | At the 10:00, 14:00, 18:00 and 22:00 checks, once the morning's runs have finished | Usually on the second failed morning; on the third for a source first watched overnight |

   - A missing run counts the same as a failed one, so a flow that's switched off or never starts is caught too.
   - A run is **good** unless its name or gaps say it failed, by the same rule as `Test-Install.ps1`, or say `page shape changed`: that run succeeds but reads nothing.
   - A feed that followed a redirect is good. It still works, and `Test-Install.ps1` already warns about it.
   - A new install counts from the first check, not from when the solution was imported.
   - If the checks themselves have paused for more than 8 hours, every count starts again, so switching the flows back on after a week doesn't report every source at once.
   - Recovery is judged at every check: one good run clears the row.
   - `M365RN` would have been reported on 10 December.
5. **One event for each check, not one for each source:** `collection.stopped`, listing every stopped source with its last good run and its latest error. An expired reader certificate, for example, stops several sources at once, and that should be one card.
6. **It's raised when any source stops that was working at the last check, and otherwise 7 days after the last event while any is still stopped.** A source that recovers and stops again counts as newly stopped. There's no message when a source recovers.
7. **It reaches people as a Teams card or an email,** through one new subscription to Notify-Teams and one to Notify-Email, as for the other alerts. Both arrive switched off. An existing install upgrades Core and Handlers, loads the subscriptions with `Import-MatchingData.ps1`, then switches them on with `Set-Handlers.ps1`. The upgrade steps will say so.
8. **The Radar page says so too,** above **Needs you** on Keep running: "2 sources have stopped", with a link to the list. It reads `crdr_sourcestatus`, so it clears at the first check after a source recovers. If the newest check is more than 8 hours old, it says that instead. An install without alerts still sees both.
9. **The two limits are settings:** `source_stopped_hours` (48) and `source_stopped_hours_polled` (6).

## Alternatives

- **Rely on Power Automate's own email.** It's how this failure was found, six days late. It counts failures by flow and not by feed, and it can't report a run that never started.
- **Have each collector raise its own event when it fails.** No new flow, but it can't report a run that never happened, and a brief fault would send a card each time.
- **Alert on the first failed morning.** Faster by a day, but a public site can fail for one morning and recover. Cards that clear themselves teach people to ignore them.
- **Check once a day.** Simpler, but service health could be down for more than a day before anyone heard, and incident alerts depend on it.
- **Keep no state, and compare with the last event.** No new table, but it can't tell a feed that was just switched on from one that has stopped, or a second failure from the first.
- **Schedule `Test-Install.ps1`.** It needs a machine, a sign-in and more rights than a flow.
- **Say it only in the weekly digest.** Up to a week late.

## What it doesn't cover

- **If the Dataverse connection fails,** nothing in Change Radar can run, so no card is sent. The page shows that the checks have stopped.
- **If the Teams or Outlook connection fails,** the card or email isn't sent. The page still shows the stopped sources.
- **A short outage of service health or Message Center,** under 6 hours, isn't reported.
- **A web page feed whose content markers are missing, or a licensing guide whose change log isn't found,** also reads nothing. Today each records that gap once and then looks healthy, as Learn pages did before ADR 0038. Making those gaps repeat is a separate change to the collectors.
- **A source that runs but returns too little** isn't detected.
- **A good run started by hand** late in the day can move the report to the third failed morning.
- **A matching or rating run still going at 10:00,** the morning after a failed one, is reported as stopped. It clears at the next check. These runs start by 06:30 and took under 40 minutes in both test environments. Once #118 is merged, the rating run waits up to two hours for that morning's matching run: its run still starts at 06:30, but the rating itself can begin as late as 08:30 (Claude's note, 22 December 2026).
- **The event flows and handlers** don't write collection runs. `Test-Install.ps1` still reports handler failures.

## Consequences

- **Core:** one new table (21), one new event type and one more flow (21). The Reader, User and Viewer roles need read on the new table, and Admin needs full rights, as for the others. **Handlers:** the card and the email need a layout for the new event; without one, it would show as a deadline. **Seed:** two subscriptions and two settings. **Page:** a new line and a new query.
- **`Set-Handlers.ps1 -On` switches on every subscription of a handler,** including any an admin had switched off. The upgrade steps will say so, and the script doesn't change.
- **Cases first** (`CLAUDE.md`), then an engine function that `Test-Install.ps1` and the parity check share, then the flow. The cases include:
  - one failed morning (no event) and two (event);
  - a morning run still in progress at 10:00, after a good morning (no event) and after a failed one (event);
  - the checks paused for a week, then switched back on;
  - a feed first watched at 14:00 and at 02:00;
  - a feed switched off, and one switched on again after a month;
  - a missing run, a changed page shape and a followed redirect;
  - a new install whose flows are switched on days after import;
  - several sources stopped at once;
  - a source that recovers and stops again within 7 days;
  - a second source stopping while the first is still stopped, and day 7 with no change;
  - service health stopped for 5 hours and for 7.
- **Documents:** `spec.md` §12, `architecture.md` 6.4, `configure.md`, `permissions-and-data.md`, the runbook, the troubleshooting guide, the technical reference and the schedule figure.

## Done when

In pp-lab, a feed pointed at an address that fails raises no event after one failed morning and one event after the second. The card arrives, and the Radar page shows the source. After the address is restored and the feed has run, the next check clears the page and raises nothing.

## Addendum, 2026-12-16: an incomplete estate run isn't a good run (ADR 0040)

ADR 0040, accepted on 16 December 2026, adds one detail here (Claude's, not named in the merge request). Once it's built, an estate run whose name starts with `INCOMPLETE` isn't a good run under decision 4, so two in a row are reported. That narrows "a source that runs but returns too little isn't detected": for the estate inventory, some of those cases will be.

## Built so far (Claude's note, 2026-12-22; it can change)

This note records what the 0.6 build made and the details the build settled. The details are Claude's proposals, not Simon's decisions.

- **Built:** the engine (`engine/ChangeRadar.Sources.psm1`, cases in `tests/sources/sources.json`), the table `crdr_sourcestatus`, the event type `collection.stopped`, the Check sources flow (generated, `CheckSources.json`, every 4 hours from 02:00 UTC), the card and email, two subscriptions that ship disabled, the line and table on Keep running, a check in `setup/Test-Install.ps1`, and the two settings.
- **Tested in memory:** the flow gives the same rows and events as the engine on every case (`engine/Invoke-SourceFlowTests.ps1`), and the page's line matches the engine's (`Test-RadarPageParity.mjs`).
- **In pp-lab, 22 December 2026:** the table, the roles, the settings, the two subscriptions (disabled) and the flow were deployed. The flow, run once by hand, took 14.6 seconds and wrote 35 source rows, none stopped. `Test-Install.ps1` reported the same. The Reader role there was given read on the new table (`New-ReaderIdentity.ps1`, which changes the role only in a development environment). In an installed environment the role is managed and arrives with the solution, so the release export has to carry that privilege; an upgrade then needs no step of its own. The event was tried the same evening: with the daily limit set to 1 hour for one check, 32 sources counted as stopped and one event was raised, naming the first three "and 29 more" and carrying the first 20 in the engine's order. No card went out, as both subscriptions are off. With the limit back at 48 hours the next check cleared all 32 and raised nothing. The card and the email have not been sent for real, and the test under "Done when" is still to do: it needs two failed mornings and the page.
- **Proposed details:**
  - A source counts as stopped when the time since its last good run (or since it was first watched, if later) reaches the limit. A daily source is only newly judged from the 10:00 check onwards; one already stopped stays stopped overnight.
  - The reminder goes out when 167 hours (7 days less 1 hour) have passed since the last event, so the same check a week later sends it.
  - Runs are read back as far as the longer limit plus 24 hours. The latest error is the name and gaps of the newest run that wasn't good, or "No run was recorded."
  - The state is a yes or no column, `crdr_stopped`.
  - Names on screen: Service health, Message Center, Roadmap, Estate inventory, Horizons, Fingerprinting, Matching, Rating, Dataverse detail, and each feed's own name. "Since" is the earliest of the stopped sources' start points (for each, the later of its last good run and when it was first watched). One source reads "1 source has stopped:". More than three are listed as the first three "and N more".
  - The card's and email's wording, which the mock-up doesn't show. The card describes the first five sources and the event carries the first 20. The sources' lines follow one another with no break between them.
  - Times are shown in UTC. The table shows the run's own error text, not a plain-English explanation.
  - The Check sources flow records no collection run of its own, and stopped sources aren't in the weekly digest.
  - The table's set name is `crdr_sourcestatuses`, as pp-lab confirmed.
  - No line shows before the first check has run, or when the table can't be read. The table opens in place under the line; the mock-up links to a section of its own. A source with no good run shows "None seen".
  - Stopped sources are listed by name in lower case, then by key, character by character. The engine, the flow and the page use that one order.
  - The event is named `collection.stopped | <new or reminder> | <names>`, and carries the first 300 characters of each latest error. The card lists the sources under "Affected:", and the card and the email still show "Key date: none".
  - `setup/Test-Install.ps1` takes its answer from the engine's `Get-StoppedLine`: a warning before the first check, a failure when the checks have paused for more than 8 hours, and one failure for each stopped source. Its wording is Claude's.
  - Labels: the table is "Source statuses" and the event type is "Sources stopped".

## Addendum, 2026-12-23: a Learn table feed that reads nothing isn't a good run (ADR 0044)

ADR 0044, agreed as a design on 23 December 2026 and built on the 0.6.1 build branch the same day (Claude's note; the details are in that record's "Built" section), adds no rule here. From it, a Learn tables run records a gap that begins `page shape changed` in two more cases: a matched table lacks the model or date column its profile names, and a run reads nothing in scope where the feed's last read had at least one row. Decision 4 already counts a run with such a gap as not good, so the feed is reported as stopped after `source_stopped_hours`, on the page, the card and the email as they are, with the gap as its latest error (changed by the addendum of 24 December 2026). Neither the engine (`ChangeRadar.Sources.psm1`) nor the Check sources flow changes.

That narrows "a source that runs but returns too little" for Learn table feeds: those two cases are now detected. Still not detected: a Learn table feed that drops from many rows to a few, or that has never read a row (except in the third case below); and the other feed kinds, as before. From 24 December 2026 a third case records such a gap, and is detected in the same way: a table whose heading has lost the date its profile takes from it (ADR 0044, item 5, as changed that day; until then it was an open point there). The card's wording for a run that read nothing is not changed by the build: ADR 0044 records the question put to Simon on it and his answer, under "Answered by Simon, 24 December 2026", point 2.

## Addendum, 2026-12-24: a stopped source whose latest run read nothing says so (Claude's note; it can change)

Built on the branch `release/0.6.1-read-nothing`, tested in memory. Its three changed flows were deployed to the development environment on 24 December 2026, where they saved; no flow was run by hand there, no card or email was sent, and the page was not uploaded. The Decision above is not changed, and nor is the status line.

**What Simon's words are.** ADR 0044 ("Answered by Simon, 24 December 2026", point 2) records the question as he saw it: "5. **The stopped-source card:** change it to say "read nothing" for a feed that ran but read nothing? Today it shows the gap under "Latest error:". I recommend yes, as a change of its own after this build." His answer: "5 - Accepted". The 0.6.1 release plan records that he was then asked "1. Should the digest in the mock-up's layout and the stopped-source card's "read nothing" wording go in 0.6.1, or follow it? I recommend both in 0.6.1: the release waits for the guide's trial anyway, and ADR 0044's own consequence asks for the card's wording.", and answered "merge 139, both in 0.6.1, yes upload the Radar page". Both questions name the card. Everything else here is proposed, except the page's wording, under "Agreed by Simon from the mock-up", below.

**What changes for a source whose latest run succeeded but read nothing** (its gaps say `page shape changed`, neither its name nor its gaps say the run failed or was incomplete, and its name says `in scope 0,`: the rule is set out under "How it is known"). Not every run with a `page shape changed` gap read nothing: by ADR 0044, items 1 and 5, a table without its column or its heading date is not read and other matching tables are, so a run can record that gap and still read rows. "Read nothing" here means that the run read no row in scope. A partly read page that read at least one row in scope is not covered by this change and reads as it did before it; one whose other tables gave no row in scope is marked as having read nothing, though rows were read (both are in the known limit under "Proposed (not Simon's)").

- **The card and the email.** Its sentence reads `<name>: last good run <day and time>. Latest run read nothing: <the run's name and gaps>`, where a failed source's still reads "Latest error:". The action line no longer sends the reader to a failing step. When every stopped source read nothing it is: "Open Keep running in Change Radar to see which, and why. A run that read nothing didn't fail, so there's no failing step to find: compare the page the feed reads with the feed's profile." For a mix: "Open Keep running in Change Radar to see which, and why. Where the latest run read nothing, it didn't fail: compare the page the feed reads with the feed's profile. For the others, open the flow's run history in Power Automate to find the failing step." Those are the words when one stopped source read nothing; when two or more did, both lines say "compare the page each feed reads with its profile." in place of "compare the page the feed reads with the feed's profile." The heading ("1 source has stopped: …", "Still stopped: …") and the first two sentences are as they were. The email is made from the card's fields, so it follows.
- **The page.** The line adds, after the day, "Its latest run read nothing." (the only stopped source), "Their latest runs read nothing." (all of several) or "N of them ran but read nothing." (a mix). The table's third column is headed "Latest run" when any stopped source read nothing, and that source's cell begins "Read nothing: ".
- **`setup/Test-Install.ps1`** says "Latest run read nothing:" for such a source, and tells the reader to compare the page with the feed's profile.
- **A source that failed, or has no run recorded, reads exactly as before,** and so do the card, the email, the line and the table when no stopped source read nothing.

**How it is known.** The source status table has no column for it, and none is added: no new column, table, role, privilege or setting. It is read back from the row's latest error (the run's name, then ` | ` and its gaps), by one rule in the engine (`Test-ReadNothing`), the Check sources flow and the page: the name ends at the first ` | `, and three things must all hold.

1. The run verdict of that name and those gaps is `shape-changed`: the gaps say `page shape changed`, and neither part says the run failed or was incomplete (decision 4's rule).
2. The name says `in scope 0,` (case ignored). In the flow generator, on 24 December 2026, the only steps that write a `page shape changed` gap are in the Learn tables flow (a missing table, a missing column, a heading with no date, nothing in scope) and the Learn sections flow (no dated sections). Every feed collector names its run in one step, shared by all of them: `feed <key> <time>: in scope <n>, new or changed <m>`, where `<n>` is the number of rows the run read in scope, or `feed <key> <time>: unchanged` for a run that didn't read the page again and so writes no such gap. So `in scope 0,` is true of every run that read no row in scope, on every path that writes the gap. The count is of rows in scope, not of rows read: a run that read rows of which none is in scope says `in scope 0,` too. A run name with no count (`unchanged`, or any other text) is taken as **not** having read nothing: the rule never says "read nothing" of a run that read a row in scope.
3. The text is shorter than 4,000 characters, the most the row stores, measured on the text as stored and not on its lower-case form (case `rn-26`). A text that fills them may have been cut, and what was cut may have said the run failed: the collectors write `collect Failed` last.

The Check sources flow works it out from the row's whole text, before the text is cut to 300 for the event, and the event carries the answer: `readNothing` on each listed source, and `readNothingCount`, the number among all the stopped sources. The card and the email go by those marks and never search the text.

**Cases first** (`CLAUDE.md`). Added to `tests/sources/sources.json`: `rn-01` to `rn-15`, `line-11` to `line-14`, `event-03` and `event-04`, `src-22` and `src-23`, with new expectations on `src-02`, `src-10`, `line-01`, `event-01` and `event-02`; to `tests/events/card.json`: `card-src-04` to `card-src-09`; to `tests/events/destinations.json`: `mail-src-02`. On the code as it was: `Invoke-SourceTests.ps1` failed 35 of 92 (`src-10`, `src-22`, every `line-` and `rn-` case for want of the new fields or function, and the four `event-` cases); `Invoke-SourceFlowTests.ps1` failed `src-10` and `src-22`; `Invoke-EventTests.ps1` and `Invoke-CardFlowTests.ps1` each failed `card-src-04`, `05`, `06`, `07` and `09`; the page parity script stopped, the page having no `testReadNothing`. `src-23`, `card-src-08` and `mail-src-02` passed from the start: they describe what doesn't change. `Invoke-SourceFlowTests.ps1` also runs the flow's own expression on each `rn-` case (`flow-rn-01` to `flow-rn-15`), added after the flow was changed, so those were shown to fail only on broken copies of the flow. Ten broken copies of the three flows were tried and none is kept: five of Check sources and three of Notify-Teams each failed its suite, and so did a Notify-Email with its action heading changed. The tenth, Notify-Email as it was before the change, passed at first: the suite works the card's fields out from Notify-Teams, and the email only lays those fields out. Three cases were then added (`email-same-*` in `Invoke-CardFlowTests.ps1`: the two flows hold the same three steps), and that copy fails two of them.

**After the review** (an independent review of the branch at `517e25e`; Claude's note). As first built, the rule had only its first part, so it marked a partly read page as having read nothing, and a card could have said "Latest run read nothing: feed X …: in scope 2, …". Simon's question covers "a feed that ran but read nothing", so the rule was narrowed by its second part, and its third part was added for a text cut at 4,000 characters. The cases came first again: `rn-16` to `rn-24`, `src-24`, `line-15`, `event-05` and `card-src-10` for a partly read page and the cut text; `src-25`, `event-06` and `card-src-11` for 21 stopped sources of which only the one not listed read nothing; `card-src-12`, and a changed `card-src-09`, for the action line when several feeds read nothing. `rn-02`, `03`, `08` to `11`, `14` and `15` were given a count in their run names, so that each still tests what its note says. On the code at `517e25e`: `Invoke-SourceTests.ps1` failed `src-24`, `line-15`, `rn-16` to `rn-21`, `rn-23` and `event-05`; `Invoke-SourceFlowTests.ps1` failed `src-24`, `flow-rn-16` to `flow-rn-21` and `flow-rn-23`; `Invoke-EventTests.ps1` and `Invoke-CardFlowTests.ps1` each failed `card-src-09` and `card-src-12`; page parity failed `line-15`, `rn-16` to `rn-21` and `rn-23`. `src-25`, `event-06`, `card-src-10` and `card-src-11` passed on that code: the count across all the stopped sources was already right and had no case, and a card goes by the event's marks, so a card case can't show the rule's fault. Broken copies of the flows were tried again, in the scratchpad, and none is kept: what each failed is in the pull request. A re-check at `f1a3bd0` then found that this note said more than the rule does: `in scope 0,` counts rows in scope, so "read nothing" means no row in scope, and the wording here and in the guides was corrected (case `rn-25`, which passed already: the rule didn't change). It also found that the page measured the text's length after lower-casing it, which can lengthen a text; the page and the Check sources flow now measure the text as stored, as the engine does (case `rn-26`: on the code at `f1a3bd0` the page failed it, and the engine and the flow in memory passed it).

**Not done on this branch:** exporting the three changed flows (Check sources in Core; Notify-Teams and Notify-Email in Handlers), which are deployed to the development environment, and uploading the page, so the exported solution source (`solutions/ChangeRadarCore/src`, `solutions/ChangeRadarHandlers/src`) and the technical reference generated from it are as they were. No card or email of either kind has been sent for real, and the page's line and table have not been seen in a browser. The agreed 0.6 mock-up (`docs/decisions/mockups/0.6-mockups.html`, section 5) keeps what was agreed on 22 December 2026, with "Latest error"; a variant for this change was added below it, which Simon agreed on 24 December 2026 ("Agreed by Simon from the mock-up", below). The mock-up's pages were not loaded in a browser: this repo has no approval for that.

**Since done (Claude's note, 28 December 2026).** The three flows were exported at the 0.6.1 release build (#154), and the page was uploaded to the development environment on 24 December 2026 with the message colours. In the upgrade trial in the install test environment (`docs/install-test-log.md`, run 8, step 21), Check sources reported `ML-PR` as stopped at its check of 10:00 UTC on 27 December 2026, and one stopped-source card was sent for real to Teams: "Latest run read nothing", with the gap, and the action line that says to compare the page the feed reads with the feed's profile. `Test-Install.ps1` gave the new wording for it. In step 20 Simon looked at that card in Teams and at the page's line on Keep running ("Its latest run read nothing."), and sent screenshots of them. Not yet done: a stopped-source email, and the table's "Read nothing:" cell seen in a browser.

**Proposed (not Simon's):**

1. Covering the email, the Radar page and `Test-Install.ps1` as well as the card. His two questions name the card; ADR 0044's point 2 and the release plan's row name the others, in Claude's words. That the page is covered at all is proposed here; the page's wording is not carried by a merge: Simon agreed it himself, under "Agreed by Simon from the mock-up", below.
2. The words "Latest run read nothing:" in the card's and email's sentence for such a source (ADR 0044's example).
3. The new action lines, quoted above: one for when every stopped source read nothing and one for a mix, each with words for one such feed ("the page the feed reads with the feed's profile") and for several ("the page each feed reads with its profile"). They are chosen by `readNothingCount` against the count of all stopped sources, not only the five described or the 20 listed (cases `event-06`, `src-25`, `card-src-11`).
4. Leaving the heading, "Still stopped:", and the first two sentences of the card as they were; and leaving "Latest error:" for a source with no run recorded.
5. `Test-Install.ps1`'s wording for such a source. That branch of the script has no case: the script needs an environment to run.
6. How it is detected: the three-part rule under "How it is known", from the stored text. In particular:
   - a run counts as having read nothing only when its name says `in scope 0,`; a run name with no count is taken as not having read nothing;
   - a run that read nothing and also failed counts as failed;
   - a run name that itself held ` | ` would be split there (a search of the flow generator on 24 December 2026 found no collection run named that way);
   - a text that fills the 4,000 characters the row stores is never taken as having read nothing, since it may have been cut. This guards both ways: a `page shape changed` gap past the cut reads as an error, as it did before, and a gap before the cut with a failure marker (`collect Failed`, `Collect scope: Failed`, `collect not run`) past it is not shown as "read nothing" for a run that failed (cases `rn-23` and `rn-24`). The cost: a run that truly read nothing, with gaps so long that its text fills the row, reads as an error, as before this change.
7. **A known limit: a partly read page is not told apart.** Where it read a row in scope, it reads as it did before this change. A run that records a `page shape changed` gap for one table and reads rows in scope from another (ADR 0044, items 1 and 5; `in scope 1` or more) didn't fail, but it didn't read nothing either. Its source is still reported as stopped, under "Latest error:" on the card, the email and the page, with the old action line, which sends the reader to look for a failing step that isn't there. That is no worse than 0.6.0 and 0.6.1 before this change; the runbook and the troubleshooting guide say what such a text means. Simon's question covers "a feed that ran but read nothing", so words for a partly read page would be a new proposal (cases `rn-16` to `rn-18`, `src-24`, `line-15`, `event-05`, `card-src-10`). And where a partly read page read rows of which none is in scope, its run says `in scope 0,` and is marked "read nothing", though rows were read: the label is true of rows in scope only, and its action line (compare the page with the feed's profile) still fits (case `rn-25`).
8. Carrying the answer on the event (`readNothing`, `readNothingCount`), not searching the text on the card. An event written before this change has neither and gives the card as it was, so Handlers can be upgraded before or after Core.
9. A source counts as having read nothing only by its latest run that wasn't good: one that read nothing and then failed is shown as failed (case `src-23`).
10. Leaving the column's label, "Latest error" (`crdr_latesterror`), and its description as they are: a label change is a schema change, and the description ("what its latest run that wasn't good recorded") still holds.
11. The action lines say "feed": in the flow generator, on 24 December 2026, only feed collectors (the Learn tables flow and the Learn sections flow) write a gap that says `page shape changed`.

**Agreed by Simon from the mock-up, 24 December 2026 (not carried by a merge).** The page's screen changes, and the mock-up Simon agreed on 22 December 2026 doesn't show them, so they are drawn as a labelled variant in section 5 of `docs/decisions/mockups/0.6-mockups.html` ("For 0.6.1, agreed by Simon on 24 December 2026: when a source's latest run read nothing") and were put to him as a question of their own. He was asked: "Do you agree the page's wording as the variant shows it, or what should change? I recommend agreeing. The three parts are: 1. The sentence after the day on the stopped-sources line: "Its latest run read nothing." for one source, "Their latest runs read nothing." when all of several did, and "N of them ran but read nothing." for a mix. 2. The table's third heading: "Latest run" when any stopped source read nothing, otherwise "Latest error". 3. The start of that source's cell: "Read nothing: "." He answered: "agreed, the page's wording as the variant shows it". He was told the mock-up had not been loaded in a browser. The variant draws the first and third of the line's sentences; the second, "Their latest runs read nothing.", is given in its caption and was spelled out in the question. They are: the line's sentence after the day ("Its latest run read nothing.", "Their latest runs read nothing." or "N of them ran but read nothing."); the table's third heading, "Latest run" when any stopped source read nothing and otherwise "Latest error" as agreed; and the cell's lead, "Read nothing: ". No column, screen or caption is added. The page's code on this branch draws them as the variant shows.
