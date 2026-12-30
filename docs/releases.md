---
title: Change Radar
subtitle: Release Notes
document: CR-REL-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Whoever installs or upgrades Change Radar
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---
# Releases

> **For:** whoever installs or upgrades Change Radar. **Kind:** reference.
> Each release is a set of managed solutions (Core, Handlers and the optional Ask agent since 0.3.0) built by `setup/dev/New-Release.ps1` from the commit named. Check a download against its SHA-256 before importing. Newest first.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=releases) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=releases)

## 0.7.0 (29 December 2026)

Built from commit `fdc563e`. ChangeRadarCore: 22 tables, 22 flows, 4 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.7.0_managed.zip` | 467 KB | `5903d6a8531fd0f7ad79530fac950555fb05c0120751dd823b3ecbf4befed87b` | 3 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (readable summary.Write_text_date); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.7.0_managed.zip` | 41 KB | `0ee8f763e75b8db2d47844312f8469dba9dfc4cf865a928f3c369b3ab00108cb` | 54 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.7.0_managed.zip` | 36 KB | `18cc98ed381c87daefcdc16cd4e72f25e7049a53b506d9e2477ffb87e025e13f` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**What's new:**

A minor release: two tiles on Keep running now read as they should, two accessibility faults on the Radar page are fixed, a Learn table heading with a month and no day is read again, and assigning a change with a due date works. Its upgrade trial (install test, run 9) also saw working in a live environment much of what 0.6.0 and 0.6.1 listed as not yet proved. **Read "Known limits" below,** in particular those about Planner.

- **Assigning a change with a due date works.** In the upgrade trial, before the fix, the review dialog recorded the Confirmed decision but not the assignment when **Due by** held a date, and said "1 of 2 decisions were recorded, then one could not be." As read from the browser's console and the page's source, the page passed the date as text where a date is needed. 0.6.0 and 0.6.1 have the same page code, so the same fault; it wasn't tried on them. The upgrade trial found it (install test, run 9, finding 1); 0.7.0 was rebuilt with the fix, and the trial then recorded an assignment with a due date (step 25).
- **Keep running's tiles read as they should** (ADR 0007 and ADR 0029, addenda of 28 December 2026). **Active incidents** counts a service health incident only while it isn't resolved, whatever its age, and reads "none active" when there is none; any other signal that counts as an incident is still counted for 14 days from its date. Before, every incident was counted for 14 days, resolved or not. The same rule covers the incidents in Needs you, the Home card's "incidents" count, and the outcome lists and charts that list incidents. **Critical waiting** shows how many Critical exposures are waiting, with "oldest N working days · target 1" under it, in red once the target is missed; before, its number was how many working days the oldest had waited. Both were seen on the page in the upgrade trial (step 13).
- **Two accessibility fixes on the Radar page** (Accessibility Statement, section 3). In "What it touches", a long name with no spaces wraps inside its column; the upgrade trial saw a long name wrap with nothing overlapping (step 23). The small "action" label in a low-impact cell of "What lands when", shown as a matrix, is a darker red, calculated at 7.26:1 against that cell's background in the light theme; it has been seen on a medium-impact cell, not yet on a low-impact one (Known limits).
- **A Learn table heading with a month and no day is read** (ADR 0044, item 5, addendum of 28 December 2026). A heading such as "Upcoming model updates (December 2026)" is read as the first of that month, and its rows aren't taken as passed until the month ends. 0.6.1 recorded such a heading as a changed page, so `ML-PR` was reported as stopped after the upgrade to it. In the upgrade trial `ML-PR` read its page again, and the source it feeds was no longer stopped (steps 7, 8 and 11).
- **Seen working in a live environment for the first time,** in the upgrade trial (install test, run 9): a Planner task made by the handler, assigned to a person who isn't a member of the plan's group (step 28); a decision and an assignment recorded through the page, as an account that also held System Administrator (steps 25, 29, 30, 33 and 35; see Known limits); the User-role test, with all 35 checks passed (step 26); a rating card in Teams with "Reviewed by" (step 30); weekly digest lines naming the reviewer and the person assigned in Teams (step 31), and the reviewer in the email digest, read in Outlook (step 32); a digest with its ratings subscription disabled, with no Needs you block, in Teams and by email (steps 33 and 34); and a change dismissed and reopened (step 35).
- **Nothing is added:** no table, column, role, flow, setting, subscription, connection reference or environment variable. ChangeRadarHandlers and ChangeRadarAsk change only in their version number.

**Known limits:**
- **The review dialog's Planner line can be missing.** In the upgrade trial (install test, run 9) the line that says a Planner task will be made, or has been, didn't show for an account without System Administrator, and showed with it. The handler doesn't read the line, but no assignment was recorded while it was missing, so a task made then wasn't tried. The cause is not proven. The same page code is in 0.6.0 and 0.6.1, where it wasn't tried. To be fixed in the next release.
- **Assigning a change to someone else leaves the person before on its Planner task.** The handler adds the new person to the same task, but Planner keeps the one before, though the handler asks for them to be taken off. Take them off in Planner by hand. Seen once, in the upgrade trial. The handler is the same in 0.6.0 and 0.6.1, where it wasn't tried.
- **A decision and an assignment recorded through the page were tried only as an account holding System Administrator.** In the upgrade trial every decision and assignment recorded through the review dialog, and the Planner task they set off, came from an account that also held System Administrator (steps 25, 28 to 30, 33 and 35). An account holding only Basic User and Change Radar User saw the **Review** button and opened the dialog without recording anything (step 24), and passed the User-role test (step 26); recording a decision through the page as such an account hasn't been tried.
- **No stopped-source email has been sent.** In the upgrade trial no source was seen to stop while the email handler was on, so that step wasn't run (step 36). `-AcceptEmptyPage` hasn't been run in any environment.
- **Who acts is still unproven.** In the upgrade trial, the rating card and the Planner task that were read had no "Who acts" part (steps 28 and 30): the card's rating held none, and the task's is taken to have held none, so no label was seen. In earlier trials, High ratings came back as "No action". Read the recommended action as well as the label.
- **The "action" label on a low-impact cell hasn't been seen on screen.** Its new colour is calculated to meet the 4.5:1 that small text needs, but no low-impact cell had an action where the page was looked at (step 13), so the Accessibility Statement keeps it listed.
- **`ML-PR`'s signals held from before the upgrade weren't updated.** In the upgrade trial the nine signals it already held kept what they held before the upgrade, retired with no action required, where the page as 0.7.0 reads it gives the same rows as retiring in December 2026, with action required (finding 2). From 1 January 2027, if Microsoft's heading still says December 2026, 0.7.0 is expected to read them as retired too, and the difference then ends.
- **A change whose key date has passed, with nothing waiting, can't be reached on the Radar page,** except by the person it is assigned to while one of its exposures is still open. Needs you lists a change only while something is waiting (or an incident or an action date is in range), and the outcome lists hold only changes dated from today onwards. In the upgrade trial such a change was in no view, so its assignment couldn't be changed from the page (finding 5). By the page's source, the person it is assigned to still sees it in their Needs you while one of its exposures is New or Confirmed, and can change its assignment there with Change Radar User or Admin; that wasn't tried in the trial.
- **"Needs you is missing" hasn't been seen anywhere,** and the Needs you block's cost on a large estate is untested. Its work grows roughly with the square of the rows it reads. If its steps fail or time out, the digest still goes and says Needs you is missing, every week until they succeed.
- **A page read in part isn't told apart.** A run that read rows in scope from one table, and recorded a changed page for another, is still shown as a stopped source under "Latest error", with an action line that sends you to look for a failing step that isn't there.
- **Ask Change Radar** doesn't show the assignee or what is overdue, and hasn't been asked a question in the install test environment.
- **Still not proved in a live environment:** the review dialog's search for a person anywhere in the tenant (the upgrade trial didn't record whether the person was found that way, step 25); the "nothing is affected now" texts; a night on which rating has to wait for matching; and the "Your estate is still loading" line. 50,000 items, and matching with many matches, haven't been tested.
- **Not in 0.7.0:** the resourcing and enablement decisions (ADR 0033).
- **Accessibility:** the other known gaps in the Accessibility Statement, section 3, still apply.
- The other known limits of 0.6.0 still apply, where this list and 0.6.1's don't replace them.

**Upgrading from 0.6.1:** follow [`install.md`](install.md#upgrade), with the scripts and `seed/` folder from this release. 0.7.0 adds nothing: no table, column, flow, role, setting, subscription, connection reference or environment variable. The steps that matter for 0.7.0:
1. Import ChangeRadarCore with `--stage-and-upgrade`, then ChangeRadarHandlers and ChangeRadarAsk if you use them, all with `--async`. Neither settings file needs anything new. The Radar page and the **Change Radar: collect Learn page tables (feeds)** flow arrive changed with Core.
2. `setup/Import-MatchingData.ps1 -Apply`, `setup/Import-Feeds.ps1 -Apply` and `setup/Import-Config.ps1 -Apply`: none adds or changes anything for 0.7.0. Coming from 0.6.0 or earlier, also run 0.6.1's `setup/Import-Feeds.ps1 -ClearTableMarkers` once.
3. **After the next morning's runs,** `setup/Test-Install.ps1`.

Install test run 9 upgraded a 0.6.1 environment this way, with the first build of 0.7.0; Core was then imported again from the rebuilt 0.7.0, which holds the fix for the due date (finding 1). `Test-Install` gave 71 passes, no warnings and no failures, after the upgrade and again at the end of the trial (steps 11 and 37); three of those passes come from the Outlook and Planner settings that environment had filled in, which show as information where they aren't. ChangeRadarHandlers and ChangeRadarAsk stayed as the first build's packages there.

**Solution checker review:** the same findings as 0.6.1.

## 0.6.1 (28 December 2026)

Built from commit `68b5924`. ChangeRadarCore: 22 tables, 22 flows, 4 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.6.1_managed.zip` | 465 KB | `50343abe88f131f7a6fb91eef13b231601a7626a32c06b26f7569444f6559f6b` | 3 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (readable summary.Write_text_date); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.6.1_managed.zip` | 41 KB | `313ea40b90122e23c836b6932e647cf711f4781791bd4c3f403db0ecdabfc90c` | 54 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.6.1_managed.zip` | 36 KB | `7ad42736138042010143cc9f503c886f886b621bb74c149a07890f9724eb2c5b` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

