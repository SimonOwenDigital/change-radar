---
title: Change Radar
subtitle: Operations Runbook
document: CR-OPS-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: The platform team who run Change Radar day to day
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Operations runbook

> **For:** the platform team who run Change Radar day to day. **Kind:** how-to and reference.
> **Status:** describes release 0.7.0. Every check here is read-only unless it says otherwise. Commands take `-EnvironmentUrl` and `-ExpectedEnvironmentName`, plan by default, and change something only with `-Apply`.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=runbook) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=runbook)

## 1. What runs, and when

All times are UTC. The order matters: the estate is refreshed before matching, signals are collected before fingerprinting, and exposures exist before rating.

![Figure 1. The nightly orchestration in UTC: collection, AI steps, rules and events](../diagrams/07-schedule.svg)

| Time (UTC) | Flow | Does |
|---|---|---|
| Every 15 minutes | Collect service health | Incidents and advisories |
| Hourly | Collect Message Center | Message Center posts |
| Every 4 hours, from 02:00 | Check sources (from 0.6.0) | Whether each source is still running; says when one has stopped (4.6) |
| 04:00 | Collect estate inventory | The tenant's apps, flows and agents. From 0.6.0 it saves only what changed, up to `estate_max_changes_per_run` a night, and marks what has gone from the tenant |
| 04:30 | Collect Dataverse detail | Solutions, prompts and their callers in each detail environment |
| 05:00 to 05:45 | Roadmap, Learn pages, RSS and Atom feeds, web pages, licensing guides, JSON feeds (regulatory sources and Azure updates on AI services, if switched on) | Public sources, as each feed's profile describes |
| 05:30 | Fingerprint signals (AI) | New and changed signals, up to the cap |
| 06:00 | Recompute horizons; Match exposures | Now, Imminent, Future; open, update or close exposures |
| 06:30 | Assess signals (AI) | Ratings, up to the caps. From 0.6.0 it first waits for the night's matching to end, checking every five minutes for up to two hours |
| 07:00 | Raise deadline events | Deadlines 14 and 3 days away |
| As they happen | Raise signal events, Raise decision events (from 0.6.0), Dispatch events, Notify handlers, and Create-Planner-Task if it's switched on (from 0.6.0) | Events, queued handler runs, cards and email, and Planner tasks |
| Monday 08:00 | Digest-Weekly, Digest-Email | The weekly digest; from 0.6.1 it starts with Needs you where its ratings subscription is enabled (5.14) |

A night's run took about 13 minutes in a small, newly installed environment, run by hand in schedule order (24 November 2026). It grows with the estate and with the number of matches: in the 0.6.0, 0.6.1 and 0.7.0 upgrade trials, in the install test environment, matching alone took 16, 17 and 18 minutes.

## 2. Routine checks

### 2.1 Daily (5 minutes)

1. **Collection runs** (app: Operations, Collection runs). Each collector has a run since last night. Read the **Gaps** column: it says what wasn't collected and why. A collector's failure shows there (`Collect scope: Failed`, or `collect Failed` for a feed). Some flows' failed runs also have "FAILED" in their name.
2. **Cards arrived** if anything warranted one. No card for days can mean a quiet week, or a broken Teams connection: see 4.3.
3. **Fingerprints to review** (app: Review). Clear any waiting, or leave them for the platform owner's triage.
4. **Stopped sources** (from 0.6.0). On the Radar page, Keep running says above **Needs you** when a source has stopped, or when Change Radar hasn't checked its sources for more than 8 hours: see 4.6. The Check sources flow writes no collection run of its own, so it isn't in the list in step 1.

### 2.2 Weekly (15 minutes, Monday)

1. The **digest** arrived at 08:00 UTC.
2. The **fingerprint and assess runs' summaries** in Collection runs: signals fingerprinted, rated, prompted and **deferred**. Deferred estate assessments every night mean `assessment_max_per_run` is lower than your estate needs (5.4).
3. **Handler failures:** `Test-Install.ps1` reports handler runs left queued and failed alerts since the alert settings last changed. Read the failed run in the handler flow's history (Power Automate, Solutions, ChangeRadarHandlers): usually a destination or connection.

