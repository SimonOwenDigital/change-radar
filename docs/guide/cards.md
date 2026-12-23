---
title: Change Radar
subtitle: Quick Reference Cards
document: CR-USE-02
version: "0.3"
date: 24 November 2026
status: For review
audience: Platform owners and admins, solution owners and makers, leadership, and Change Radar admins
owner: Simon Owen
release: Change Radar 0.6.0
intro: keep
---

# Quick reference cards

> **For:** platform owners and admins, solution owners and makers, leadership, and Change Radar admins. **Kind:** reference, one printed page per role.
> **Status:** describes release 0.6.0. Each card is a summary of the User Guide and the Operations Runbook; where they differ, those documents win.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=cards) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=cards)

## Card 1. Platform owner and admins: daily triage (10 minutes)

| Step | Where | What to do |
|---|---|---|
| 1. Cards | Teams | Read any card: incident, High or Critical rating, deadline at 14 or 3 days, model change, watch match, and a regulatory date or a stopped source if that card is switched on (a regulatory date is for awareness only). **Open in Change Radar** or **Open source** |
| 2. Keep running | Radar page (Viewing as Platform Admin lands here, for Now) | The tiles: exposures to review and the oldest waiting against your target (2 working days, 1 for Critical), actions due, incidents. Then any line above Needs you: **Waiting for you** (what is assigned to you, and what is overdue), a source that **has stopped**, or **Your estate is still loading** |
| 3. Needs you | Keep running | Work down the list, oldest and most serious first. **Who acts** narrows it to Admins, Makers or End users. **Not yet reviewed** under a change means only the AI has looked at it |
| 4. Exposures | **Radar** page, Keep running, **Needs you** | Select **Review**: **Confirm** if real (and assign it, with a date), **Dismiss** if not, with a reason |
| 5. Ratings | The same **Review** dialog | Wrong for your estate? **Change the rating**, with a reason |
| 6. Fingerprints | **Fingerprint review** page | Accept or Reject what's waiting. Read the preview line first. Takes effect at 06:00 UTC |
| 7. Decide | The Radar page's review dialog, then your own change or ticket process | Who does the work, by when. Change Radar records who a change is assigned to and when it is due; the work is tracked in your own tool |

**Monday (20 minutes):** read the digest (08:00 UTC); on Keep running, switch to **90 days** and check **What lands when**; open **Estate** for technical debt; review the **Watch list**.

**Exposure statuses:** New (found, not looked at) · Confirmed (you agree) · Dismissed (not relevant) · No longer matches (closed by the next match: the item was fixed or changed, or has gone from the tenant).

**New in 0.6.0, and not yet proven in use:** who acts, the Planner task, the stopped-source card, and the Radar page's review dialog and new lines above Needs you, which hadn't been checked in a browser when 0.6.0 was released (User Guide, sections 3.1, 3.3 and 3.7). The weekly digest doesn't carry who acts, who reviewed a change or who it is assigned to.

## Card 2. Solution owners and makers

| When | Do |
|---|---|
| You're told a change touches your solution | Open the link, or the Radar page with the **Solution** filter set to your solution: every view narrows to it |
| You want to know why | Open the **exposure**: which asset, which rule, what evidence |
| You want the detail | Open the signal, then **Open source** for Microsoft's page. Read the rating's **recommended action** |
| A change is assigned to you | It is listed in **Needs you** on Keep running whatever its date, with its due date. The **Waiting for you** line above the list (**Show it**) shows only what is assigned to you. If your organisation has switched on Planner tasks, you also get a task with the change's summary and a link |
| You fix it | Update the flow, move the prompt to a supported model, change the connector or setting |
| You've fixed it | Nothing to close. At the next nightly match the exposure becomes **No longer matches** |
| You're not sure what it means | Ask **Ask Change Radar** in Teams, if your organisation uses it: "What changes affect my solution this month?" |
| You want to follow a change | Switch on **Watched** on the signal: a card arrives when it changes |

**Remember:** a rating's generic impact is the AI's judgement. If it's wrong for your solution, tell your platform team, who can override it.