> **Before you upgrade: the weekly digest now names people.** From 0.6.1 each weekly digest, the Monday card in Teams and the weekly email, starts with a **Needs you** block. A line can name the person who reviewed or dismissed a change, with the date, and the person it is assigned to, and everyone the digest goes to sees those names. No earlier release put names in the digest. The block shows only while a subscription that sends ratings to that digest is enabled, normally its own (**Ratings in the digest** for Teams, **Ratings in the email digest** for email), and `setup/Set-Handlers.ps1 -On` enables it with the rest, so a digest you switched on that way has the block after the upgrade. To keep the digest without names, disable that subscription in the app (Operations, Subscriptions), along with any subscription of your own that sends ratings (`assessment.rated`) to the same digest, before you upgrade or before the next Monday digest (08:00 UTC). [`install.md`](install.md#upgrade) says more.

**What's new:**

A patch release: the weekly digest says what still needs someone, a source that reads nothing is no longer taken for a quiet week, and a guide to reading Change Radar from AI tools. It also corrects what 0.6.0's documents and pages got wrong. **Read "Known limits" below:** some of it has been seen working only in the development environment.

- **The weekly digest starts with "Needs you"** (ADR 0042, addendum of 24 December 2026), in Teams and by email. It lists each change in your live estate that still needs someone: an exposure waiting for review, or an assignment with something still open. The most serious come first; the first ten are shown, then "and N more". Each line leads with a colour mark and the rating, then the change's title, who acts, "Not yet reviewed" or "Reviewed by" (or "Dismissed by") with the name and the date, and who it is assigned to, with "overdue" once the due date has passed. It replaces 0.6.0's "New or changed ratings" block; the other blocks are as before. In the email, "Not yet reviewed" is bold and amber. If Change Radar can't read the block, the digest still goes and says Needs you is missing that week.
- **A Learn table feed that reads nothing is reported** (ADR 0044). Each Learn table feed (`ML-CS`, `ML-CSM`, `ML-PR`, and any of your own) remembers how many rows were in scope when it last read its page. A run that then reads none, a matching table without the column its profile names, or a table whose heading gives no date, is recorded as a changed page, and the source is reported as stopped at the first of the 10:00, 14:00, 18:00 and 22:00 UTC checks once 48 hours (the default) have passed since its last good run. A model listed in two matching tables is taken once, and a date taken from a heading belongs to the table under that heading only. `setup/Import-Feeds.ps1` gains `-ClearTableMarkers`, run once after the upgrade, and `-AcceptEmptyPage <key>` for a page that really has nothing due.
- **A stopped source that read nothing says so** (ADR 0039, addendum of 24 December 2026). Where a source's latest run succeeded but read no row in scope, the stopped-source card and email say "Latest run read nothing" in place of "Latest error", and tell you to compare the page the feed reads with its profile, not to look for a failing step. The Radar page's line and `Test-Install` say the same.
- **The Radar page's messages follow one colour rule** (ADR 0029, addendum of 24 December 2026): red for a stopped source and for overdue work waiting for you, amber for work waiting for you and for an estate still loading. Each message still says in words what it means.
- **Two captions corrected.** The Capability view's Resourcing caption and the Adoption view's enablement caption no longer say "recorded from 0.6": neither is recorded yet.
- **A guide to connecting AI tools** ([Connecting AI tools](connect-ai-tools.md); ADR 0042, item 4). It sets out how to read Change Radar's tables from an AI tool through Microsoft's Dataverse MCP server, what a tenant administrator consents to, and how the Change Radar roles limit what the tool can do. It was followed in the development environment through the local proxy, as an account holding only Basic User and Change Radar Viewer: the account could read signals and was refused a write. The documents now say the one exception to "nothing is sent outside Microsoft's cloud": a tool from outside Microsoft that you connect sends what it reads to its provider. That is your organisation's choice; none is connected by the install.
- **Smaller corrections:** the User role's description says where status and overrides are changed; the Configuration Reference gives the Dataverse connection's owner as System Administrator, as the Prerequisites do; two flow descriptions are brought up to date; figures 3, 5 and 6 are corrected.
- **For maintainers:** the export check looks for the Planner connection as well as the Teams and Outlook ones.

**Known limits:**
- **Seen only in part.** A Teams digest with the Needs you block was sent in the upgrade trial (install test, run 8). Its lines named no one, since that environment's decision log was empty, so a line with "Reviewed by" or an assignment hasn't been seen in a live environment. The email digest, and a digest with its ratings subscription disabled, have been sent only in the development environment. How Outlook shows the marks and the lines hasn't been looked at, and the "Needs you is missing" message hasn't been seen anywhere. *Note, 30 December 2026: since seen in run 9 of the install test (0.7.0): digest lines with "Reviewed by" and an assignment in Teams (step 31); the email digest, read in Outlook, with a line with "Reviewed by" (step 32); and a digest with its ratings subscription disabled, in Teams and by email (steps 33 and 34). The "Needs you is missing" message still hasn't been seen.*
- **The Needs you block's cost on a large estate is untested.** Its work grows roughly with the square of the rows it reads. If its steps fail or time out, the digest still goes and says Needs you is missing, every week until they succeed.
- **`ML-PR` is reported as stopped after the upgrade.** Microsoft's heading on that page gives a month with no day, so 0.6.1 takes no date from it and records the gap; the source is reported as stopped at the first of the 10:00, 14:00, 18:00 and 22:00 UTC checks once 48 hours have passed since its last good run, and `Test-Install` warns on the feed and fails on the source. This is a fault that was there before, now said. Correcting `ML-PR`'s profile is not in this release.
- **A page read in part isn't told apart.** A run that read rows in scope from one table, and recorded a changed page for another, is still shown as a stopped source under "Latest error", with an action line that sends you to look for a failing step that isn't there.
- **No stopped-source email has been sent,** and `-AcceptEmptyPage` hasn't been run in any environment.
- **Who acts is still unproven.** In the upgrade trial two changes rated High showed "No action" as who acts in the digest, as two did in 0.6.0's trial. Read the recommended action as well as the label.
- **Two older tiles on Keep running read wrongly.** "Active incidents" counts an incident for 14 days whatever its status, so it includes incidents that are over, and "Critical waiting" shows how many working days the oldest Critical exposure has waited, not how many there are. Both date from 0.5.0, and are to be corrected in the release after 0.6.1.
- **Ask Change Radar** doesn't show the assignee or what is overdue, and hasn't been asked a question in the install test environment.
- **Still not proved in a live environment** from 0.6.0: a Planner task made by the handler; a decision recorded through the page; the User-role test; the review dialog's search for a person anywhere in the tenant; the "nothing is affected now" texts; a rating card with "Reviewed by"; the Radar page's 0.6 parts in a browser, beyond the stopped-source line, the two corrected captions and the keyboard walkthrough below (no decision recorded); and a night on which rating has to wait for matching. 50,000 items, and matching with many matches, haven't been tested. *Note, 30 December 2026: since proved in run 9 of the install test (0.7.0): a Planner task made by the handler (step 28); a decision recorded through the page, though only as an account that also held System Administrator (steps 25, 29, 30, 33 and 35); the User-role test (step 26); a rating card with "Reviewed by" (step 30); and the Radar page's review dialog, "Waiting for you" and assignment lines in a browser, with decisions recorded. The rest of this list still stands. Run 9 also found three faults in code that 0.6.0 and 0.6.1 share (the first also in 0.7.0's first build), though none was tried on 0.6.1: recording an assignment with a due date fails (finding 1), fixed in 0.7.0; the review dialog's Planner line can be missing (finding 3); and assigning a change to someone else leaves the person before on its Planner task (finding 4). The last two are in 0.7.0's "Known limits", above.*
- **Not in 0.6.1:** the resourcing and enablement decisions (ADR 0033).
- **Accessibility** (Accessibility Statement, sections 2 and 3). The Radar page as 0.6.1 builds it was walked through with the keyboard on 28 December 2026, in the development environment. Two gaps were found, one in the walkthrough and one by working out the page's colour contrast, both proposed for a fix in the release after 0.6.1: in "What it touches", a long name with no spaces overlaps the column beside it, and the small red "action" label in a low-impact cell of "What lands when", shown as a matrix, has a contrast of 3.95:1, below the 4.5:1 that small text needs.
- The other known limits of 0.6.0 still apply.

**Upgrading from 0.6.0:** follow [`install.md`](install.md#upgrade), with the scripts and `seed/` folder from this release. Read its note on names in the digest first. 0.6.1 adds one column, on the feed table, and no table, flow, role, setting, subscription, connection reference or environment variable. The steps that matter for 0.6.1:
1. Import ChangeRadarCore with `--stage-and-upgrade`, then ChangeRadarHandlers and ChangeRadarAsk if you use them, all with `--async`. Neither settings file needs anything new. The Radar page arrives changed with Core.
2. `setup/Import-MatchingData.ps1 -Apply` and `setup/Import-Feeds.ps1 -Apply`: neither adds or changes anything for 0.6.1.
3. **Once:** `setup/Import-Feeds.ps1 -ClearTableMarkers`, first without `-Apply` to read the plan, then with it. It clears each Learn table feed's marker so that the next run (05:15 UTC) reads every page and stores its count. Stopped-source cards for Learn table feeds can arrive in the first days after the upgrade, if those subscriptions are on.
4. **After the next morning's runs,** `setup/Test-Install.ps1`.

Install test run 8 upgraded a 0.6.0 environment this way: every step that was run matched its expected result (steps 14 to 16 were run later in the development environment instead, and 17 and 18 not at all), and no fault caused by the build was found. `Test-Install` gave 66 passes, 1 warning and 1 failure, both for `ML-PR` (above).

**Solution checker review:** Core has the same three findings as 0.6.0. Handlers' count rose from 46 to 54, all of the kind already reviewed (dependencies on Core's tables that Handlers doesn't hold): four because the two digests now read Core's exposure and subscription tables, and four from exports made after 0.6.0.

## 0.6.0 (23 December 2026)

Built from commit `036a8ba`. ChangeRadarCore: 22 tables, 22 flows, 4 security roles.

| File | Size | SHA-256 | Solution checker |
|---|---|---|---|
| `ChangeRadarCore_0.6.0_managed.zip` | 461 KB | `b79840b3f0ba04e688cb3eeaf975e4b1b5eb78f1fc49d5d062cb3a2ff64f33d8` | 3 medium: flow-avoid-recursive-loop (readable summary.Write_readable); flow-avoid-recursive-loop (readable summary.Write_text_date); flow-avoid-recursive-loop (record assessment override.Record_who_and_when) |
| `ChangeRadarHandlers_0.6.0_managed.zip` | 36 KB | `5e8fe40ccb4b3faf194c413838b6cf0d018cc50889d1c79b59cf09ac1b6e8427` | 46 medium: meta-include-missingunmanageddependencies (Change Radar Handlers) |
| `ChangeRadarAsk_0.6.0_managed.zip` | 36 KB | `03dc9856f6d82b45ca1a883c778c6a1966721d8c64b7311a15234f99853b2820` | no issues |

**Install or upgrade:** [`install.md`](install.md). Upgrading keeps your settings and data; import with `--async`.

**What's new:**

A minor release: from alert to action, at any size of estate. Change Radar now records what people decide about each change, lets a confirmed change be assigned and made into a Planner task, and says who has to act and whether a person has reviewed it. It collects a large estate within the daily limits and says when something has gone. A source that stops, a change that no longer affects anything, and a date given only in a notice's text are each shown, so none of them looks like a quiet week. **Read "Known limits" below before you rely on the new parts:** several are built and tested in code but not yet proved in a live environment.

- **The decision log** (ADR 0033). Confirming, dismissing or changing a rating is recorded with who and when, and for a dismissal or a rating change why, from a review dialog on the Radar page. The app has a new Decisions view. The log is append-only: the User and Admin roles add rows, no Change Radar role changes or deletes one, and the Reader can't read it. The log and an exposure's status are set to be audited.
- **A confirmed change can be assigned** (ADR 0042), to anyone in the tenant, with a due date. The page shows each change's assignee, marks what is overdue, and shows a "Waiting for you" line to the person signed in.
- **A new handler, Create-Planner-Task, ships switched off** (ADR 0042). When you switch it on, it makes one Planner task for each assigned change, in the one plan you name, as the account behind its Planner connection, and updates that task on later assignments. It never deletes a task. [`configure.md`](configure.md) says how to set it up, and [Security and data handling](governance/permissions-and-data.md), section 6, says what it writes, where and as whom.
- **Each rating says who has to act** (ADR 0042): admins, makers, end users, or no action. It is shown on the Radar page, with a filter, and on rating cards in Teams and email.
- **"Reviewed by" and "Not yet reviewed"** (ADR 0042) on the Radar page and on rating cards, taken from the decision log, so nobody takes the AI's summary for a person's view.
- **Change Radar says when a source stops** (ADR 0039). A new flow checks every four hours whether each source has had a good run lately: 48 hours for a daily source, 6 for service health and Message Center, both settings. The Radar page names the sources that have stopped, `Test-Install` fails for each one, and two new subscriptions, which ship disabled, send a card or an email when a source stops and every 7 days while any is still stopped.
- **Large estates** (ADR 0040). The estate inventory saves only what changed, and at most 1,000 new or changed items a night (`estate_max_changes_per_run`), so a first load or an upgrade doesn't use the day's Power Automate allowance. While items are waiting, the Radar page says the estate is still loading. Tested with 10,000 made-up items in the development environment.
- **Things that have gone** (ADR 0040). An app, flow or agent the inventory no longer returns is marked "Gone since", listed in a new "Gone from the tenant" view, and no longer counted as affected. If more than a fifth of the estate, and more than 20 items, looks gone in one night (`estate_gone_limit_percent`), nothing is marked and the run says it is incomplete, because that usually means the connection's account has lost access.
- **Rating waits for the night's matching** (ADR 0040). The rating flow still starts at 06:30 UTC, and now waits up to two hours for that night's match run before it rates.
- **Nothing is affected any more** (ADR 0043). When the last affected item of a rated change stops matching or is dismissed, the rating's summary, rationale and action are written to say so, as fixed text and not by the AI. The earlier texts are kept.
- **The date a notice gives in its text** (ADR 0041). Where a Message Center notice's text gives a later date for something ending than the notice's own date, a fixed rule finds it, with no AI. Both dates are shown, on the page and on cards, and once Microsoft's action date has passed the Radar page places the notice by the date in its text. Ratings, deadlines and when alerts are sent stay on Microsoft's date. `setup/Update-TextDates.ps1` fills the date in for the notices you already hold.
- **Azure updates on AI services are a source** (ADR 0042): feed `AZ-AI`, switched off until you choose it. It is rated, so each item it brings is fingerprinted and rated. It reads Microsoft Release Communications, the data behind Azure Updates, at an address that was observed and that Microsoft doesn't document.
- **Copilot Studio model retirements are collected again** (ADR 0013, addendum). Microsoft's page changed to one retirements table for each provider, and the `ML-CSM` feed found nothing on it from 16 December 2026 until this release, in 0.5.1 too. Every Learn table feed now reads every table that matches its profile, and `Import-Feeds.ps1` has a Learn page read again when its profile changes. The feed's summaries no longer name the provider, because the page no longer has that column.
- **`Test-Install` checks more:** source statuses, the estate inventory's saves and what is waiting, whether rating ran without the night's matching, that the Reader can't read the decision log, that the log is append-only, and that the audited tables are set to be audited. The Planner plan and connection are reported as information while that handler is off, and Ask Change Radar's own connection reference is reported as information.
- **Ask Change Radar** is told, in its instructions, to leave items that have gone out of its counts and lists unless you ask what has gone. Its replies were tried in the Copilot Studio test chat and haven't been scored.
- **For maintainers:** the document builder takes its cover and branding from each document's front matter, and the load test's removal script finishes in one run (tried on 200 items).

**Known limits:**
- **Who acts is unproven.** The two ratings made with the changed prompt in the install test both came back as no action, though each one's recommended action asks makers or owners to test. Two are too few to judge by, and the prompt is unchanged in 0.6.0. Read the recommended action as well as the label.
- **The weekly digest doesn't carry** who acts, "Reviewed by" or the assignee. Ask Change Radar doesn't show the assignee or what is overdue.
- **Not yet proved in a live environment:** a Planner task made by the handler; a decision recorded through the page; the User-role test (`Test-UserRole.ps1`, run as someone who holds only Change Radar User), which hasn't been run on 0.6.0; the review dialog's search for a person anywhere in the tenant; a card or an email for a stopped source; a rating card with "Reviewed by"; the "nothing is affected now" texts, which have passed their tests but not yet been written by a live run; and a night on which rating has to wait for matching. The 0.6 parts of the Radar page were checked against the engine's cases, and haven't yet been looked at in a browser. *Note, 30 December 2026: a stopped-source card has since been sent, in run 8 of the install test (0.6.1), step 21. Since proved in run 9 (0.7.0): a Planner task made by the handler (step 28); a decision recorded through the page, though only as an account that also held System Administrator (steps 25, 29, 30, 33 and 35); the User-role test (step 26); a rating card with "Reviewed by" (step 30); and the Radar page's review dialog, "Waiting for you" and assignment lines in a browser. Of the page's 0.6 parts, the stopped-source line has also been seen (run 8, step 20), and a long name in "What it touches" (run 9, step 23). The rest of this list still stands. Run 9 also found three faults in code that 0.6.0 and 0.6.1 share (the first also in 0.7.0's first build), though none was tried on 0.6.0: recording an assignment with a due date fails (finding 1), fixed in 0.7.0; the review dialog's Planner line can be missing (finding 3); and assigning a change to someone else leaves the person before on its Planner task (finding 4). The last two are in 0.7.0's "Known limits", above.*
- **A rating that was already None before 0.6.0 keeps its old texts,** which may still describe items as affected. Its rating and its count are right.
- **Large estates:** 10,000 items were tested with made-up items, whose inventory requests were made up too. 50,000 items, and matching with many matches, haven't been tested. At the shipped limit a first load of 10,000 takes ten nights.
- **Learn table feeds** (ADR 0013, addendum). None of these is reached by the three pages collected today. A model listed in two matching tables could be written twice in one run. A profile that takes its date from a heading gives every matching table on the page one date. A table whose date column the profile can't find is skipped without a gap in the run, which is why nothing reported the `ML-CSM` change.
- **`Test-FeedParity` shows one `ML-CSM` difference:** a stored signal for a row Microsoft's page no longer lists. Change Radar keeps signals it has collected.
- **Ask Change Radar hasn't been asked a question in the install test environment.** Its connection reference is empty there, which `Test-Install` reports as information.
- **Not in 0.6.0:** the guide to reading Change Radar from AI tools through the Dataverse MCP server (ADR 0042, item 4), which moves to 0.6.1; and the resourcing and enablement decisions (ADR 0033).
- **Two captions on the Radar page are out of date.** The Capability view says resourcing is "recorded from 0.6", and the Adoption view says enablement status "is recorded from 0.6". Neither is recorded in 0.6.0. The wording is corrected in 0.6.1.
- The known limits of 0.5.1 still apply.

**Upgrading from 0.5.1:** follow [`install.md`](install.md#upgrade), with the scripts and `seed/` folder from this release. Two tables, three flows, a connection reference and an environment variable are added. The steps that matter for 0.6.0:
1. Add `crdr_planner` and `crdr_plannerplan` to your `deploymentSettings.handlers.json` from the release's template, with the connection's id empty and the plan as `not set` unless you mean to use the Planner handler. Then upgrade ChangeRadarCore with `--stage-and-upgrade`, and import ChangeRadarHandlers and ChangeRadarAsk if you use them, all with `--async`. The changed rating prompt arrives with the import.
2. Check that the two new Core flows, **Change Radar: check sources** and **Change Radar: raise decision events**, are on. In the install test both arrived switched on.
3. `setup/Import-MatchingData.ps1 -Apply`: adds three subscriptions, all disabled.
4. `setup/Import-Feeds.ps1 -Apply`: adds `AZ-AI`, switched off, and corrects `ML-CSM`, whose page is read again on its next run (05:15 UTC).
5. `setup/Import-Register.ps1 -Apply`, if you use the register, then `setup/Import-Config.ps1 -Apply`, which adds four settings and changes none of yours.
6. `setup/Update-TextDates.ps1 -Apply`, once, with the Readable summary flow on. The flow it starts also writes a notice's readable text again where that differs from what it now works out.
7. **After the next morning's runs** (the last starts at 06:30 UTC), `setup/Test-Install.ps1`.

The first estate inventory run after the upgrade marks as gone everything the inventory no longer returns, which includes what was already missing before the upgrade.

Install test Run 7 upgraded a 0.5.1 environment this way, then imported the final build over it: `Test-Install` gave 68 passes, no warnings and no failures, and the estate, the exposures and the ratings matched the engine.

**Solution checker review:** the same kinds of finding as 0.5.1, reviewed in 0.2.0 and 0.3.0, with one more of a kind already reviewed. The Readable summary flow's new step, Write_text_date, writes the date in a notice's text and its sentence (`crdr_textdate`, `crdr_textdatesource`) to the signal the flow was started by. The flow starts only on a change to `crdr_summary` or `crdr_keydate`, and writes neither, so it can't start itself. Handlers' count rose from 35 to 46 with the sixth handler flow.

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
