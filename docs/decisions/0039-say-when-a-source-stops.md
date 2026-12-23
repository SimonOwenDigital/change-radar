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
