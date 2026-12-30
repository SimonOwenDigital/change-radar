---
title: Change Radar
subtitle: User Guide
document: CR-USE-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Platform owners and admins, solution owners and makers, and leadership
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# User guide

> **For:** Platform Admins, CoE Leads, governance and compliance, architects, business sponsors, FinOps, solution owners and makers, and leadership. **Kind:** how-to, by role, then a reference to each screen.
> **Status:** describes release 0.7.0. Screens are described in words; all names and examples come from the demo organisation, never a real tenant.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=user-guide) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=user-guide)

**In your organisation.** Microsoft changes Power Platform and Copilot every week, and the work of keeping up usually falls on a few admins reading Message Center by hand. Change Radar turns that into a short daily routine: one page that shows what touches your estate and when, cards for what's urgent, and a digest for everyone else.

From 0.5.0 the page goes one step further. It doesn't only list what's changing and what it touches: it arranges the changes by what they mean for you (keeping things running, your obligations, value, the capabilities you need, adoption and your estate) and by who you are. Deciding what to act on, when and how stays with you and your colleagues. Change Radar shows the picture; it never makes the decision. From 0.6.0 it also records what you decide about each change, with who, when and why, and lets you assign a change to someone with a due date. For how this kind of routine lets governance scale without a bottleneck, see [Scalable Governance](https://www.empoweryour.world/modellibrary/01-scalable-governance?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=user-guide) on Empower Your World.

## 1. Words you'll see

| Word | Means |
|---|---|
| **Signal** | One change Microsoft is making: a Message Center post, a roadmap item, a service incident, a retirement, a blog or licensing update |
| **Horizon** | When a signal lands: **Now** (action needed soon), **Imminent** (within about three months), **Future** |
| **Fingerprint** | What a signal touches, in a shared vocabulary: products, connectors, capabilities, models and so on |
| **Asset** | One of your apps, flows, agents or prompts |
| **Exposure** | This change touches this asset. It shows the evidence: which rule matched what |
| **Rating** | How much a change matters: **generic** (to anyone) and **for your estate**, from Low to Critical. The generic rating is the AI's judgement; the estate rating adds weight for production assets and near deadlines. Labelled as an assessment, and overridable |
| **Watch** | A signal or topic you follow, so you're told when it changes |
| **Demo data** | A made-up organisation for training and evaluation. When it's on, the Radar shows the demo estate instead of yours, under a banner |
| **Outcome** | What a change means for you, in six: **Keep running** (what could break what you run), **Obligations** (security, privacy, AI and regulatory change), **Value** (opportunities and costs), **Capability** (what you need to build), **Adoption** (what reaches your people) and **Estate** (what's retiring or breaking). A change can belong to several. Which ones is decided by rules your admin can edit |
| **Viewing as** | Your role on the page: Platform Admin, CoE Lead, Governance and compliance, Architect, Business sponsor or FinOps. It sets where you land, the time range and the order of the outcomes. It hides nothing |
| **Push and pull** | On the Overview: a **push** is a risk or a must-do (a retirement, a breaking change, a regulatory date, something needing action); a **pull** is an opportunity |

## 2. Your routine, by role

Choose **Viewing as** at the top of the Radar page once; your browser remembers it, and the page opens where your routine starts. Every outcome stays open to everyone, so one person can follow several routines.

### 2.1 Platform Admin: each working day (10 minutes)

1. **Check Teams** for cards: a service incident, a High or Critical rating, a deadline 14 or 3 days away, a model change, or a watch match. Each card has **Open in Change Radar** and **Open source** buttons.
2. **Open the Radar page.** You land on **Keep running**, for **Now**. The tiles show how many exposures are waiting for review and how many of them are Critical, how long the oldest of each has waited against its target (2 working days by default, 1 for Critical), the actions due in 14 days and the incidents (a service health incident until it is resolved, any other for 14 days from its date).
3. **Work down Needs you,** oldest and most serious first: select **Review** on each change, then confirm it if it is real, or dismiss it if it isn't (section 3.3). An exposure waits until someone decides, whatever the change's date. A line above the list, **Waiting for you**, says what is assigned to you and whether any of it is overdue.
4. **Change a rating** where the AI is wrong for your estate (section 3.4).
5. **Review fingerprints** waiting on the Fingerprint review page (section 3.5). Usually none or a few.
6. **Decide who does the work** on anything confirmed. In the review dialog you can assign the change to a person, with a due date (section 3.3). Track the work itself in your own change or ticketing process.

### 2.2 Platform Admin: each Monday (20 minutes)

1. Read the **weekly digest** in Teams (08:00 UTC).
2. On **Keep running**, switch the range to **90 days** and use **What lands when** to check nothing important is unowned.
3. Open **Estate**: **Technical debt** lists the breaking and retiring changes that still touch your assets.
4. Skim the **Watch list** and add a topic if something new is worth following.

### 2.3 CoE Lead: each week

You land on **Home**, for **90 days**: one card for each outcome you lead (Value, Capability, Adoption) or take part in (Keep running, Estate), each with its numbers and top items.

1. **Value:** the opportunities arriving, by theme, and the licensing and credit changes in **Cost watch**.
2. **Capability:** the capability needs the coming changes point at. They're suggestions from the capability map, not findings.
3. **Adoption:** the new capabilities reaching end users and makers, so you can plan comms, training or champions.
4. **Patterns across the items,** at the foot of Home, shows which themes are building up. Use it when you brief others.

### 2.4 Governance and compliance: each review cycle

You land on **Obligations**, for **90 days**.

1. The tiles split the changes to your risk posture into security, data and privacy, AI and governance controls.
2. **Regulatory change** lists what official sources have published, for awareness. Filter by jurisdiction, by sector (when your register has sector rows) and by dates; **Past dates** shows what has already started to apply.
3. **Evidence of response** lists every confirm, dismiss, rating change and assignment from the decision log, with who decided, when and why. For an audit pack, open **Decisions** in the app's menu and use **Export to Excel**.

### 2.5 Architect: each month and at design reviews

You land on **Home**, for **12 months**. Open **Capability** and **Estate**, and switch **What lands when** to **Matrix** to see what matters most, and when.

### 2.6 Business sponsor and FinOps: each month

You land on **Value**, for **12 months**. FinOps sees **Cost watch** first. Change Radar gives no figures: what a change is worth, or costs, belongs to your value and FinOps work.

### 2.7 Solution owners and makers: when told a change touches your solution

1. Open the link you were sent, or set the **Solution** filter at the top of the Radar page to your solution: every outcome narrows to your solution's assets and the changes that touch them.
2. Open the **exposure** to see the evidence: which of your assets, and why. The card's **Why it matters here** line gives the rating's reasons and recommended action.
3. Read the signal and Microsoft's page (**Open source**).
4. Make the change in your solution: update the flow, move the prompt to a supported model, change a connector or a setting.
5. **Nothing to close by hand:** at the next nightly match, an exposure whose asset no longer matches closes as **No longer matches**.
6. Not sure what a change means for you? Ask **Ask Change Radar** in Teams (section 3.8).

### 2.8 Leadership: each week

Read the Monday digest. For the bigger picture, open the Radar page's **Overview**: one radar of everything coming in the next 12 months, by outcome and by how soon, readable in a minute.

## 3. The screens

### 3.1 The Radar page

The Radar page is the first entry in the app menu.

| Part | What it shows | What you can do |
|---|---|---|
| **Header** | The title, which sources were read and how recently ("Full access: every source is read, and the estate covers the whole tenant") | **Refresh**. An admin also sees the **Demo data** switch |
| **The left-hand list** | **Overview**, **Home** (for your role), then the six outcomes, ordered for you: the ones you lead, marked "you lead", then those you take part in | Select one to open it |
| **Viewing as, Time range, Lists** | Your role; **Now** (14 days), **90 days** or **12 months**; and whether lists show as **Cards** or a **Table** | Your browser remembers each choice |
| **Filters** | Horizon, source, product, theme, impact type, watch list, and **Solution** | They apply to every view and every count, the review queue included. **Clear filters** brings everything back |
| **Overview** | A radar: the six outcomes as sectors and time as rings, with now at the centre and 12 months at the edge. Each dot is a change: orange pushes (a risk or a must-do), blue pulls (an opportunity), larger when it needs action or review. A table beside it gives the same numbers | Select a sector to open that outcome, or a dot to open the change |
| **Home** | A card for each outcome you lead or take part in, with two or three numbers and its top items, and **Patterns across the items**: the themes building up, with counts | Open an outcome; select a theme to list its changes |
| **Keep running** | Tiles for the review queue against your targets, actions due and incidents; **Needs you**, and above it the lines described under "Above Needs you" below | Select **Review** on a change to confirm or dismiss its exposures, change its rating, and assign it to someone with a date. **Who acts** narrows the list to one group (section 3.3) |
| **Obligations** | Tiles by risk area; changes to your risk posture; **Regulatory change**; **Evidence of response** (from 0.6) | Filter Regulatory change by jurisdiction, sector and dates (**This range**, **Past dates**, **Any date**). The Sector filter shows only when the loaded register has sector rows: the register in the release has none, so you see it only with a full edition (EYW's live register subscription). A sector also keeps the items with no sector, which apply to every sector |
| **Estate** | **Technical debt** (breaking or retiring changes that touch your assets, while their exposures are open), what's breaking or retiring in the range, and **By solution** | |
| **Value** | **Opportunities** (new capabilities rated as one, by theme) and **Cost watch** (licensing, credits and capacity) | |
| **Capability** | **Capability needs**: what the coming changes point at, from the capability map, and whether each helps you benefit or cope. Change Radar doesn't record a choice to build, buy, borrow, automate or defer yet: the **Resourcing** buttons can't be selected, and the page says "not recorded yet" beside them | |
| **Adoption** | Tiles by audience; **New capabilities reaching people**. Whether people use them needs usage data Change Radar doesn't read yet. Change Radar doesn't record an enablement status yet, and the page says so | |
| **What lands when** | At the foot of each outcome: a column per week (or month over 12 months), stacked by rating, with a count on each | Select a column to list its changes, or **Show every week**. Switch to **Matrix** for the priority grid: rating by time to land |

**Each change** shows as a card, or a table row: an edge coloured by its rating (one hue, light for Low to dark for Critical, always with the rating in words), its date and how many days away it is (red within 14 days), its reference and solutions, its rating and what it's based on, and chips for **N to review** and **Action**. Where your estate has a rating, **Why it matters here** gives the AI's reasons and recommended action, labelled as an assessment. When a regulatory document arrives both from a feed and from the EYW register, both are kept and each says **Also in the EYW register** or **Also from the … feed**.

**From 0.6.0 a change also shows:**

- **who has to act,** as chips, and one line saying whether a person has reviewed it (section 3.3);
- **Assigned to** and **Due by,** with ": overdue" once the due day has passed, and a **Planner** line once it is assigned (section 3.3);
- **What it touches,** on a card: open it to list each affected item, its kind, its environment and where it is. That reads **In the tenant**, **Gone since** a date followed by "not counted" (section 3.3), or, for a prompt or with demo data, **Last seen** a date;
- **both dates,** on a card, when a Message Center notice gives a later date in its text: for example "Action required by 29 December 2026. The text also gives 19 February 2027." Once Microsoft's own action date has passed, the Overview, **What lands when** and the outcome lists place the change by the date in its text. **Needs you**, ratings and deadline cards stay on Microsoft's date. A fixed rule finds the date, not the AI, and nothing calls it a deadline: read the notice.

**Above Needs you,** on Keep running, up to three lines show, each only when it applies:

- **Waiting for you** says how many changes are assigned to you, and how many are overdue. **Show it** (or **Show them**) narrows Needs you to those; **Show everything** brings the rest back. A change assigned to you is listed in Needs you whatever its date, while something it touches is still open.
- **1 source has stopped** (or **N sources have stopped**) names the sources that have gone too long without a good run, and since when: by default 48 hours, or 6 for service health and Message Center. **See which, and why** lists each one's last good run and latest error. From 0.6.1, when a source's latest run succeeded but read nothing in scope (a page whose layout changed, say), the line says so ("Its latest run read nothing", or how many of them did), the table's last column is headed **Latest run**, and that source's cell begins "Read nothing:". A page that was read only in part, and gave at least one row in scope, is shown as a latest error, as before. A source that has stopped looks the same as a quiet week, so read this line before you trust an empty list. Sources are checked every 4 hours; if they haven't been checked for more than 8, the line says that instead.
- **Your estate is still loading** says how many items are still to be read, so counts may be low until it finishes. It shows while the nightly collection has more to save than one night allows, as on the first nights of a large estate.

**Colours, from 0.6.1.** These lines, and the page's other messages, take their colour from what they say. Red means something has stopped, failed with nothing written, or is overdue: the stopped-sources line, on a light red background with a thin red edge, and **Waiting for you** when any of the changes it counts is overdue. Amber means it is your turn, or something isn't complete yet: **Waiting for you** otherwise, **Your estate is still loading**, and the amber outline of a change's **N to review** chip. Every message keeps its words and its mark, so the colour only adds to them.

The 0.6.0 parts of the page pass their tests against the same cases as the rules behind them. They hadn't been checked in a browser when 0.6.0 was released. In 0.6.1's upgrade trial the stopped-sources line was seen in a browser, with 0.6.1's wording and colour; the review dialog and the other lines above Needs you were not. In 0.7.0's upgrade trial decisions and assignments were recorded through the review dialog, as an account that also held System Administrator, and the **Waiting for you** line was seen, in red for an overdue change; so were 0.7.0's **Critical waiting** and **Active incidents** tiles, and a long name wrapping inside **What it touches** (install test, run 9). 0.7.0 also fixes assigning a change with a due date, which 0.6.0 and 0.6.1 failed to record. Recording a decision through the page as an account holding only Basic User and Change Radar User hasn't been tried in a live environment (section 4). On 28 December 2026 the page as 0.6.1 builds it, the review dialog included, was walked through with the keyboard in the development environment, without recording a decision (Accessibility Statement, section 2).

**The rules behind the outcomes** are settings an admin can change (configure.md): which changes belong to which outcome, and the capability map.

**Regulatory change is for awareness.** Change Radar shows what an official source has published, and when a provision starts to apply. It does not say whether a law applies to your organisation or what you need to do, and it isn't legal advice. That's why these items carry no rating and no action marker, and why their cards and digest block (see 3.7) list none of your assets. Ask your legal or compliance team about what applies to you. The sources only appear if an admin has switched on the regulatory feeds (all ship switched off).

**Demo data.** When an admin switches demo data on, every count, chart and list shows the demo organisation instead of your estate, under a "Showing the demo organisation" banner. Switch it off to see your own estate again. The two are never mixed.

### 3.2 A signal

Open a signal from the Radar page, a card or the **Signals** view.

- **Summary, dates and horizon**, and **Open source** for Microsoft's own page. When a Message Center notice's text gives a later date, **Date in the text** and **Sentence the date came from** show it (section 3.1).
- **Fingerprint:** what it touches, in groups. Within a group every facet must hold (AND); groups are alternatives (OR).
- **Exposures and assessments** for this signal.
- **Watched:** switch it on to get a card whenever this signal changes: its date, wording, status, horizon, a new exposure or a new rating.

### 3.3 Exposures: confirm or dismiss

An exposure says a change touches an asset. On the Radar page, select **Review** on the change. The dialog shows who you are signed in as, how many items are affected, the rating and the date. Choose one decision for the change's exposures in the estate shown:

- **Confirm: this affects us.** Every New exposure becomes Confirmed. You can assign the change to anyone in the tenant, and give a due date; both are optional. If the person has no Change Radar role of their own, the dialog says they may not be able to open the change; the assignment is still recorded.
- **Dismiss.** Every New or Confirmed exposure becomes Dismissed. Choose a reason: Not in use, Sandbox only, Already handled, Owner accepts the risk, or Other.
- **Change the rating** (section 3.4).

A note is optional, and needed when the reason is Other. Each decision is recorded in the decision log with your name and the time; no Change Radar role can change or delete it. After **Record decision**, the change stays where it is, with the result, until the page is refreshed; after a rating change the page reloads. On a change that is already confirmed, **Change assignment** changes who it is assigned to and when it is due, and **Review again** opens the same dialog. In 0.7.0 a change whose key date has passed, with nothing waiting, is in no view on the page except the Needs you of the person it is assigned to, while one of its exposures is still open, so only they can change its assignment there, and only if they hold the Change Radar User or Admin role (release notes, 0.7.0, "Known limits"). To undo a dismissal, select **Reopen** beside it in **Obligations**, **Evidence of response**: the exposure goes back to New.

**Planner.** If your Admin has switched on the **Create a Planner task** handler, assigning a change makes a task in your organisation's plan for the person assigned, with the change's summary, the due date and a link back. Assigning it again, or changing the date, updates the same task. Beside an assigned change, **Planner** says "Task made", "No task yet", "No task: the handler is off" or "Task made; the handler is now off, so it is no longer updated", and the review dialog says which applies before you record (in 0.7.0's upgrade trial that line in the dialog was missing for an account without System Administrator: release notes, 0.7.0, "Known limits"). With demo data shown, the page says nothing about Planner. The task is a copy to work from: complete it in Planner, and change who it is assigned to in Change Radar. The handler ships switched off. It has passed its tests, and made its first task in a real plan in 0.7.0's upgrade trial. When a change is assigned again, the new person is added but the person before stays on the task (seen once, in that trial), so take them off in Planner (release notes, 0.7.0, "Known limits"). Check the first task it makes.

**Who acts, and whether a person has reviewed it.** Each change shows who has to act, as the AI rated it: **Makers**, **Admins**, **End users**, or **No action**. Above the Needs you list, **Who acts** narrows the list to one group; **Everyone** shows it all. A change the AI gave no group for shows only under Everyone, as does one marked No action. Who acts is new in 0.6.0 and not yet proven: in 0.6.0's upgrade trial, the only two ratings made with it both came back as No action, though each one's recommended action asked makers or owners to test; in 0.6.1's, the weekly digest showed two High-rated retirements as "No action" (stored ratings, which may be the same two); in 0.7.0's, the rating card and the Planner task that were read had no "Who acts" part, so no label was seen. Read the recommended action as well.

Under each change rated for your estate, one line says whether a person has looked at it:

- **Not yet reviewed: written by AI from your estate's facts**, until someone decides;
- **Reviewed by** the person, with the date, and "confirmed" or the rating they changed it to and why;
- **Dismissed by** the person, with the date and the reason.

The line comes from the decision log, so it shows the latest decision. Reopening a dismissed exposure puts the change back to Not yet reviewed. An assignment alone is not a review.

**When nothing is affected any more.** When the last affected item of a change is dismissed, or stops matching (it was changed, or has gone from the tenant), Change Radar rates the change None and writes the texts itself, without the AI: for example "Nothing in your estate is affected now. The last affected item stopped matching on 18 December 2026." When any of them was dismissed it says "counts as affected", because a dismissal doesn't mean the problem was fixed. The change is labelled **Fixed text from Change Radar, not AI**, leaves Needs you, and stays findable while its key date is to come (a change whose key date has passed, with nothing waiting, is in no view: release notes, 0.7.0, "Known limits"). **Earlier assessment** under it opens what the AI wrote before, with its date and the review that belonged to it. A rating that a person changed still stands, and the change then says that the rules now give None. If something is affected again later, the AI rates it again in the usual way. These fixed texts have passed their tests but hadn't yet been written in a live environment when 0.6.0 was released, and still haven't been seen in one (release notes, 0.7.0, "Known limits"). A change that was already rated None before the upgrade to 0.6.0 keeps its old texts, which may still describe items as affected.

**When an item has gone.** From 0.6.0, an app, flow or agent that the nightly estate collection no longer finds is marked **Gone since** that night. It no longer counts as affected: its open exposures close as No longer matches, and come back as New if the item does. A dismissed exposure stays dismissed, and nothing is deleted. In the app, **Assets** opens **Estate assets**, which lists what is in the tenant; the **Gone from the tenant** view lists what has gone, newest first, and the item's form shows **Gone since**. Prompts are never marked as gone: they show **Last seen**.

The exposure's form still shows the evidence, with **Status** read-only, so every change of status goes through the dialog and is logged:

| Status | Meaning | Set by |
|---|---|---|
| New | Found by the nightly match, not yet looked at | Change Radar |
| Confirmed | A person agrees this asset is affected | You |
| Dismissed | Not relevant here | You |
| No longer matches | The asset no longer matches (fixed or changed), or has gone from the tenant | Change Radar, at the next match |

### 3.4 Ratings: override

If the AI's rating is wrong for your estate, select **Review** on the change, then **Change the rating**. Choose a reason (Rating too high, Rating too low, or Other) and the new rating. Change Radar records the decision in the decision log, with who changed it and when, and never overwrites your rating. **Go back to the worked-out rating** in the same dialog removes it again, also with a reason. The assessment's form shows the override read-only.

### 3.5 Fingerprint review

When the AI isn't sure what a change touches (confidence below the threshold, 0.7 by default), the fingerprint waits for a person on the **Fingerprint review** page.

1. The tabs show **To review**, **Accepted** and **Rejected**; a filter shows who proposed each value (AI, manual or rule).
2. Each signal shows its groups, with a line explaining AND and OR.
3. Under each fingerprint's buttons, a line says what the choice will do at the next match, for example "Reject: Group A stops matching assets". If it would close exposures or widen a group, you're asked to confirm.
4. **Accept** or **Reject**. Changes take effect at the next match run (06:00 UTC).

When nothing is waiting, the page offers to check the accepted AI fingerprints instead.

### 3.6 Watch list

- **Watch a signal:** the **Watched** switch on the signal form.
- **Watch a topic:** an admin adds a row to the **Watch list** view: words to look for (any of), optionally also one of a second set (such as a region), and words to exclude (such as "Windows Autopilot" when you mean Copilot Autopilot). Every new or changed signal is checked against the topics by word, at no cost. A match sends a card and watches the signal from then on.
- The **Watched signals** view lists everything being watched.

### 3.7 Teams cards and the weekly digest

| Card | When |
|---|---|
| Service incident | A new incident in one of the services Change Radar monitors (the `graph_services` setting), not one already over |
| High or Critical rating | A change is rated High or Critical for your estate |
| Deadline | An action date with an exposure in your estate is 14 or 3 days away |
| Model change | An agent's or prompt's model changed without anyone editing it |
| Watch | A signal matched a watched topic, or a watched signal changed |
| Regulatory date | A provision in the EYW regulatory register starts to apply in 14 or 3 days (for awareness) |
| Source stopped (from 0.6.0; ships off) | A source has gone too long without a good run (section 3.1), and again every 7 days while any is still stopped. One card lists the stopped sources: the first five, and how many more. From 0.6.1 it says "Latest run read nothing" for a source whose latest run succeeded but read nothing, where it says "Latest error" for the others, and its next step points to the page the feed reads and the feed's profile, not to a failing step |
| Weekly digest | Each Monday at 08:00 UTC, in a week when something is queued for it. From 0.6.1, where your admin has it switched on, it starts with **Needs you**: the changes in your live estate that still need someone, whenever they were rated (below). Then the week's new and changed signals, exposures, model changes and watch list items, and a Regulatory change block. Each block shows its first ten lines and says how many more there are |

A card shows the signal's title, key date, up to five affected assets and the recommended action. The same can be sent as email if your admin has switched it on.

**From 0.6.0** a rating card also has a **Who acts** line, and says **Reviewed by**, **Dismissed by** or **Not yet reviewed** as the page does (section 3.3), or **Fixed text from Change Radar, not AI**. Rating, deadline and watch cards show both dates when a notice's text gives one (section 3.1). These lines, and the stopped-source card and email, have passed their tests; none had been sent from a live environment when 0.6.0 was released. Since then, 0.6.1's upgrade trial has sent a stopped-source card in Teams from a test environment, saying that its source's latest run read nothing, and 0.7.0's sent a rating card in Teams with **Reviewed by** (install test, run 9, step 30). No stopped-source email has been sent from a live environment.

**From 0.6.1 the weekly digest starts with "Needs you", where your admin has switched it on.** The switch is the digest's own "Ratings" subscription (**Ratings in the digest** for Teams, **Ratings in the email digest** for email; Operations, **Subscriptions**): the block shows only while a subscription that sends ratings to that digest is enabled, normally its own, and with none enabled Change Radar reads nothing for the block. An admin who adds a subscription of their own that sends ratings to a digest switches its block on too. The block lists each change in your live estate that still needs someone, whenever it was rated: a change with an exposure waiting for review, or one assigned to someone with something still open. It takes the place of the "New or changed ratings" block, which listed only the ratings made or changed that week. So a change stays in the digest each week a digest is sent, until someone decides it; and a change rated that week and already dismissed no longer appears. The heading gives the number of changes, and the most serious come first: by rating, then by key date (a change with no key date before one that has one). The block shows the first ten and then says "and N more". Each line starts with a colour mark and the rating, then gives the change's title. For example:

- `🔴 High: Prompt actions in cloud flows need a new connection · Makers, Admins · Not yet reviewed`
- `🟠 Medium: Agents: a new limit on actions in one run · Admins · Reviewed by Priya Shah, 10 December 2026 · Assigned to Sam Taylor, overdue`

The parts, in order:

| Part | What it says |
|---|---|
| Mark and rating | 🔴 **Critical** or **High**, 🟠 **Medium**, 🟡 **Low**, ⚪ **No impact** or **Not rated**. The word always says which; the mark only adds colour. The rating is the one the Radar page shows for the change: a person's rating if there is one, then the rating for your estate unless that is None, then the notice's own |
| Title | The change's title. If it has none, its reference (such as its message centre id) |
| Who acts | **Makers**, **Admins**, **End users**, or **No action**. Left out when the rating doesn't say |
| Reviewed | **Not yet reviewed** until someone confirms the change, dismisses it or changes its rating; then **Reviewed by** or **Dismissed by** with the person's name and the date, from the decision log ("Reviewed by Priya Shah, 10 December 2026"), or **Reviewed** or **Dismissed** with the date alone when the name can't be read. The date is the day the decision was recorded, in UTC, written as on the page and the rating card. What was decided and the reason are on the page and on the rating card. A change not yet rated for your estate has no such part. A rating with fixed text reads **Fixed text from Change Radar, not AI**, and its line then says nothing about who acts or an assignment |
| Assigned | **Assigned to** and the person's name, then **due** and the date, or **overdue** once the due day has passed. A date with nobody assigned reads **Nobody yet**, and a person whose name isn't held reads **Assigned**. Left out when the change is assigned to nobody and has no date, and on a rating with fixed text, where the page shows the assignment under **Earlier assessment** (section 3.3) |

The block uses the Radar page's own rule for these changes in **Needs you** (section 3.1), with two differences. It is for everyone the digest goes to, where the page's **Waiting for you** line is for the person signed in. And it adds nothing for a service incident or an action date, as the page's Needs you does: those have cards of their own as they happen. A change with an action date is still listed when it has an exposure waiting or is assigned, like any other. The lines for new and changed signals, newly exposed assets, model changes, watched items and regulatory change are as before. Needs you comes from your live estate only, never from demo data, and it says how things stand when the digest is sent. In a week when nothing needs anyone, the block is left out. **A digest is sent only in a week when something is queued for it** (a new or changed signal, a newly exposed asset and so on), as before. So in a week with nothing new no digest goes, and Needs you is not sent that week, even if changes still need someone: the Radar page shows them every day. And in a week when the only thing queued was a rating and nothing needs anyone, the digest arrives with its introduction and its link alone. If Change Radar can't read what Needs you is made from that morning, the digest still arrives: the block then reads "Needs you is missing this week: Change Radar could not read it." and lists nothing, and the detail of each handler run the digest included says so too. The digest doesn't list stopped sources. In the email digest, **Not yet reviewed** is bold and amber, and **overdue** bold and red; Teams can't colour text, so there they are bold.

**What has been seen in a live environment.** In 0.6.1's upgrade trial, a digest with the block was sent in Teams from a test environment: ten lines, the most serious first, then "and N more". In the development environment, the record of an email digest's run showed the block, with **Not yet reviewed** set in bold and amber (Outlook wasn't looked at there), and a digest whose **Ratings in the digest** subscription was disabled arrived without the block. In 0.7.0's upgrade trial (install test, run 9), lines with **Reviewed by** and an assignment were seen in a Teams digest; an email digest was read in Outlook, with **Not yet reviewed** bold and amber (Outlook showed the amber as olive-brown) and **overdue** bold and red; and digests with their ratings subscription disabled arrived without the block, in Teams and by email. The "missing" block hasn't been seen in a live environment.

**Regulatory change in cards and the digest** (if your admin has switched these subscriptions on; they ship off). New regulatory items appear in the digest's "Regulatory change, for awareness" block. A register provision gets a card 14 and 3 days before it starts to apply. These cards name the law, its jurisdiction and the date, link to the official text, and list none of your assets. Each card, and the digest block, ends with: "Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you." Regulatory items never go on your watch list.

### 3.8 Ask Change Radar (if your organisation uses it)

Ask questions in Teams or Microsoft 365 Copilot, for example:

- "What changes affect the Expenses solution this month?"
- "Which of our prompts use a model that's retiring?"
- "What does MC1234567 mean for our flows?"

It answers from Change Radar's data, reading as you: it sees only what your Change Radar role allows, and it can't change anything. To change something, use the app. In 0.7.0 it doesn't say who a change is assigned to, or what is overdue: use the Radar page for that.

## 4. Who can do what

| Action | Change Radar Viewer | Change Radar User | Change Radar Admin |
|---|---|---|---|
| Read everything | Yes | Yes | Yes |
| Confirm or dismiss an exposure; change a rating; assign a change; watch a signal; review fingerprints | No | Yes | Yes |
| Change or delete a row of the decision log | No | No | No |
| Switch demo data on or off; change settings, rules, vocabulary, feeds, subscriptions and watch topics | No | No | Yes |

In 0.7.0's upgrade trial, an account holding only Basic User and Change Radar User saw **Review** and passed the role's test (install test, run 9, steps 24 and 26), but recording a decision through the page as such an account hasn't been tried in a live environment: the trial's decisions came from an account that also held System Administrator (release notes, 0.7.0, "Known limits").

**Change Radar Viewer** is for people who follow the outcomes without triaging: the CoE Lead, governance and compliance, architects, business sponsors and FinOps.

If you can't open the app, ask your platform team for a Change Radar role (and a licence with premium Power Apps use rights).
