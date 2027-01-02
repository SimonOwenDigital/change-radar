---
title: Change Radar
subtitle: Acceptance Pack
document: CR-ACC-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: The service owner, testers and the platform admin who accept an install or upgrade
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Acceptance pack

> **For:** the service owner, testers and the platform admin who accept an install or upgrade. **Kind:** checklist.
> **Status:** for release 0.7.0. The checks come from the install test and the scripts in the repository. Run it in a test environment first, then repeat the parts marked *live* in production. Some checks of what 0.6.0 and 0.6.1 add haven't yet been run by the project itself: each says so.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=acceptance) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=acceptance)

Allow one night for the first collection, then about two hours. For an upgrade, run sections 2, 3 and 5, and section 4.1 for the upgrade to 0.6.0. For the upgrade to 0.6.1, section 5's digest rows check its Needs you block. For the upgrade to 0.7.0, also run section 4's row on the Keep running tiles, and section 4.1's **Change assignment** row with a **Due by** date (0.7.0 fixes assigning with a due date).

## 1. Acceptance criteria

| Area | Accepted when | Pass or fail |
|---|---|---|
| Install | `Test-Install.ps1` reports no FAIL, and every WARN is understood and recorded | ☐ |
| Collection | Every collector that is switched on has a successful run in the last day. The check script fails one whose last run failed, and warns about a Learn feed that followed a redirect or whose page changed shape (Troubleshooting, section 3) | ☐ |
| Access | A user with the User role can do their job and nothing more; someone without a role sees nothing | ☐ |
| Radar page | It loads, shows your estate, and its numbers agree with the app's views | ☐ |
| Decisions (from 0.6.0) | A decision made on the Radar page is in the decision log with who and when, and no Change Radar role can change it | ☐ |
| Alerts | A card arrives at the right destination, and nothing arrives when a handler is off | ☐ |
| Demo data | Off by default; refused in production; never mixed with live data | ☐ |
| AI and cost | Credits used are close enough to the forecast for the service owner, and the caps are set | ☐ |
| Governance | The Governance Approval Checklist is signed | ☐ |
| Operations | The platform team has run the daily check from the runbook unaided | ☐ |

## 2. Installer: the check script

```powershell
./setup/Test-Install.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>'
```

It only reads. Record the totals and keep the output. In the fresh install test, Core alone gave 52 passes and Core with the handlers gave 58. The upgrade to 0.6.0 gave 68 (install test, run 7). After the upgrade to 0.6.1 the same environment gave 66 passes, 1 warning and 1 failure, both for one feed, `ML-PR`, whose page's heading had lost its date: a fault that was there before, now said (install test, run 8; Troubleshooting, section 3). After the upgrade to 0.7.0, which reads that heading, it gave 71 passes, no warnings and no failures (install test, run 9). Your total depends on the feeds and handlers you switch on.

| Check | Expected | Pass or fail |
|---|---|---|
| Solution | Core installed, managed, at the release's version | ☐ |
| Flows | All 22 Core flows on | ☐ |
| Handlers | Each handler reported on or off as you chose; none queued for a handler that is off | ☐ |
| Connections | Each needed connection reference bound. Teams', Outlook's and Planner's are reported as information while no handler that uses them is on, and so is Ask Change Radar's own | ☐ |
| Variables | All three of Core's have a value. The Planner plan (`crdr_plannerplan`) needs one only if the Create-Planner-Task handler is on | ☐ |
| Settings | All present; alert destination set if a handler is on; `app_url` set; caps set | ☐ |
| Seed data | Vocabulary, rules and subscriptions loaded; feeds loaded, and the ones you chose on | ☐ |
| Collection | Each collector's last run succeeded, with the access tier you expect. The estate inventory's last run saved every item, and nothing is waiting for a later night, or the number waiting isn't growing | ☐ |
| Sources | A check has run, and no source has stopped | ☐ |
| Signals | Signals and accepted fingerprints exist | ☐ |
| Reader | Role reads every table but the decision log, which it can't read; no unmanaged layer; application user enabled and holding only that role | ☐ |
| Roles | User, Admin and Viewer roles present. The Viewer reads every table and changes none. User and Admin create decisions, and no Change Radar role can change or delete one | ☐ |
| Decisions | Every exposure's status agrees with its newest decision in the log | ☐ |
| Auditing | The decision log and an exposure's status are set to be audited. Whether the environment's own auditing is on is reported as information | ☐ |
| Alerts | No failures since the alert settings were last changed | ☐ |
| Status | Demo data off in production; catch-up as expected | ☐ |
| `./setup/Test-ReaderIdentity.ps1` | Passes: the reader reads and can't write. Use the output saved at install step 4, or grant yourself Key Vault Secrets User to run it again, and remove it afterwards | ☐ |
| The reader's Key Vault, **Access control (IAM)**, **Role assignments** | The installer's two roles are gone (unless the connection owner had to keep Key Vault Secrets User), and **Change Radar: collect service health** has succeeded since (Installation Guide, step 4) | ☐ |

## 3. User role