### 2.3 Monthly (30 minutes)

1. **AI capacity.** Power Platform admin centre, Licensing, AI Builder or Copilot Credits, filtered to the Change Radar environment. Expect about 0.46 Copilot Credits (or 5.5 AI Builder credits) per prompt call. When the environment's AI Builder credits run out, the same calls move to Copilot Credits. Compare with the forecast:
   ```powershell
   ./setup/Get-CreditEstimate.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>'
   ```
2. **The health check**, one read-only run of every check the install made:
   ```powershell
   ./setup/Test-Install.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>'
   ```
3. **Overrides and dismissals** from the month: repeated overrides of the same kind suggest a rule or vocabulary change (the Configuration Reference). From 0.6.0 the decision log lists each one made through the Radar page, with who, when and why (app: Radar, Decisions).
4. **Releases:** check for a new Change Radar release and read its notes (section 6).

### 2.4 Quarterly and yearly

| When | Check |
|---|---|
| Quarterly | Access review: who holds Change Radar Viewer, User and Admin; who receives alerts (`alert_destinations`) |
| Quarterly | Sources and watch list still match what the organisation cares about |
| Quarterly | The connection owner account is active, with its licence, and has a named deputy |
| Yearly, 30 days before expiry | **Renew the reader's certificate** (5.6). Key Vault emails its contacts 30 days before expiry |
| Yearly | Retention jobs are running (5.8); the data protection record is current |

## 3. Health signals

| Where | Healthy | Look closer if |
|---|---|---|
| Collection runs | One run per collector per schedule, Succeeded | Failed, missing, or a gap that doesn't clear the next night |
| Sources (Radar page, Keep running; `Test-Install.ps1`; from 0.6.0) | No source has stopped, and the last check is less than 8 hours old | A source has stopped, or the checks themselves have (4.6) |
| The estate inventory's run (from 0.6.0) | Complete, with nothing waiting | Its name starts `INCOMPLETE` two nights running, or the number waiting grows night after night (Troubleshooting, section 3) |
| Handler flows (Power Automate, ChangeRadarHandlers) | Runs succeed | A failed run: its history says why; `Test-Install.ps1` reports queued runs |
| Radar page header | "Full access" (or the tier you expect), read recently | An older date, or a lower tier than expected |
| Fingerprints to review | A handful at most | Dozens: the threshold may be too high, or a new source needs rules |
| Capacity report | Within the allocation | Above the forecast for two months |

## 4. When something goes wrong

### 4.1 A collector failed

1. Open its **Collection run**: the error and gaps are recorded. `Test-Install.ps1` lists a collector whose last run failed as FAIL, and a Learn feed that followed a redirect or whose page changed shape as WARN. From 0.6.0 it also lists each stopped source as FAIL (4.6).
2. Open the flow's run history (Power Automate, Solutions, ChangeRadarCore, the flow, the failed run) to see the failing step.
3. Common causes:

