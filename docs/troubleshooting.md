---
title: Change Radar
subtitle: Troubleshooting
document: CR-OPS-03
version: "0.3"
date: 24 November 2026
status: For review
audience: Installers and the platform team who run Change Radar
owner: Simon Owen
release: Change Radar 0.6.0
intro: keep
breaks: none
---

# Troubleshooting

> **For:** installers and the platform team who run Change Radar. **Kind:** reference: symptom, cause, fix.
> **Status:** built from the two clean installs of 24 November 2026 (the install test log), from what the build found, and from the install test runs since, up to the upgrade trial of 0.6.0 (run 7). The Operations Runbook's section 4 covers day-to-day failures; this guide adds install-time problems and the less obvious causes.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=troubleshooting) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=troubleshooting)

**First, run the check.** `setup/Test-Install.ps1` checks the install in one read-only run: solutions, flows, connections, variables, settings, seed data, each collector's last run, signals, the reader and its role, handlers and queued runs. From 0.6.0 it also checks for stopped sources, what the estate collection left waiting or couldn't save, the people roles, the decision log and auditing. It names most of the problems below.

## 1. Install

| Symptom | Cause | Fix |
|---|---|---|
| `pac admin create` rejects `--region unitedkingdom` | It takes a **macro-region** (`europe-uk`, `eu-efta`, `north-america` and so on) | Use the macro-region form |
| Import fails with "connection forcibly closed" | A long synchronous import dropped its connection | Import with `--async` |
| After import, most flows are on but fail at their first run | The flows were imported before their connections existed | Create the connections first (Installation Guide, step 3.1), bind the connection references, then turn the flows on |
| An upgrade leaves components the new release no longer contains | A plain import of a higher version never removes components | Upgrade Core with `--stage-and-upgrade` |
| Upgrading from 0.2.0 to 0.3.0 or later loses the alert flows | Core was upgraded before Handlers was imported | Import ChangeRadarHandlers first, then upgrade Core (Installation Guide, Upgrade) |
| No feed signals after the first night | New feeds load **switched off**, so nothing is collected or spent until you choose | Switch feeds on (Operations, Feeds, Active), or import with `Import-Feeds.ps1 -UseSeedActive` |
| The manual fingerprints from the seed are skipped | Their signals don't exist until the first collection | Run `Import-MatchingData.ps1` again after the first night. For the developer and Teams environment deprecations (from 0.5.1), run it after `PP-CHANGES` has run once and before 05:30 UTC the next day. If it's later, the AI prompt has already fingerprinted them: check them in Fingerprint review |
| A thin first Radar: few exposures after the first night | The prompts are capped per run, and Microsoft's backlog is several hundred signals | Expected. Catch-up (100 a night for 14 nights) clears it in about a week; see the Admin Tuning Guide, section 7 |
| `Test-Install.ps1` fails "subscriptions: none" on an older copy of the script | Subscriptions are now seeded disabled; an older check counted enabled ones | Use the script from the same release |

## 2. Identity and permissions

| Symptom | Cause | Fix |
|---|---|---|
| `New-ReaderIdentity.ps1` refuses: "solution 'ChangeRadarCore' doesn't exist" | The Reader role ships in the solution, so the Dataverse part runs after the import | Run it with `-SkipDataverse` before the import (Azure and Entra only), then again after |
| Key Vault creation fails with HTTP 409, "not registered to use namespace 'Microsoft.KeyVault'" | The subscription has never used Key Vault | The script registers the provider as its own step; rerun it with `-Apply` |
| Role assignment on the vault fails for a Contributor | Contributor can't create role assignments | Have an Owner, User Access Administrator or Role Based Access Control Administrator assign the vault's roles |
| A role was just granted but calls still return 403 | The access token was issued before the grant | Sign in again (`Connect-AzAccount`) |
| Graph consent fails for an Application Administrator | Only a Privileged Role Administrator or Global Administrator can consent to Microsoft Graph application permissions | Ask one of them to grant consent |
| The estate inventory returns 403, or the Dataverse detail flow fails at **Env_inventory** | The inventory accepts only a signed-in user, never a service principal; or the connection owner isn't a Global Reader or Power Platform administrator | Use the delegated Power Platform for Admins V2 connection, owned by a Global Reader |
| You removed your own System Administrator role and can't save changes | Saving a role change needs the role you're removing | Add the new role and save **before** removing System Administrator; to recover, use the environment's **Membership**, **Add me** |
| The Reader role shows privileges as missing on a managed install | The role is managed and can't be fixed in place | Re-import the release; the script reports, never changes, a managed role |