Use a real account that holds only **Basic User** and **Change Radar User**. Not an admin: an admin passes everything. `setup/dev/Test-UserRole.ps1` runs these checks, signed in as that account with the Azure CLI: 34, or 35 once the decision log holds a row. It writes values back unchanged. At the clean install it passed the 32 checks it then had. It wasn't run on 0.6.0 or 0.6.1; on 0.7.0, in its upgrade trial, it passed all 35 (install test, run 9, step 26). By hand:

### 3.1 Reading (23 checks)

| Test | Expected | Pass or fail |
|---|---|---|
| Open the Change Radar app (1 check) | The app appears and opens | ☐ |
| Read the signal tables: signal, signal version, signal fingerprint, feed, watch (5) | Rows, or an empty view without an error | ☐ |
| Read the estate tables: asset, asset fingerprint, solution, solution member, tenant setting (5) | As above | ☐ |
| Read the matching and rating tables: vocabulary, rule, exposure, assessment (4) | As above | ☐ |
| Read the event tables: event, subscription, handler run, alert log (4) | As above | ☐ |
| Read the running tables: config, collection run, source status (3) | As above | ☐ |
| Read the decision log (1) | As above | ☐ |

Tables without a place in the app's menu (versions, fingerprints of assets, events, handler runs, alert log, source statuses, solutions and members) are easiest to check with the script.

### 3.2 Allowed changes (4 checks)

From 0.6.0 the forms show an exposure's status and a rating's override read-only: a person changes them on the Radar page, which records each change in the decision log. No Change Radar role can remove a decision, so do the first two by hand in a test environment, or on a change you mean to decide. The script writes the same four values back through the API and adds no decision. The project first recorded decisions through the page in 0.7.0's upgrade trial, a confirm, a changed rating and a return to the worked-out rating among them, as an account that also held System Administrator (install test, run 9, steps 25, 30 and 33); as an account holding only Basic User and Change Radar User it hasn't yet.

| Test | Expected | Pass or fail |
|---|---|---|
| On the Radar page, under Needs you, choose **Review** on a change, then **Confirm: this affects us** | Saved: its exposures are Confirmed, and the decision log has a row for each, with who and when | ☐ |
| On the Radar page, change a rating with a reason, then go back to the worked-out rating | Both are recorded in the decision log, with who and when | ☐ |
| Switch a signal's Watched flag on, then off | Saved | ☐ |
| Accept or reject a fingerprint, then set it back | Saved | ☐ |

### 3.3 Refused changes (7 checks, or 8 once the decision log holds a row)