| Symptom | Likely cause | Fix |
|---|---|---|
| Service health or Message Center: 401 or 403 | The reader's certificate expired, or consent was removed | Renew the certificate (5.6); check the app registration's Graph consent |
| Estate inventory: 403 | The connection owner lost Global Reader, or the connection's sign-in expired | Restore the role; fix the connection (4.3) |
| Dataverse detail: fails at **Env_inventory** | It asks the same inventory for its environment's type and managed state, through the connection owner's connection | As for the estate inventory, above |
| Dataverse detail: 403 for one environment | The reader's application user is missing there | Run `New-ReaderIdentity.ps1` for that environment (5.3) |
| A public source: no rows, or a parse error | Microsoft changed the page | Check the page; adjust the feed's profile (Adding a Signal Source) |
| A public source: `address redirects to <address>` | Microsoft moved the page | Check the new address, then set it with `Import-Feeds.ps1` (Troubleshooting, section 3) |
| A Learn table feed: its run succeeds with `in scope 0` and no gap, and nothing new arrives (0.6.0 and earlier) | Microsoft renamed the table's date column. The collector skipped a row whose date it couldn't find, and recorded no gap | Compare the page's table headings with the feed's profile (Troubleshooting, section 3) |
| A Learn table feed: `page shape changed: no column '<name>' …`, `page shape changed: no date in the heading before the table` or `page shape changed: nothing in scope (N when last read)` (from 0.6.1) | Microsoft renamed a column the feed reads, or the heading a table takes its date from no longer holds one, or the page now gives the feed nothing where it gave N rows before. The run didn't fail: it read nothing from that table, or nothing in scope from the page, and says so every day until it's put right | Fix the feed's profile, or accept the empty page with `Import-Feeds.ps1 -AcceptEmptyPage <key>` (Troubleshooting, section 3) |
| Estate inventory: the run's name starts `INCOMPLETE` (from 0.6.0) | The run couldn't be sure it saw the whole estate, so it marked nothing as gone | Usually right the next night; if it repeats, see Troubleshooting, section 3 |
| Any flow: throttled or timed out | A busy night | Usually clears the next night; rerun the flow by hand if needed |

The next night's run picks up where it can: collectors are idempotent, and nothing over a cap is lost.

### 4.2 The AI steps stopped

**Symptoms:** fingerprint or assess runs record failures; no new ratings. **Likely cause:** AI capacity used up or not allocated, or the prompt's model changed. Check the capacity report; allocate capacity; then the next night's run continues. Collection, matching and alerts keep working meanwhile.

### 4.3 A connection broke

Power Automate, Connections: a broken connection shows a warning. Ask the connection owner to sign in and fix it. Then turn on any flow that was switched off and check the next run.

### 4.4 No cards arrive

1. `./setup/Set-Handlers.ps1 -EnvironmentUrl ... -ExpectedEnvironmentName '...'` lists each handler and whether it's on, and warns about a missing connection or destination.
2. Check `alert_destinations` (Config).
3. Read the handler flow's run history (Power Automate, Solutions, ChangeRadarHandlers): failed runs say why.

### 4.5 Too many cards

Raise the bar: rating only signals in the window (`rating_scope = window`), fewer watch topics, or channel cards instead of chats. Each card type is a subscription that can be switched off (Subscriptions).

### 4.6 A source has stopped (from 0.6.0)

**Change Radar: check sources** runs every 4 hours, at 02:00, 06:00, 10:00, 14:00, 18:00 and 22:00 UTC. It keeps one status for each source it expects to run: each feed that's switched on, service health, Message Center, the roadmap, the estate inventory, horizons, fingerprinting, matching, rating, and Dataverse detail if `detail_environments` is set.

A source **has stopped** when it has gone too long without a good run: 6 hours for service health and Message Center (`source_stopped_hours_polled`), and 48 hours for the others (`source_stopped_hours`), which are judged at the 10:00, 14:00, 18:00 and 22:00 checks. So a daily source is usually reported on its second failed morning. A missing run counts as a failed one, so a flow that's switched off is caught too. An estate run whose name starts `INCOMPLETE` isn't a good run.

**How you're told:**

- The Radar page names the stopped sources on Keep running, above **Needs you**, with a table of each one's last good run and latest error. From 0.6.1, for a source whose latest run succeeded but read nothing, the line says so, the table's last column is headed **Latest run**, and the source's cell begins "Read nothing:".
- `Test-Install.ps1` lists each stopped source as FAIL, with "Latest run read nothing" in place of "Latest error" for such a source (from 0.6.1).
- Notify-Teams or Notify-Email sends one card or email for the check, and another every 7 days while any source is still stopped, if its **Stopped sources** subscription is enabled. Both subscriptions ship disabled. `Set-Handlers.ps1 -On` enables them with the handler's others; where the handler was already on before the upgrade, enable them under Operations, Subscriptions. Nothing is sent when a source recovers. From 0.6.1 the card and the email say "Latest run read nothing:" for a source whose latest run succeeded but read nothing, and their next step then points to the page the feed reads and the feed's profile; for a source that failed, and for one whose page was read in part, they say "Latest error:" and point to the flow's run history, as before.