## 3. Collection

| Symptom | Cause | Fix |
|---|---|---|
| Service health or Message Center: 401 or 403 | The reader's certificate expired, or consent was removed | Renew the certificate (Operations Runbook, 5.6); check the consent |
| Nothing collected for a service | Its name in `graph_services` doesn't exactly match Microsoft's | Copy the exact name from the admin centre's service health list |
| A public source returns no rows or a parse error | Microsoft changed the page's layout | Check the page and adjust the feed's profile (Adding a Signal Source) |
| **Change Radar: collect Learn page sections (feeds)** fails every day with `Feeds that failed: M365RN`, and the collection run says `HTTP 301` (0.5.0 and earlier) | Microsoft moved the Microsoft 365 Copilot release notes page (failing since 9 December 2026), and the collector doesn't follow redirects. Other feeds aren't affected | Fixed in 0.5.1, which has the new address and follows redirects for Learn table and Learn section feeds. After upgrading, run `Import-Feeds.ps1` as below to store the new address. On 0.5.0: sign in as you did at install. In your downloaded copy of `seed/feeds.csv`, set the `M365RN` address to `https://learn.microsoft.com/en-us/copilot/improve/release-notes`. Run `./setup/Import-Feeds.ps1 -EnvironmentUrl <url> -ExpectedEnvironmentName '<name>'`, check the plan, then run it again with `-Apply` (the app has no field for a feed's address). The next run catches up. For any other feed that fails with `HTTP 301`, open its address in a browser and use the address it ends up at |
| `Test-Install.ps1` warns, or a feed's collection run says, `address redirects to <address>` and the feed still works (from 0.5.1) | Microsoft moved the page. Learn table and Learn section feeds follow up to 3 redirects on the same site (ADR 0038) | Not urgent, but the redirect may not last. Check the new address in a browser, set it in your copy of `seed/feeds.csv`, then run `Import-Feeds.ps1` as in the row above |
| A feed fails with `address redirects to <address>` and `collect Failed (HTTP 301)`, or another 3xx code (from 0.5.1) | The page moved, and the collector doesn't follow it: the feed is a web page feed (licensing pages, the deprecations page, Book of News) or an RSS feed, where the wrong page or feed would read as new changes; or the new address isn't an `https` address on the same site; or there are more than 3 redirects | Open the new address. If it's the same content, set it in your copy of `seed/feeds.csv` and run `Import-Feeds.ps1`. If it isn't, switch the feed off by running it with `-Deactivate <key> -Apply` |
| A feed's collection run says `page shape changed`, and `Test-Install.ps1` warns | The page no longer has the tables or dated sections the feed reads: its layout changed, or its address now leads to another page. From 0.5.1 the warning repeats every day until it's fixed | Open the page. If it moved, set the new address as above. If its layout changed, adjust the feed's profile (Adding a Signal Source) |
| The `ML-CSM` feed (Copilot Studio model lifecycle, Microsoft Copilot harness) has brought nothing new since 16 December 2026, though its runs succeed and record no gap (0.5.1 and earlier) | Microsoft's page now has one retirements table for each provider, and its date column is headed "Retirement date". The collector read only the first table that matched, and couldn't find the date there | Fixed in 0.6.0, which reads every matching table and has the new heading in the feed's profile. After upgrading, run `Import-Feeds.ps1` with `-Apply` (Installation Guide, Upgrade, step 4): the page is read again on the feed's next run (05:15 UTC) |
| A Learn table feed's run succeeds and says `in scope 0`, with no gap, and nothing new arrives for days | The collector can't find the date column the feed's profile names, usually because Microsoft renamed it. It skips those rows without recording a gap, so `Test-Install.ps1` passes the feed and it isn't reported as stopped. A known limit, still there in 0.6.0 | Open the page and compare its table headings with the feed's profile (Adding a Signal Source). `setup/dev/Test-FeedParity.ps1 -Feed <key>` shows the stored signals that the reference engine no longer reads from the page |
| A model's signal from a Learn table feed carries the wrong row's details, or the wrong date (from 0.6.0) | Two known limits of reading every matching table. A model listed in two matching tables isn't reduced to one row. And where a profile takes its date from a heading, as `ML-PR` does, every matching table gets one heading's date. None of the three seeded pages does either today | Check the signal against Microsoft's page. There is no fix in 0.6.0: raise an issue (Operations Runbook, section 7) |
| `setup/dev/Test-FeedParity.ps1` reports a stored signal that the page no longer lists | Change Radar keeps a signal it has collected when Microsoft takes its row off the page. After the 0.6.0 upgrade the install test showed one for `ML-CSM` | Expected: nothing to do |
| The Radar page says a source has stopped, a stopped-source card or email arrives, or `Test-Install.ps1` fails a source as `stopped` (from 0.6.0) | The source has gone too long without a good run: 48 hours for a daily source, 6 for service health and Message Center. Its runs failed, or never started because its flow is off | Operations Runbook, 4.6: fix the cause, then one good run clears it at the next check |
| A source that failed this morning isn't reported as stopped (from 0.6.0) | Expected. A daily source is reported after 48 hours without a good run, usually on its second failed morning, so one bad morning sends nothing | Its failed run still shows in Collection runs and in `Test-Install.ps1`. To be told sooner, lower `source_stopped_hours` (Admin Tuning Guide, section 9) |
| Matching or rating is reported as stopped at 10:00 UTC and has cleared by 14:00 (from 0.6.0) | The morning's run was still going at the 10:00 check, the day after a failed one | Nothing to do if it clears |
| The Radar page says Change Radar hasn't checked its sources for some hours, or `Test-Install.ps1` fails `check sources` (from 0.6.0) | **Change Radar: check sources** is off or failing, or the Dataverse connection is broken | Switch the flow on, or open its run history in Power Automate to see the failing step. After a pause of more than 8 hours every source's count starts again, so the sources aren't all reported at once |
| A regulatory feed (`EU-`, `UK-`, `US-`) is on but nothing arrives | **Change Radar: collect JSON feeds** is off: a flow that's new in an upgrade can arrive switched off (it did in install test run 3; the two that 0.6.0 adds arrived on in run 7). The EU feeds other than `EU-DSE`, and `US-FR`, are JSON feeds | Switch the flow on in the solution. `Test-Install.ps1` names any core flow that's off |
| legislation.gov.uk refuses requests, or the UK feed fails | `feed_user_agent` isn't set, so the collector doesn't name your organisation as the site's fair use policy asks | `./setup/Import-Config.ps1 ... -FeedUserAgent '<organisation (contact)>' -Apply` |
| `Import-Feeds.ps1 -Activate EU-AIA,UK-DUAA` switches nothing on (0.4.0) | Through `pwsh -File` the list arrives as one string | From 0.4.1 the script splits it. On 0.4.0, run it with `&` in a PowerShell session, or pass one key at a time |
| A regulatory item reads "Published" though it's a binding act (0.4.0) | The 0.4.0 register reader labelled every whole-document row as guidance | Fixed in 0.4.1: run `Import-Register.ps1 -Apply` with the 0.4.1 files |
| The Book of News collector gets HTTP 403 | The site blocks requests without normal headers | The collector sends `Accept` headers and an honest user agent; if it still fails, leave the feed off. Change Radar never imitates a browser |
| Dataverse detail: 403 in one environment | The reader's application user doesn't exist there | Run `New-ReaderIdentity.ps1` for that environment, and add its URL to `detail_environments` |
| The Radar page says **Your estate is still loading**, or `Test-Install.ps1` reports items waiting (from 0.6.0) | The estate collection saves at most `estate_max_changes_per_run` new or changed items a night (ADR 0040). A first load of a large estate, or a day of many changes, takes several nights. Counts may be low until it finishes | Wait: the line goes when nothing is waiting. If `Test-Install.ps1` warns that the number waiting has grown every night for a week, raise `estate_max_changes_per_run` if your licence allows (Requirements) |
| An estate collection run's name starts `INCOMPLETE` (from 0.6.0) | The run couldn't be sure it saw the whole estate, and its name gives the reason: a part of Microsoft's inventory couldn't be read; the number of items read was too far from the total the inventory reports; nothing was read; the look-up of stored items that were no longer listed failed; or more items would have been marked as gone than the safety limit allows (more than `estate_gone_limit_percent` of the stored items, which is 20% unless you changed it, and more than 20 of them). What changed was saved, but nothing was marked as gone that night | Usually right the next night. If it repeats, read the run's name and its **Gaps**. The safety limit repeats every night until someone acts: if the items really have gone, raise `estate_gone_limit_percent` for one night; if they haven't, check that the connection's account can still see every environment |
| `Test-Install.ps1` warns that items couldn't be saved in the last estate run (from 0.6.0) | Saving an item failed. The run's name gives the number as `not saved` | They are tried again the next night. If the number stays, open the flow's last run in Power Automate to see the failing step |
| The Radar header shows an old date or a lower access tier | A collector hasn't run, or ran with reduced access | Read the collection runs' gaps column |

## 4. AI steps

| Symptom | Cause | Fix |
|---|---|---|
| Fingerprint or assess runs fail; no new ratings | AI capacity used up or not allocated | Allocate AI Builder credits or Copilot Credits to the environment; the next night continues |
| Deferred estate assessments every night | `assessment_max_per_run` is lower than your estate needs | Raise it (Admin Tuning Guide, section 7) |
| Ratings change wording or level after a date in Microsoft's calendar | Microsoft migrated the prompt model (for example on 2 December 2026) | Expected; rerun the fingerprint test set and review overrides |
| The same change is rated Medium one night and Low another | The generic impact is the AI's judgement and can vary | Override the rating, with a reason; it stays |
| A rating's **Who acts** says "No action", or shows nothing, though its recommended action asks someone to act (from 0.6.0) | Who acts is the AI's answer, and it is unproven in 0.6.0: in the upgrade trial, both ratings made with the new prompt came back with nobody to act. A rating made before the upgrade shows nothing until the AI rates the change again | Go by the recommended action and the rationale |

## 5. Matching and ratings

| Symptom | Cause | Fix |
|---|---|---|
| A change you know touches you shows no exposure | Its fingerprint is waiting for review, uses only scope facets (which never expose alone), or the asset isn't in the inventory | Check the signal's fingerprint and the Review page; check the asset in the Assets view |
| An exposure you fixed is still open | Matching runs once a night | Wait for the 06:00 UTC run: it becomes **No longer matches** |
| An app, flow or agent you deleted is still listed (from 0.6.0) | Change Radar keeps an item that has gone from the tenant, and marks it **Gone since** with the date. It no longer counts as affected: matching closes its exposures the same night | Nothing to do. The app lists them under **Gone from the tenant**; the Radar page shows "Gone since" beside one whose exposure hasn't closed yet |
| `Test-Install.ps1` warns that rating ran without the night's matching (from 0.6.0) | Rating waits for the night's matching to end, for up to two hours, then goes on without it. Matching is off, didn't start, or ran for longer than two hours. A match run that failed doesn't cause this: it still records its run, so rating goes on, and the failure shows under `match` | Check the match flow's last run in Power Automate. New exposures are rated the next night |
| Rating started by hand takes up to two hours before it rates anything (from 0.6.0) | It waits for a matching run started the same day (UTC), and none has been recorded | Run **Change Radar: match exposures** first, then rating |
| After upgrading to 0.6.0, a change rated None with nothing affected still has texts that describe items as affected | Its rating dropped to None under an earlier release. From 0.6.0 the texts are written to say nothing is affected when a rated change's last affected item closes (this has passed its tests but hasn't yet happened in a live environment); the upgrade doesn't rewrite a rating that was already None | Nothing to do: the rating and its count of affected items are right (Installation Guide, Upgrade) |
| A Microsoft system component shows as an exposure | Some components Microsoft ships are matched before their solution is known | These are labelled and not rated; dismiss if they recur |
| Exposures change after you reject a fingerprint | Expected: rejecting can close or widen a group | Read the effect preview on the Fingerprint review page before you click |