## Card 3. Leadership: the weekly read (5 minutes)

| Read | It tells you |
|---|---|
| The Monday digest (Teams, 08:00 UTC) | The week's new and changed changes, newly affected assets, ratings, model changes and watched items. If your admin has switched it on, a **Regulatory change, for awareness** block lists new regulatory items |
| **Obligations**, Regulatory change | What's changing in law and official guidance (EU, UK, US federal), newest first, with a link to the official text. Filter by **Jurisdiction**, **Time frame** and, when the register has sector rows, **Sector**. Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you |
| The Radar page's **Overview** | Everything in the next 12 months as one radar: the six outcomes as sectors, now at the centre. Orange pushes (a risk or a must-do), blue pulls (an opportunity) |
| **Home** (choose your role in **Viewing as**) | A card for each outcome you lead or take part in, with its numbers and top items, and the themes building up |
| **What lands when**, at the foot of each outcome | Its changes by week, or by month over 12 months, stacked by rating. Switch to **Matrix** for what matters most and when it lands |

**Questions worth asking each week:**

- Is anything High impact in the next 30 days without an owner?
- Are any deadlines in the next two weeks?
- Has a model change affected anything we rely on?

## Card 4. Change Radar Admin: configuration and health

| Task | Where |
|---|---|
| Check last night's runs | Operations, **Collection runs**: each collector Succeeded; read **Gaps** |
| Check alerts can go out | `./setup/Set-Handlers.ps1` (no `-Apply`): lists each handler, whether it's on, and any missing connection or destination |
| Who gets alerts | Config: `alert_destinations` (`chat:`, `channel:`, `email:`) and `alert_recipient` |
| Turn a handler on or off | `./setup/Set-Handlers.ps1 ... -On <name> -Apply` (or `-Off`) |
| Credit caps | Config: `fingerprint_max_per_run`, `rating_max_per_run`, `assessment_max_per_run` |
| Credit forecast | `./setup/Get-CreditEstimate.ps1` (read-only) |
| Full health check | `./setup/Test-Install.ps1` (read-only) |
| Sources | Operations, **Feeds**: the **Active** column |
| Regulatory sources | Set `feed_user_agent` first: `./setup/Import-Config.ps1 ... -FeedUserAgent '<your organisation (contact)>' -Apply`. Then `./setup/Import-Feeds.ps1 ... -Activate EU-AIA,UK-DUAA -Apply`. All nine ship switched off |
| Regulatory register | After each upgrade: `./setup/Import-Register.ps1 ... -Apply` loads the release's snapshot |
| Regulatory cards and digest | Four subscriptions ship off: Regulatory change in the digest, Regulatory change in the email digest, Regulatory dates to Teams, Regulatory dates by email. Switch them on in Operations, **Subscriptions**, with their handler on. Each carries the claim-limits line and lists none of your assets |
| Stopped-source alerts | Two subscriptions ship off: Stopped sources to Teams, Stopped sources by email. Switch them on in Operations, **Subscriptions**, with their handler on. The Radar page's line above Needs you shows either way |
| Planner tasks for assigned changes | The Create-Planner-Task handler ships off, because it writes outside Change Radar. Set `crdr_plannerplan`, bind a connection to `crdr_planner`, then `./setup/Set-Handlers.ps1 ... -On Create-Planner-Task -Apply` (Configuration Guide) |
| The decision log | Radar page, Obligations, **Evidence of response**; or **Decisions** in the app's menu, with **Export to Excel**. No Change Radar role can change or delete a row |
| What has gone from the tenant | **Assets**, the **Gone from the tenant** view |
| Watch topics | Radar, **Watch list**: words to find, also one of, words to ignore, Active |
| Demo data | The **Demo data** switch in the Radar page header. Never in production |
| Settings Change Radar can't read | Operations, **Tenant settings** |

**Yearly:** renew the reader's certificate before it expires (Key Vault emails 30 days before; Operations Runbook 5.6). **Quarterly:** review who holds the User, Admin and Viewer roles and who receives alerts.
