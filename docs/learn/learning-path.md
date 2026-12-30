---
title: Change Radar
subtitle: Learning Path
document: CR-LRN-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: People new to Change Radar, including those who don't build apps or flows themselves
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Learning path

> **For:** people new to Change Radar, including those who don't build apps or flows themselves. **Kind:** tutorial: six short modules, about two hours in all.
> **Status:** written for release 0.7.0. The labs use **demo data only**, in an **evaluation or training environment**, never production. Names in the labs come from the demo organisation, Harbourline Group (synthetic), so what you see may differ slightly from the examples. Labs 3 and 4 use the review dialog, which is new in 0.6.0: their steps were written from the page as built, and hadn't been walked through in a browser when 0.6.0 was released; 0.6.1's upgrade trial didn't use it either. 0.7.0's upgrade trial recorded decisions through it (confirm and assign, change an assignment, change a rating and go back to the worked-out one, dismiss; the dismissal was then reopened from **Evidence of response**) on a test environment's own estate, not demo data, as an account that also held System Administrator (install test, run 9); the labs themselves haven't been walked through. On 28 December 2026 it was opened and closed with the keyboard in the development environment, without recording a decision.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=learning-path) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=learning-path)

**In your organisation.** Most people who look after Power Platform didn't train as developers. They need to understand what a change means for the apps and agents their colleagues depend on, without reading Microsoft's announcements line by line. This path teaches the ideas first, then lets you practise on a made-up organisation where nothing you do can break anything. For why testing on safe data before trusting a tool matters, see [Test before you Trust](https://www.empoweryour.world/modellibrary/13-test-before-you-trust?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=learning-path) on Empower Your World.

## Before you start

| You need | Why |
|---|---|
| Access to an **evaluation or training** environment with Change Radar installed and **demo data loaded and switched on** | The labs change exposures, ratings and fingerprints, and each decision you record stays in the decision log. Do them only where the data is made up |
| The **Change Radar User** role (labs 3 to 6); the **Change Radar Admin** role for the optional topic step in lab 6 | What each role can do is in the User Guide, section 4 |
| A licence with premium Power Apps use rights | Every user of the app needs one |

**Never do these labs in production.** Demo data is refused in a Production environment, and the labs assume it is on. If the Radar page doesn't show a "Showing the demo organisation" banner, stop and ask your platform team.

## Module 1. The ideas (20 minutes, no computer needed)

### 1.1 Why platform change matters

Microsoft changes Power Platform and Copilot every week. Most changes are harmless. Some retire a feature, change a connector, or move an AI model, and an app or flow that worked yesterday behaves differently tomorrow. The hard part isn't reading the announcements: it's knowing **which of our things** each one touches, and **when**.

### 1.2 The words, in plain language

| Word | Think of it as |
|---|---|
| **Signal** | A note from Microsoft saying something is changing: a Message Center post, a roadmap item, a service incident, a retirement, a blog or licensing update |
| **Horizon** | When it lands. **Now**: act soon. **Imminent**: within about three months. **Future**: later |
| **Fingerprint** | A short description of what a signal touches, in a fixed vocabulary: which product, connector, capability or AI model |
| **Asset** | One of your organisation's apps, flows, agents or prompts |
| **Exposure** | A link between one signal and one asset: "this change touches this thing". It always shows its evidence |
| **Rating** | How much a change matters, from Low to Critical. **Generic**: to anyone. **For your estate**: to you, with extra weight if the asset is in production or action is due within 30 days |
| **Demo data** | A made-up organisation for learning. While it's on, the Radar shows the demo estate instead of yours, under a banner. The two are never mixed |

### 1.3 What the AI does, and what it doesn't

- **The AI reads Microsoft's announcement** and proposes its fingerprint, with a confidence. If it isn't sure, a person reviews it.
- **Rules, not AI, decide what's affected.** Matching a fingerprint to your assets is done by rules, so the same inputs always give the same exposures.
- **The AI proposes a generic rating** and writes the reason and the recommended action. Rules add the weight for your estate. A person can override any rating, with a reason.
- **The AI also says who has to act:** makers, admins, end users, or nobody ("No action"). This is new in 0.6.0 and not yet proven, so read the recommended action as well.
- **People decide, and Change Radar records it.** From 0.6.0, every confirm, dismiss, rating change and assignment goes into a decision log, with who, when and why. Until a person has decided, a change says "Not yet reviewed", so nobody takes the AI's text for a person's view.
- **The AI never sees your asset, owner or environment names.**

### 1.4 A worked story: a model retirement

Follow one made-up change from start to finish.

1. **Microsoft announces** that an AI model used by prompts will retire on a date about six weeks away. Change Radar collects the announcement from Microsoft Learn's retirement table that night. It is a **signal**, and its **horizon** is Imminent.
2. **It is fingerprinted by rule:** retirement tables are structured, so no AI is needed. The fingerprint says "model: the retiring model".
3. **Overnight, the estate is refreshed.** Change Radar knows the demo organisation has a prompt that summarises expense claims and uses that model, and a flow that calls the prompt.
4. **Matching links them.** The signal's fingerprint meets the prompt's model, so there is an **exposure** for the prompt, and one for the flow that calls it. Each shows the evidence: "model matches".
5. **It is rated.** The AI proposes a generic impact, Medium, because Microsoft moves prompts to a replacement model automatically. Rules add one because the flow runs in production. The estate rating is High.
6. **The platform owner sees it** on Keep running and receives a Teams card for the High rating. They select **Review**, **confirm** the exposures, and assign the change to the prompt's owner, with a due date, to test the prompt on the replacement model. The change now says "Reviewed by", with their name.
7. **Fourteen days before the date,** a deadline card arrives as a reminder.
8. **The owner moves the prompt to a supported model.** At the next nightly match, the prompt no longer matches, and its exposure closes as **No longer matches**. Nobody had to close it by hand.

**Check your understanding (answers at the end)**

- Q1. Which step used AI, and which used rules?
- Q2. Why was the estate rating higher than the generic one?
- Q3. Who closed the exposure?

## Module 2. A tour of the Radar page (15 minutes)

Open the Change Radar app. The **Radar** page is the first entry in the menu. Confirm the banner says **Showing the demo organisation**.

Find each part, top to bottom:

1. **The header:** the title, a line saying which sources were read and when, and **Refresh**.
2. **Viewing as:** choose **Platform Admin**. You land on **Keep running**, for **Now**. Read the tiles: exposures to review and the oldest waiting against its target, Critical exposures waiting and the oldest of them against the Critical target, actions due, and incidents (a service health incident until it is resolved, any other for 14 days).
3. **Needs you:** the list below the tiles. On one card, notice **Why it matters here**, the AI's assessment, labelled as such, and under it **Not yet reviewed**, until a person decides. A newly rated change may show chips for who has to act. Open **What it touches** to list the items behind the change, then select the title to open the change.
4. **Overview:** select it on the left. Each dot is a change: the nearer the centre, the sooner; orange pushes, blue pulls. Select a sector to open that outcome.
5. **Viewing as CoE Lead:** you land on **Home**, for **90 days**, with a card for each outcome you lead. Scroll to **Patterns across the items** and select a theme.
6. **What lands when:** at the foot of any outcome. Select a column to list its changes, then switch to **Matrix**.
7. **Filters:** set **Solution** to one of the demo organisation's solutions; every view and count narrows to it. **Clear filters** undoes it.
8. **Lists:** switch to **Table** and back to **Cards**.
9. **Regulatory change** (in **Obligations**, if your admin has switched a regulatory feed on or loaded the register): what's changing in law. Read the line at the top: it's for awareness, not legal advice. Set the dates to **Past dates**, pick an item, and open its official text. Notice it has no rating: Change Radar never says whether a law applies to you.

**Check your understanding**

- Q4. Where would you look first for something urgent and important?
- Q5. How can you tell which text the AI wrote?

## Module 3. Lab: triage exposures (20 minutes)

**Goal:** decide whether changes really touch the demo organisation's assets.

1. On the Radar page, open **Keep running** and its **Needs you** list. Pick a change with an **N to review** chip, and open **What it touches** to see which items it means.
2. Open the **Exposures** view from the menu, and open one of that change's exposures with status **New**.
3. Read the evidence: which asset, which rule, which facet matched. **Status** is read-only here: from 0.6.0 you decide on the Radar page, so that every decision is logged.
4. Open the signal (its link on the exposure) and read the summary. Use **Open source** if you want Microsoft's own page.
5. Back on the Radar page, select **Review** on the change. The dialog shows who you are signed in as, how many items are affected, the rating and the date.
6. Decide: does this change really affect these assets? Choose **Confirm: this affects us**, or **Dismiss** with a reason, then select **Record decision**. One decision covers all of the change's exposures that are waiting. When you confirm, you can also assign the change to someone, with a due date: try assigning one to yourself.
7. Repeat for two more changes, and dismiss at least one.
8. Open **Obligations** and scroll to **Evidence of response**: your decisions are listed, with your name. Select **Reopen** beside a dismissal, then **Record decision**, to put that exposure back to New.

**What you should see:** after each decision the change stays where it is, with a line such as "Confirmed by" and your name, until you select **Refresh**. A confirmed change then says **Reviewed by** you, with the date. If you assigned one to yourself, a **Waiting for you** line appears above Needs you.

**Check your understanding**

- Q6. What happens to an exposure if the asset is changed so it no longer matches?
- Q7. Does dismissing an exposure delete it?

## Module 4. Lab: override a rating (15 minutes)

**Goal:** correct a rating that's wrong for the organisation.

1. On the Radar page, in **Needs you**, pick a change that shows **Why it matters here**: it has a rating for the demo organisation.
2. Open the **Assessments** view from the menu and open that change's rating. Read the generic impact, the estate impact, the rationale and the recommended action. The override fields are read-only here: from 0.6.0 you change a rating on the Radar page.
3. Suppose you know better: back on the Radar page, select **Review** (or **Review again**) on that change, then **Change the rating**. Choose a reason (Rating too high, Rating too low, or Other) and a **New rating**. A reason is required, and Other needs a note.
4. Select **Record decision**. The page reloads. Change Radar records who changed the rating and when, in the decision log.
5. Find the change on the Radar page: its placement now follows your rating, and the line under it says **Reviewed by** you and "rating changed to", with the new rating.
6. To put the rating back, select **Review** (or **Review again**) on the change once more, then **Go back to the worked-out rating**, with a reason. Both decisions stay in the decision log.

**Check your understanding**

- Q8. Will the next night's run replace your override?
- Q9. Why is a reason required?

## Module 5. Lab: review a fingerprint (20 minutes)

**Goal:** see how a person keeps the AI in check.

1. Open the **Fingerprint review** page from the menu.
2. Look at the header: the counts and the confidence threshold (0.7 by default). Note that changes take effect at the next match run, 06:00 UTC.
3. If **To review** is empty, use **Check accepted LLM fingerprints** to see fingerprints the AI proposed.
4. Pick a signal with two groups. Read the line explaining AND and OR: within a group every facet must hold; groups are alternatives.
5. Under one fingerprint's buttons, read the **preview line**: it says what the choice would do at the next match, for example "Reject: Group A stops matching assets".
6. **Reject** it. If the preview says it would close exposures or widen a group, you're asked to confirm.
7. Now **Accept** it again, so the training data is left as it was.

**Check your understanding**

- Q10. Why might rejecting one value *widen* a group instead of narrowing it?
- Q11. When does your decision change the exposures?

## Module 6. Lab: watch, cards, digest and asking (30 minutes)

**Goal:** follow a change, and understand how news reaches people.

**Watch a signal.**

1. Open any signal. Switch on **Watched** and save.
2. Open the **Watched signals** view: it's there.
3. Switch **Watched** off again when you're done.

**Watch a topic (Admin role only; optional).**

1. Open the **Watch list** view. Open the example topic "Copilot Autopilot in the UK".
2. Read its parts: words to find (any of), also one of (regions), words to ignore ("Windows Autopilot", a different product).
3. Leave it as it is: an active topic sends real cards.

**Read a card and a digest.** Demo data never sends cards or email, so this part uses a real card in your platform team's channel, if there is one, or the description in the User Guide, section 3.7. Find on the card: the title, the key date, up to five affected assets, the recommended action, and the **Open in Change Radar** and **Open source** buttons. From 0.6.0 a rating card also says who acts and whether a person has reviewed the change. From 0.6.1 the weekly digest starts with **Needs you**, where your admin has switched it on: each line there gives the rating and the change's title, says the same, and says who the change is assigned to.

**Ask Change Radar (if your organisation uses it).** In Teams, ask "Which changes are rated High?" Then ask it to change something, such as "Dismiss that exposure". It should refuse: it can read, never change.

**Check your understanding**

- Q12. Why don't you get cards for the demo organisation?
- Q13. What can Ask Change Radar see?

## Answers

| Q | Answer |
|---|---|
| 1 | Fingerprinting was by rule here (a retirement table); matching was by rules; only the generic rating and its text came from the AI |
| 2 | Rules added weight because an affected asset was in production |
| 3 | Change Radar, at the next nightly match, after the owner fixed the prompt |
| 4 | **Keep running**, as Platform Admin: the review queue and **Needs you**, oldest and most serious first |
| 5 | It is labelled: "Why it matters here (AI assessment)" on each card, and assessments are labelled as AI assessments |
| 6 | It closes as **No longer matches** at the next match |
| 7 | No. It is kept, with its status, and the dismissal stays in the decision log with its reason |
| 8 | No. Change Radar never overwrites an override |
| 9 | So the next reader knows why the AI was overruled: it is part of the audit trail |
| 10 | Some values describe *where* a change applies (a scope, such as a product or environment type). Removing a scope condition makes the group match more assets |
| 11 | At the next match run, 06:00 UTC |
| 12 | Demo and test data is never posted or sent, so learning can't reach real people |
| 13 | Only what your Change Radar role lets you read. Without a role, nothing |

## Where next

- The **User Guide** describes every screen and the routine for each role.
- The **Quick Reference Cards** give each role one page to keep.
- The User Guide's "Words you'll see" table is the glossary.