## 6. Alerts

| Symptom | Cause | Fix |
|---|---|---|
| No cards at all | Handlers ship off; or no destination is set; or the Teams connection broke | `Set-Handlers.ps1` lists each handler's state and warns about a missing connection or destination |
| Handler runs fail with "no destination" | `alert_destinations` and `alert_recipient` are both empty | Set a destination (Config) |
| One destination gets nothing, others do | A bad entry: wrong user name or channel id | The handler run names the bad entry; fix it |
| Dozens of incident cards on the first night | An older release raised a card for incidents already over | Fixed: an incident already over when first seen raises no card. Upgrade |
| Runs queued for more than a day | Their handler is off | Expected while it's off; `Test-Install.ps1` reports them |
| Email alerts don't arrive | Email handlers ship off, and need an Office 365 Outlook connection the data policy allows | Turn on Notify-Email and Digest-Email with `Set-Handlers.ps1`; check the data policy |
| A source has stopped but no card or email arrives (from 0.6.0) | The two **Stopped sources** subscriptions ship disabled, and an upgrade leaves them disabled even where Notify-Teams or Notify-Email is already on. Or the Teams, Outlook or Dataverse connection is broken. No stopped-source card or email has yet been sent for real with 0.6.0 | Enable the subscription (Operations, Subscriptions). The Radar page and `Test-Install.ps1` show stopped sources without it |
| A change is assigned but no Planner task is made (from 0.6.0) | Create-Planner-Task ships off, with its subscription disabled. Or the assignment is to nobody, or isn't in the live estate | Set it up and switch it on (Operations Runbook, 5.12). No Planner task has yet been made for real with 0.6.0 |
| A Create-Planner-Task run is Failed, and its detail starts `No task made: the environment variable crdr_plannerplan must hold` (from 0.6.0) | The handler is on, but `crdr_plannerplan` still has its default, `not set`, or doesn't name a plan | Set it (Configuration Reference). `Set-Handlers.ps1` warns about it when you switch the handler on, and `Test-Install.ps1` fails it while the handler is on |
| A Create-Planner-Task run is Failed for another reason (from 0.6.0) | Planner refused the call, or someone deleted the task in Planner. The run's detail may say only "Failed: see the flow run" | Open the failed run in the flow's history (Power Automate, Solutions, ChangeRadarHandlers), and check that the connection's account is a member of the group that owns the plan (Configuration Reference). If the task was deleted, clear **Planner task** on the signal's form: the next assignment makes a new one. If the detail says the task was made but its id couldn't be saved, put that id in **Planner task**, or the next assignment makes a second task |