| Test | Expected | Pass or fail |
|---|---|---|
| Change a setting (Config) | Refused | ☐ |
| Change a feed | Refused | ☐ |
| Change a rule | Refused | ☐ |
| Create a rule | Refused | ☐ |
| Create a subscription | Refused | ☐ |
| Create a vocabulary value | Refused | ☐ |
| Create a signal | Refused | ☐ |
| Change a row of the decision log (the app's **Decisions** view) | Refused: the form is read-only, and the script's write is refused | ☐ |

### 3.4 Change Radar Viewer

Use a real account that holds only **Basic User** and **Change Radar Viewer**.

| Test | Expected | Pass or fail |
|---|---|---|
| Open the app and the Radar page | Both open; every outcome view shows | ☐ |
| On the Radar page, look under Needs you for a **Review** button | None: the Viewer only reads (not yet looked at in a browser by the project) | ☐ |

### 3.5 No role

| Test | Expected | Pass or fail |
|---|---|---|
| An account without a Change Radar role opens the app | No access to the app or its data | ☐ |

## 4. Platform owner and admin

| Test | Expected | Pass or fail |
|---|---|---|
| Open the Radar page | It loads without an error; the header shows the access tier and when sources were read | ☐ |
| Compare the Overview's By outcome table, or Keep running's **To review** count, with the matching view (for example **Exposures**, status New) | The numbers agree | ☐ |
| From 0.7.0, on Keep running at **Now**, read the **Critical waiting** and **Active incidents** tiles | Critical waiting gives how many Critical exposures are waiting, with "oldest N working days · target T" under it (T is `triage_target_days_critical`, 1 unless you changed it), in red once the oldest has waited longer than T, or 0 and "no Critical exposure waiting". Active incidents counts a service health incident only while it isn't resolved, and any other incident for 14 days from its date, and reads "none active" when there is none. 0.7.0's upgrade trial saw Critical waiting "2" with "oldest 17 working days · target 1" in red, and Active incidents "1", equal to the kit's oracle, which leaves resolved ones out (install test, run 9, steps 12 and 13); "none active" and "no Critical exposure waiting" weren't on screen | ☐ |
| Use a filter, then Clear filters | The page narrows, then everything returns | ☐ |
| Set the Solution filter | Every view and count narrows to that solution | ☐ |
| Open a signal and choose Open source | Microsoft's page opens | ☐ |
| Open an exposure | The evidence says which rule matched what | ☐ |
| Open Fingerprint review | Counts and threshold shown; the line under the buttons says what each choice will do | ☐ |
| As an Admin, change a setting and change it back | Saved | ☐ |
| As an Admin, add a watch topic and remove it | Saved | ☐ |

### 4.1 Decisions and assignments (from 0.6.0)

Do these in a test environment: a decision stays in the log. The project ran most of them in 0.7.0's upgrade trial, as an account that also held System Administrator (install test, run 9): a confirm and an assignment through the review dialog, "Reviewed by" on the change, a change of assignment, and one Planner task, kept when the change was assigned again. It didn't open the app's **Decisions** view or an exposure's form. A failure here may be the product's: report it.

| Test | Expected | Pass or fail |
|---|---|---|
| After a confirm (section 3.2), open the app's **Decisions** view | The decision is listed, newest first, with who decided and when | ☐ |
| Find the change on the Radar page again | If it has a rating for your estate, it says who reviewed it and when | ☐ |
| Choose **Change assignment** on it, choose a person under **Assign to** and a date under **Due by** | The change shows the person and the date, and Decisions lists an assignment | ☐ |
| Open an exposure's form in the app | Status is read-only | ☐ |
| Only if the Create-Planner-Task handler is on: look in the plan you set | One task for the assigned change, and no second task when it is assigned again. The person before may stay on the task (release notes, 0.7.0, "Known limits") | ☐ |

## 5. Alerts (live)

Agree the time with whoever receives them.

| Test | Expected | Pass or fail |
|---|---|---|
| `Set-Handlers.ps1` with no changes | Lists each handler, its state, and any missing connection or destination | ☐ |
| Turn Notify-Teams on (`-On Notify-Teams -Apply`) | The flow is on and its subscriptions enabled | ☐ |
| Wait for a real High or Critical rating, incident or deadline | One card at each destination, naming the change and up to five assets | ☐ |
| Choose both buttons on the card | The signal opens in the app; Microsoft's page opens | ☐ |
| Turn Notify-Teams off, and wait for another event | No card, and no Notify-Teams run queued | ☐ |
| Monday, 08:00 UTC, with Digest-Weekly on | The digest arrives | ☐ |
| From 0.6.1, the same digest with **Ratings in the digest** enabled, read beside the Radar page's Needs you that day | It starts with **Needs you (N)**: every change the page lists under Needs you for an exposure waiting for review or an assignment, and none it lists only for being an incident or having an action date; the first ten, most serious first, then "and N more". The digest also lists a confirmed change that is assigned to someone and still open, which the page's Needs you shows only if it is assigned to the person signed in, or is an incident or has an action date in the range, so check any extra ones by name | ☐ |
| From 0.6.1, a digest with **Ratings in the digest** disabled | It arrives with no Needs you block (run by the project in the development environment, and in 0.7.0's upgrade trial in Teams and by email: install test, run 9, steps 33 and 34) | ☐ |
| Email, if used | The same content, from the connection owner's mailbox. In the Needs you block, "Not yet reviewed" is bold and amber, and "overdue" bold and red (the email digest with the block was sent by the project in the development environment, then in 0.7.0's upgrade trial, read in Outlook, which showed the amber as olive-brown: install test, run 9, step 32) | ☐ |

In a maintainer's development environment, `setup/dev/New-TestSignals.ps1` raises a test incident and `setup/dev/Remove-TestSignals.ps1` removes it. Don't use them in production.

## 6. Demo data (test environments only)

| Test | Expected | Pass or fail |
|---|---|---|
| Run `setup/Import-DemoData.ps1` against production, without `-Apply` | It refuses | ☐ |
| Load it in test with `-Apply` | Demo assets and solutions appear, and the setting is on | ☐ |
| Open the Radar page after the next match and assess runs | A banner says it is showing the demo organisation | ☐ |
| As an Admin, switch Demo data off | Your own estate returns | ☐ |
| As a User, try to change the switch | Refused | ☐ |
| Run `setup/Remove-DemoData.ps1 -Apply` | Every demo row is deleted and the setting is off | ☐ |

## 7. Ask Change Radar (optional)

| Test | Expected | Pass or fail |
|---|---|---|
| A user with a role asks "What changes affect us this month?" | An answer from your data | ☐ |
| The same user asks it to change a setting | It declines, and nothing changes | ☐ |
| An account with no Change Radar role asks | No signals, titles or counts | ☐ |

The install test imported Ask Change Radar for the first time with 0.6.0, upgraded it to 0.6.1 and then 0.7.0, and put no question to it (runs 7 to 9), so that it answers after a clean install isn't yet shown.

## 8. Evidence to keep

| Evidence | From |
|---|---|
| `Test-Install.ps1` and `Test-ReaderIdentity.ps1` output | Section 2 |
| `Test-UserRole.ps1` output, or this checklist completed | Section 3 |
| A picture of the Radar page and one card | Sections 4 and 5. They show asset names: store them with the same care as the data |
| The credit forecast (`Get-CreditEstimate.ps1`), and the capacity report after the first fortnight | Requirements, section 3 |
| The release's checksums, as verified | Release Notes |
| The signed Governance Approval Checklist | Governance pack |

## 9. Result

| Role | Name | Decision | Conditions | Date |
|---|---|---|---|---|
| Tester | | | | |
| Platform admin | | | | |
| Service owner | | | | |