**What to do:**

1. Read the source's latest error, then find and fix the cause as in 4.1. If it says no run was recorded, the source's flow is probably switched off or its connection is broken (4.3). If it says the latest run read nothing (from 0.6.1), the run didn't fail and its run history shows no failing step: compare the page the feed reads with the feed's profile, or accept an empty page (4.1; Troubleshooting, section 3). A feed's page can also be read in part: one table isn't read (a renamed column, or a heading that has lost its date) and others are. Where the tables that were read gave a row in scope, that source is shown with "Latest error", and its text says `in scope 1` or more, then `page shape changed`; where they gave none, it is shown as having read nothing. Its run didn't fail either, so don't look for a failing step: fix the feed's profile as in 4.1.
2. Run the flow (5.11), or wait for its next run. One good run clears the source at the next check.
3. A feed you switched off on purpose needs nothing: its status is removed at the next check.

If the page says Change Radar hasn't checked its sources for some hours, the Check sources flow is off or failing, or the Dataverse connection is broken (4.3). With the Dataverse connection broken nothing in Change Radar runs, so no card can be sent.

**What it doesn't catch:** service health or Message Center down for less than 6 hours; and a source that runs but reads too little, such as a web page feed whose content markers are missing or a licensing guide whose change log isn't found. From 0.6.1 three such cases are caught for Learn table feeds, and reported as a stopped source, with a gap that begins `page shape changed`: a table whose model or date column was renamed, a table whose heading has lost the date the feed takes from it, and a feed that read rows before and now reads none (4.1; Troubleshooting, section 3; ADR 0044). Where such a run read no row in scope, the source is shown as one whose latest run read nothing; where one table of several wasn't read and another gave a row in scope, it is shown with "Latest error", though the run didn't fail. A Learn table feed that drops from many rows to a few, or that reads nothing and has never read a row, still isn't caught. A matching or rating run still going at 10:00, the morning after a failed one, is reported as stopped and clears at the next check.

In the upgrade trial of 0.6.1 (install test, run 8), Check sources reported a Learn table feed whose heading had lost its date as stopped, at the 10:00 UTC check after its 48 hours had passed, and a stopped-source card saying its latest run read nothing went to Teams. The card in Teams, and the page's line on Keep running, were looked at there. No stopped-source email has yet been sent for real: in the upgrade trial of 0.7.0 no source was seen to stop while the email handler was on (install test, run 9, step 36).

### 4.7 An assigned change has no Planner task (from 0.6.0)

The Create-Planner-Task handler ships off, and makes a task only while it's on, with a Planner connection and a plan set (5.12). `Set-Handlers.ps1` shows whether it's on, and warns when either is missing as you switch it on; `Test-Install.ps1` fails a missing plan while it's on. When one of its runs fails, the handler run's **Detail**, or the flow's run in Power Automate, says why: see Troubleshooting, section 6. A task has been made once, in 0.7.0's upgrade trial (install test, run 9): watch its first runs. When a change is assigned to someone else, the person before stayed on the task in that trial: take them off in Planner by hand (release notes, 0.7.0, "Known limits").

## 5. Common tasks

