---
title: Change Radar
subtitle: User Guide
document: CR-USE-01
version: "0.4"
date: 30 November 2026
status: For review
audience: Platform owners and admins, solution owners and makers, and leadership
owner: Simon Owen
release: Change Radar 0.5.0
intro: keep
breaks: none
---

# User guide

> **For:** Platform Admins, CoE Leads, governance and compliance, architects, business sponsors, FinOps, solution owners and makers, and leadership. **Kind:** how-to, by role, then a reference to each screen.
> **Status:** describes release 0.5.0. Screens are described in words; all names and examples come from the demo organisation, never a real tenant.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=user-guide) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=user-guide)

**In your organisation.** Microsoft changes Power Platform and Copilot every week, and the work of keeping up usually falls on a few admins reading Message Center by hand. Change Radar turns that into a short daily routine: one page that shows what touches your estate and when, cards for what's urgent, and a digest for everyone else.

From 0.5.0 the page goes one step further. It doesn't only list what's changing and what it touches: it arranges the changes by what they mean for you (keeping things running, your obligations, value, the capabilities you need, adoption and your estate) and by who you are. Deciding what to act on, when and how stays with you and your colleagues. Change Radar shows the picture; it never makes the decision. For how this kind of routine lets governance scale without a bottleneck, see [Scalable Governance](https://www.empoweryour.world/modellibrary/01-scalable-governance?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=user-guide) on Empower Your World.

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
2. **Open the Radar page.** You land on **Keep running**, for **Now**. The tiles show how many exposures are waiting for review, how long the oldest has waited against your target (2 working days by default, 1 for Critical), the actions due in 14 days and any incidents.
3. **Work down Needs you,** oldest and most serious first: open each change, then confirm the exposures that are real and dismiss the ones that aren't (section 3.3). An exposure waits until someone decides, whatever the change's date.
4. **Override a rating** where the AI is wrong for your estate (section 3.4).
5. **Review fingerprints** waiting on the Fingerprint review page (section 3.5). Usually none or a few.
6. **Decide who acts** on anything confirmed, using your own change or ticketing process. Change Radar doesn't assign work.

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
3. **Evidence of response** will list every confirm, dismiss and override decision from release 0.6.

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
| **Keep running** | Tiles for the review queue against your targets, actions due and incidents; **Needs you** | Open a change to confirm or dismiss its exposures |
| **Obligations** | Tiles by risk area; changes to your risk posture; **Regulatory change**; **Evidence of response** (from 0.6) | Filter Regulatory change by jurisdiction, sector and dates (**This range**, **Past dates**, **Any date**). The Sector filter shows only when the loaded register has sector rows: the register in the release has none, so you see it only with a full edition (EYW's live register subscription). A sector also keeps the items with no sector, which apply to every sector |
| **Estate** | **Technical debt** (breaking or retiring changes that touch your assets, while their exposures are open), what's breaking or retiring in the range, and **By solution** | |
| **Value** | **Opportunities** (new capabilities rated as one, by theme) and **Cost watch** (licensing, credits and capacity) | |
| **Capability** | **Capability needs**: what the coming changes point at, from the capability map, and whether each helps you benefit or cope. Recording a choice to build, buy, borrow, automate or defer comes in 0.6 | |
| **Adoption** | Tiles by audience; **New capabilities reaching people**. Whether people use them needs usage data Change Radar doesn't read yet | |
| **What lands when** | At the foot of each outcome: a column per week (or month over 12 months), stacked by rating, with a count on each | Select a column to list its changes, or **Show every week**. Switch to **Matrix** for the priority grid: rating by time to land |

**Each change** shows as a card, or a table row: an edge coloured by its rating (one hue, light for Low to dark for Critical, always with the rating in words), its date and how many days away it is (red within 14 days), its reference and solutions, its rating and what it's based on, and chips for **N to review** and **Action**. Where your estate has a rating, **Why it matters here** gives the AI's reasons and recommended action, labelled as an assessment. When a regulatory document arrives both from a feed and from the EYW register, both are kept and each says **Also in the EYW register** or **Also from the … feed**.

**The rules behind the outcomes** are settings an admin can change (configure.md): which changes belong to which outcome, and the capability map.

**Regulatory change is for awareness.** Change Radar shows what an official source has published, and when a provision starts to apply. It does not say whether a law applies to your organisation or what you need to do, and it isn't legal advice. That's why these items carry no rating and no action marker, and why their cards and digest block (see 3.7) list none of your assets. Ask your legal or compliance team about what applies to you. The sources only appear if an admin has switched on the regulatory feeds (all ship switched off).

**Demo data.** When an admin switches demo data on, every count, chart and list shows the demo organisation instead of your estate, under a "Showing the demo organisation" banner. Switch it off to see your own estate again. The two are never mixed.

### 3.2 A signal

Open a signal from the Radar page, a card or the **Signals** view.

- **Summary, dates and horizon**, and **Open source** for Microsoft's own page.
- **Fingerprint:** what it touches, in groups. Within a group every facet must hold (AND); groups are alternatives (OR).
- **Exposures and assessments** for this signal.
- **Watched:** switch it on to get a card whenever this signal changes: its date, wording, status, horizon, a new exposure or a new rating.

### 3.3 Exposures: confirm or dismiss

An exposure says a change touches an asset. Open it from the Radar page or the **Exposures** view, read the evidence, and set its **Status**:

| Status | Meaning | Set by |
|---|---|---|
| New | Found by the nightly match, not yet looked at | Change Radar |
| Confirmed | A person agrees this asset is affected | You |
| Dismissed | Not relevant here | You |
| No longer matches | The asset no longer matches (fixed, changed or removed) | Change Radar, at the next match |

### 3.4 Ratings: override

Open the assessment (from the Radar page or the **Assessments** view). If the AI's rating is wrong for your estate, set **Override impact** (raise, lower or dismiss) and write the **Override reason**, which is required. Change Radar records who overrode it and when, and never overwrites your override.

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
| Weekly digest | Each Monday at 08:00 UTC: the week's new and changed signals, exposures, ratings, model changes and watch list items, and a Regulatory change block |

A card shows the signal's title, key date, up to five affected assets and the recommended action. The same can be sent as email if your admin has switched it on.

**Regulatory change in cards and the digest** (if your admin has switched these subscriptions on; they ship off). New regulatory items appear in the digest's "Regulatory change, for awareness" block. A register provision gets a card 14 and 3 days before it starts to apply. These cards name the law, its jurisdiction and the date, link to the official text, and list none of your assets. Each card, and the digest block, ends with: "Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you." Regulatory items never go on your watch list.

### 3.8 Ask Change Radar (if your organisation uses it)

Ask questions in Teams or Microsoft 365 Copilot, for example:

- "What changes affect the Expenses solution this month?"
- "Which of our prompts use a model that's retiring?"
- "What does MC1234567 mean for our flows?"

It answers from Change Radar's data, reading as you: it sees only what your Change Radar role allows, and it can't change anything. To change something, use the app.

## 4. Who can do what

| Action | Change Radar Viewer | Change Radar User | Change Radar Admin |
|---|---|---|---|
| Read everything | Yes | Yes | Yes |
| Confirm or dismiss an exposure; override a rating; watch a signal; review fingerprints | No | Yes | Yes |
| Switch demo data on or off; change settings, rules, vocabulary, feeds, subscriptions and watch topics | No | No | Yes |

**Change Radar Viewer** is for people who follow the outcomes without triaging: the CoE Lead, governance and compliance, architects, business sponsors and FinOps.

If you can't open the app, ask your platform team for a Change Radar role (and a licence with premium Power Apps use rights).