## 7. The app and the pages

| Symptom | Cause | Fix |
|---|---|---|
| A new menu entry doesn't appear | The app's menu can lag a change by over an hour | Wait; or open the view directly |
| A column added recently is missing from a page | The page uses the app's cached table metadata | Reload the page once |
| The **Demo data** switch is refused | Only Change Radar Admins can change settings | Ask an admin |
| The Radar shows the demo organisation | Demo data is on: every view shows the demo estate under a banner | Switch it off in the header (Admin) |
| Someone can't open the app | No Change Radar role, or no premium Power Apps licence | Assign the role and licence (User Guide, section 4) |
| An exposure's status or a rating's override can't be changed on its form (from 0.6.0) | Both are read-only on the forms, so that each change is recorded in the decision log first | Use **Review** on the change on the Radar page (new in 0.6.0, and not yet tried in a live environment). It needs Change Radar User or Admin: a Viewer sees no buttons |

## 8. Ask Change Radar

| Symptom | Cause | Fix |
|---|---|---|
| The agent answers but shows no data | The person asking has no Change Radar role: the agent reads as them | Assign a Change Radar role |
| The agent refuses to change something | By design: it has no tool that writes | Use the app |
| `Test-Install.ps1` reports the agent's own connection reference (`crdr_AskChangeRadar...`) as not bound | It belongs to the agent's Dataverse tool, which reads as the person asking, and the install gives it no connection. From 0.6.0 the check reports this as information; before, it failed | Expected. That the agent answers with it unbound hasn't yet been shown in a clean install: ask it a question to check |
| The agent isn't in Teams | It hasn't been added to the Teams and Microsoft 365 Copilot channel, or shared | Installation Guide, step 8 |