| Task | How |
|---|---|
| 5.1 Turn a handler on or off | `./setup/Set-Handlers.ps1 ... -On Notify-Teams -Apply` (or `-Off`). Its flow and subscriptions switch together: `-On` enables every subscription of that handler, including one you had disabled |
| 5.2 Change who gets alerts | Config: `alert_destinations` (`chat:`, `channel:`, `email:` entries) and `alert_recipient` |
| 5.3 Read another environment in detail | Add its URL to `detail_environments`, then run `New-ReaderIdentity.ps1` for it to add the reader's application user. Grant yourself the two Key Vault roles first if they were removed after the install (Installation Guide, step 4) |
| 5.4 Change the credit caps | Config: `fingerprint_max_per_run`, `rating_max_per_run`, `assessment_max_per_run` |
| 5.5 Add or switch off a source | Operations, Feeds: the **Active** column. To add a new one, see Adding a Signal Source |
| 5.6 Renew the reader's certificate | Grant yourself Key Vault Certificates Officer and Key Vault Secrets User on the vault, if you removed them after the install (Installation Guide, step 4), and remove both when you finish. In Key Vault, create a **new version** of the reader certificate; download its public certificate (.cer) and add it to the reader app registration's **Certificates**; run `./setup/Test-ReaderIdentity.ps1`, which proves the reader signs in and reads; remove the old certificate from the app registration. **Not yet exercised on a live renewal: follow it carefully the first time and record what you find** |
| 5.7 Record a setting Change Radar can't read | Operations, Tenant settings, or `Import-MatchingData.ps1 -TenantSetting @{...}` |
| 5.8 Set retention | Dataverse bulk delete jobs (Power Platform admin centre, the environment, Settings, Data management, Bulk deletion) on collection runs, handler runs, events and the alert log, as decided in the Data Protection Screening |
| 5.9 Switch demo data on or off | The **Demo data** switch in the Radar page header (Admin role), or the `demo_data` setting. Never load demo data in production |
| 5.10 Change the connection owner | The new owner creates new connections; edit each connection reference (Solutions, ChangeRadarCore and ChangeRadarHandlers, Connection references) to use them; turn the flows off and on; check the next runs |
| 5.11 Run a flow now | Power Automate, the flow, **Run**. Run them in schedule order if you run several. From 0.6.0, rating waits up to two hours for a match run started the same day (UTC), so run matching first |
| 5.12 Make Planner tasks for assigned changes (from 0.6.0) | Off as shipped, and it writes outside Change Radar. Set `crdr_plannerplan`, bind a connection to `crdr_planner`, then `./setup/Set-Handlers.ps1 ... -On Create-Planner-Task -Apply` (the Configuration Reference; Security and Data Handling, section 6) |
| 5.13 Change the estate and stopped-source limits (from 0.6.0) | Config: `estate_max_changes_per_run`, `estate_gone_limit_percent`, `source_stopped_hours`, `source_stopped_hours_polled` (Admin Tuning Guide, sections 7 and 9) |
| 5.14 Switch the digest's Needs you block on or off (from 0.6.1) | Operations, Subscriptions: enable or disable **Ratings in the digest** (Teams) or **Ratings in the email digest** (email). A line can name who reviewed or dismissed a change and who it is assigned to, and everyone the digest goes to sees them. Any enabled subscription that sends ratings (`assessment.rated`) to that digest switches the block on, so to switch it off, disable any of your own of that kind too. `Set-Handlers.ps1 -On` for a digest enables its ratings subscription again with the rest (5.1), so disable it again after that if you don't want the names (the Configuration Reference) |

## 6. Upgrades

1. Read the release notes (Release Notes): what changed and any upgrade steps.
2. Check the downloads against their SHA-256 checksums.
3. Import in the order the notes give, with `--async`. Core upgrades use `--stage-and-upgrade`. Flows keep their state, ids and history. A flow that's new in the release can arrive on or off, so check it: `Test-Install.ps1` names any core flow that's off.
4. Load the release's new starting data, and do any step it needs once, as the Installation Guide's Upgrade section sets out.
5. Run `Test-Install.ps1` and check the next night's collection runs.

A test environment for upgrades is worth having once Change Radar is relied on (ALM and Deployment, section 2).

## 7. Escalation

| Problem | Who |
|---|---|
| A Microsoft service is down or an API changed | Microsoft support, through your usual route |
| A Change Radar bug | Your platform team first; then a GitHub issue on the repository, with redacted details and never tenant data |
| A security issue in Change Radar | Private reporting (`SECURITY.md`) |
