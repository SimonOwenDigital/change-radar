# 0029: Visual patterns for the Radar page and later solutions

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0029-visual-patterns) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0029-visual-patterns)

Date: 2026-11-30. Status: **Accepted** (Simon, 2026-12-07, with the outcome views of ADR 0031); first choices recorded on 30 November (see "Simon's choices"). M1, M2, M3 and M6 are planned for 0.5.0, and the calmer M5 for 0.6 (ADR 0033). Nothing is built yet. Evaluation and mock-ups by Claude, with clickable HTML mock-ups of M1, M2, M3, M5 and M6 (light and dark mode) reviewed by Simon outside the repo.

## Context

Simon, 2026-11-30, sharing screenshots of two boards from another model-driven solution: "There are some interesting formatting ideas … I wonder whether some of these design elements might look good on Change Radar?" And: "don't take any of the functionality or content or use case. Just use images for inspiration … Evaluate the ideas and which would really add to the Change Radar (and other future) solutions."

So this ADR takes **visual and interaction patterns only**. It names no data, wording, workflow or use case from the source, and the screenshots aren't kept in the repo.

Two constraints from earlier ADRs shape what fits:
- **Claim limit 2 (ADR 0028):** regulatory items are unrated. They must never carry a rating colour, or a law would read as an estate finding.
- **Ratings are assessments (ADR 0010, 0012):** whatever shows a rating keeps the "assessment" label and the override.

## The patterns, evaluated

Value is what the pattern adds to Change Radar; cost is the page work. **Adopt** means a mock-up below.

| # | Pattern seen | What it would do in Change Radar | Value | Cost | Verdict |
|---|---|---|---|---|---|
| P1 | Coloured left edge on each card, with a one-line legend | The estate rating (Critical, High, Medium, Low) at a glance on Imminent and Your estate rows | High | Low | **Adopt** (M1) |
| P2 | Small pill chips for category, region and source | Product, source, horizon and jurisdiction as chips, in place of narrow columns | High | Low | **Adopt** (M1, M2) |
| P3 | "N days" counter, red when overdue | "in 3 days", "14 days left", "landed 5 days ago" beside key dates; red inside `deadline_days` | High | Low | **Adopt** (M1, M2) |
| P4 | A warning line on a card that may duplicate another | "Also in the EYW register" on the Article 50 guidelines (ADR 0028's open item), and later on near-duplicate feed items | Medium | Low | **Adopt** (M2) |
| P5 | A "linked" footer line | "On your watch list", "Touches 3 of your solutions" | Medium | Low | **Adopt** (M1) |
| P6 | A strip of week tiles, each with a status line and a fill bar | A compact "What lands when": one tile per week, coloured by the week's highest estate rating, with counts and a bar for exposures reviewed | High | Medium | **Adopt** (M3) |
| P7 | A selected-item header with summary chips | The signal header: exposures, confirmed, still to review, next date | Medium | Low | **Adopt** (M3, M5) |
| P8 | Columns of cards with counts; drag a card to change status | An exposure review board: New, Confirmed, Dismissed, No longer matches | High | High | **Adopt later** (M4; own ADR, it writes status) |
| P9 | A side list beside the board, with an action per item | A "To review" queue that opens the item in a side panel, without leaving the page | Medium | Medium | **Adopt later** (M4) |
| P10 | A dialog with a framed facts grid (icon, value, caption), chips, choice pills, a note and one primary action | Confirm or dismiss an exposure, and override a rating, with the reason as pills plus a note | High | Medium | **Adopt** (M5) |
| P11 | An empty row that says what to do ("drop here, or + Fill") | Empty states that name the next step instead of a blank section | Medium | Low | **Adopt** (M6) |
| P12 | Tabs across the top for places | Tabs per environment or tenant, if Change Radar ever reads more than one | Low now | Medium | **Not now** |
| P13 | A previous, "This week", next navigator | The timeline already has 90-day, 12-month and past ranges | Low | Low | **Skip** |
| P14 | Drag from a list onto a slot to book it | No Change Radar use: nothing is scheduled | None | – | **Skip** |

**Rules for every adopted pattern:**
- **Never colour alone.** Every colour has a text label (WCAG 1.4.1), and the legend sits on the same screen.
- **Regulatory rows get a neutral edge,** never a rating colour (claim limit 2).
- **Drag is a shortcut only.** Every drag has a menu or button that does the same, for keyboard and touch.
- **The theme comes from the existing palette and tokens,** in light and dark mode, so nothing is hard-coded.

## Mock-ups

Widths are indicative. `▌` is the coloured left edge, and `[ ]` is a chip.

### M1: Imminent and Your estate as cards (P1, P2, P3, P5)

```
Imminent                                         ▌Critical ▌High ▌Medium ▌Low  · estate rating (assessment)
┌───────────────────────────────────────────────────────────────────────────────────────────┐
▌ GPT-4o retires from prompts                                     MC123456    ···          │
▌ [Copilot Studio] [Message Center] [Retiring]  [Action]                                   │
▌ 14 Dec 2026 · in 14 days                                                                 │
▌ Prompts on the model move to the replacement automatically. 3 prompts use it.            │
▌ ⛓ Touches 2 of your solutions · ★ On your watch list                                     │
└───────────────────────────────────────────────────────────────────────────────────────────┘
┌───────────────────────────────────────────────────────────────────────────────────────────┐
▌ New connector action limits                                     RM98765     ···          │
▌ [Power Automate] [Roadmap] [Future]                                                      │
▌ Jan 2027 · 32 days                                                                       │
▌ Generic rating Medium; not exposed in your estate.                                       │
└───────────────────────────────────────────────────────────────────────────────────────────┘
```

- The edge colour is the **estate** rating where there is one, otherwise the generic rating, with "generic" written in the text.
- The counter turns red inside `deadline_days` (14 days by default). "[Action]" is the existing action-required marker.
- The table stays as a **Table / Cards** switch: some admins will want to sort.

### M2: Regulatory change rows (P2, P3, P4; neutral edge)

```
Regulatory change (30)                                                      ○ Show older items
ⓘ Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you.
Jurisdiction [All ▾]                        16 of 30 · from 90 days ago, newest first · ✕ Clear filters
┌───────────────────────────────────────────────────────────────────────────────────────────┐
│ Art. 5(1a), Regulation (EU) 2024/1689 (AI Act): Conditions under which …                 │
│ [EU] [EYW register] [Applies from]                                                       │
│ 2 Dec 2026 · in 2 days                                       Primary source ↗            │
└───────────────────────────────────────────────────────────────────────────────────────────┘
┌───────────────────────────────────────────────────────────────────────────────────────────┐
│ Guidelines on the implementation of the transparency obligations (Article 50)            │
│ [EU] [EUR-Lex] [Published]                                                               │
│ 12 Nov 2026 · 18 days ago                                    Primary source ↗            │
│ ⧉ Also in the EYW register as guidance (REG-EU-AIAGL50-DOC)                              │
└───────────────────────────────────────────────────────────────────────────────────────────┘
```

- The edge is grey for every row: these items are never rated.
- The date counter is **black, never red**. Red would read as "you must act" (ADR 0028 step 8 wording).
- **Duplicate line:** the same document arrives from a feed and from the register. Both items stay, linked; nothing is merged.

### M3: "What lands when" as a week strip, and a selected-week header (P6, P7)

```
What lands when   ‹ Next 90 days ›                               ▌Critical ▌High ▌Medium ▌Low ▌None
┌──────────────┐┌──────────────┐┌──────────────┐┌──────────────┐┌──────────────┐┌──────────────┐
│w/c 30 Nov    ││w/c 7 Dec     ││w/c 14 Dec    ││w/c 21 Dec    ││w/c 28 Dec    ││w/c 4 Jan     │
│▌High         ││▌None         ││▌Critical     ││▌Medium       ││▌None         ││▌High         │
│4 changes · 1⚑││1 change      ││3 changes · 2⚑││2 changes     ││0 changes     ││5 changes · 1⚑│
│3 of 5 reviewd││              ││0 of 6 reviewd││1 of 1 reviewd││              ││2 of 4 reviewd│
│███████░░░    ││              ││░░░░░░░░░░    ││██████████    ││              ││█████░░░░░    │
└──────────────┘└──────────────┘└──────────────┘└──────────────┘└──────────────┘└──────────────┘
Week of 14 December 2026   [3 changes]  [6 exposures]  [0 reviewed]  [2 need action]
  ▌ GPT-4o retires from prompts · 14 Dec · in 14 days · [Action]
  ▌ …
```

- **Tile colour:** the week's highest estate rating. **⚑:** action required. **Bar:** exposures that week that are Confirmed or Dismissed, out of all of them.
- **Selecting a tile** lists that week's items below, as M1 cards. It's the existing timeline with less reading.
- **Regulatory dates aren't in the tiles** (claim limit 2). They keep their own section.

### M4: Exposure review board, later (P8, P9)

```
Exposures   Solution [All ▾]  Rating [All ▾]  ✕ Clear filters                     62 exposures
┌ New ─────────── 9 ┐┌ Confirmed ───── 41 ┐┌ Dismissed ────── 8 ┐┌ No longer matches  4 ┐  ┌ To review ───┐
│▌ Invoice flow      ││▌ HR app            ││▌ Test copilot       ││  Old export flow      │  │ Invoice flow │
│  [Flow] [Prod]     ││  [App] [Prod]      ││  [Copilot] [Dev]    ││  [Flow]               │  │ GPT-4o …     │
│  GPT-4o retires …  ││  Connector change  ││  "Sandbox only"     ││  Fixed 21 Nov         │  │ [Open]       │
│  in 14 days   ···  ││  in 32 days   ···  ││                ···  ││                  ···  │  │ …            │
└────────────────────┘└────────────────────┘└─────────────────────┘└───────────────────────┘  └──────────────┘
```

- **Dragging** New to Confirmed or Dismissed opens M5 first. Nothing changes until a reason is given (dismiss) or the change is confirmed.
- **"No longer matches" is set by the nightly match only,** so it accepts no drops.
- **The side queue** is the New column sorted by date. Opening an item shows it in a side panel.
- **It needs its own ADR:** it writes `crdr_exposure` status from the page, which brings security roles and audit into scope.

### M5: Confirm or dismiss, and override (P7, P10)

```
┌ Dismiss exposure ──────────────────────────────────────────────────┐
│ ┌────────────────────────────────────────────────────────────────┐ │
│ ▌ 📅 14 Dec 2026 · in 14 days        ● High (estate, assessment)   │ │
│ ▌    Key date                           Rating                     │ │
│ ▌ ▦  Invoice approvals (flow)        ⛓ Finance solution            │ │
│ ▌    Asset · Production                 Solution                   │ │
│ └────────────────────────────────────────────────────────────────┘ │
│ [GPT-4o retires from prompts]  [MC123456]                          │
│ Reason                                                             │
│ (Not used in production) (Already migrated) (False match) (Other)  │
│ Note                                                               │
│ [ Optional, kept with the exposure                              ]  │
│                                              [Back]  [Dismiss]     │
└────────────────────────────────────────────────────────────────────┘
```

- **The same frame serves Confirm and the rating Override.** Override keeps its required reason (ADR 0010) and gets the pills plus a note.
- **Pills give consistent reasons,** which a later report can count. "Other" requires the note.

**Your estate, calmer (Simon, 30 November: the first card design was "really busy").** Each change is one card with one summary line and one action. The exposures fold away, and Review steps through them one at a time:

```
┌───────────────────────────────────────────────────────────────────────────────────────────┐
▌ GPT-4o retires from prompts in Copilot Studio, Power Automate and Power Apps  MC900141   │
▌ 14 Dec 2026 · in 14 days · Critical for your estate                                      │
▌ ███░░░░░  2 to review · 1 confirmed                          [Review 2]   Show 3 ▾       │
└───────────────────────────────────────────────────────────────────────────────────────────┘
  expanded (Show 3):
▌  ● Invoice approvals                                          Confirm   Dismiss           │
▌    Flow · Production · Finance                                                           │
▌  ● Supplier triage prompt                                     Confirmed   Undo            │
▌    Prompt · Production · Procurement                                                     │
▌  Override rating…                                                                        │

┌ Exposure 1 of 2 to review ─────────────────────────────────────────┐
│ Invoice approvals                                                  │
│ [facts grid: key date · rating · kind and environment · solution]  │
│ [Confirm | Dismiss]                                                │
│ Reason  (Not used in production) (Already migrated) (False match)… │
│ Note    [                                                       ]  │
│                               [Close]  [Skip]  [Dismiss and next]  │
└────────────────────────────────────────────────────────────────────┘
```

- **Card:** the title, then the date, counter and rating, then a small bar (green confirmed, grey dismissed), the counts in words, and one primary button. When nothing is left to review, the button becomes "✓ Reviewed".
- **Rows** (only when expanded): a status dot, the asset, and a muted line (kind, environment, solution, reason). Confirm and Dismiss are quiet text links. "Override rating…" appears once, at the foot.
- **Review:** one exposure at a time, with Skip. Dismiss needs a reason.

### M6: Empty states that name the next step (P11)

```
Your estate
  No changes touch your assets yet.  Estate last read 30 Nov 05:00 · Next match tonight · [Open fingerprint review]
Regulatory change
  No regulatory sources are on.  An admin can switch them on in Feeds (all ship off) · [How]
```

## Simon's choices (2026-11-30)

- **Incorporate M1, M2 and M3.** "I'd really like to incorporate" them.
- **M6:** liked.
- **M5:** the calmer design above, not the first one ("Much cleaner!").
- **Not in 0.4.0.**
- **Release split:** 0.4.1 then 0.5, as proposed. M5 waits because it writes status from the page.
- **Cards:** a switch beside the table, remembered per browser. Cards are the default.
- **Shared pattern note:** in eyw-system.
- **M3:** Chart + agenda, chosen after seeing it at live scale (61 items). A short column chart per week, stacked by rating, opens and jumps to a week group; each group shows its rating mix, horizons and action count, then its top five, with Show all.
- **Rating colours:** one warm hue, light to dark (Low to Critical), in place of four hues. The four-hue set failed the colour check: Critical and High couldn't be told apart, even with full colour vision.
- **Timing (later the same day):** nothing goes into 0.4, and the release split is withdrawn: the design is settled first, with ADR 0030, and feedback from other installs is welcome before any build.
- **Before any build:** Simon wants to review the whole user experience (journeys, routines and ways of working), not only the layout, because the Radar page is already long. These patterns are the building blocks; where each section lives may change with that review.
- **7 December:** that review is done (ADR 0030 and 0031, accepted). The patterns are accepted, and the proposal below is replaced by the 0.5.0 release plan: M1, M2, M3 and M6 in 0.5.0 (read-only), the calmer M5 in 0.6 with the decision log (ADR 0033), and M4 later with its own ADR.

## Proposal

1. **0.4.1, small and low-risk:** M1 (cards and the legend, as a Table / Cards switch), M2 (regulatory rows, including the duplicate line) and M6 (empty states). These change the page only. Cases come first, as for every Radar change (`tests/radar/radar.json`).
2. **0.5:** M3 (the week strip) and M5 (the calmer Your estate cards, Review, and the dialog frame for confirm, dismiss and override).
3. **Later, with its own ADR:** M4 (the review board and side queue).
4. **For future solutions:** keep P1, P2, P3, P10 and P11 as a short shared pattern note (edge plus legend, chips, day counter, facts-grid dialog, empty state with a next step). Where it lives is Simon's call: an EYW design note in eyw-system, or a section in each solution's ADRs.

## Questions for Simon

1. Is the 0.4.1 / 0.5 / later split right, or should M3 (the week strip) come first, as the most visible change?
2. M1: should cards replace the Imminent table, or sit beside it as a switch (proposed)?
3. Do you want a shared pattern note for future solutions, and in which repo?
4. ~~Would clickable HTML mock-ups be worth having?~~ Done: M1, M2, M3, M5 (both designs) and M6, reviewed by Simon on 30 November.

## Consequences

- **Page-only for M1, M2, M3 and M6:** no schema change, no credits, no new permissions.
- **M4 and M5 write status and reasons from the page,** so they bring roles and audit into scope.
- **Every adopted pattern keeps the claim limits** and the "assessment" label on ratings.

## Addendum, 24 December 2026: message colours on the Radar page (Claude's note)

Added with the build, in #150. It changes nothing above: rating colours, the coloured edge, the day counter and the chips for categories stay as they are.

**What Simon asked.** Whether Change Radar's built pages are brought into line with eyw-system's message colour rule (its shared visual patterns, pattern 14, "One colour rule for messages, in every EYW app") was put to him for 0.6.1: asked "11. **Message colours:** in 0.6.1, or later? I recommend later.", he answered "11 - Now" (24 December 2026; the release plan for 0.6.1, open point 4, records the question and his answer). The merge line he merged in the same reply named message colours "outside the build"; the release plan reads "Now" as putting them in 0.6.1, and that reading is Claude's, not his words. Neither says which elements change or to what: everything below is proposed.

**The rule, in short** (eyw-system, `docs/shared-visual-patterns.md`, read on its `origin/main` on 24 December 2026): a message bar, a badge, a status chip or coloured text that tells someone what happened, where something stands or what to do takes its colour from what it means.

- Red: something stopped, failed, was refused, was sent back or is broken, and needs putting right; a refusal that wrote nothing; a message saying something is overdue.
- Amber: it is your turn, or something is not complete or agreed yet, or what is on screen is not live or is not what it seems; and even a refusal or a failure when the page can't say that nothing was written, or when the message is about someone else's change.
- Grey: information only. Green: done or confirmed.
- A chip that labels a category, a level or a stage does not follow it. A message never borrows a level colour. A day counter keeps its own rule.
- Every colour keeps its words and its icon. A screen reader is told no more urgently than before.
- The colour is decided where the words are written.

**Records read first:** this ADR (P1 to P3, the rules, Simon's choices); ADR 0031 (Keep running and Needs you); ADR 0033 (the statuses New, Confirmed and Dismissed); ADR 0039 and its addendum of 24 December 2026 (the stopped-sources line and its wording); ADR 0040 (the "still loading" line); ADR 0041 (key dates); ADR 0042 ("Not yet reviewed", "Reviewed by", the assignment, "Waiting for you" and "overdue"); ADR 0043 (fixed text). None of them sets, in its text, the colour of any element changed here; the 0.6 mock-ups (`docs/decisions/mockups/0.6-mockups.html`) draw three of them (proposals 3, 5 and 7). On the page, "Not yet reviewed" (dark orange) and the "Due by" cell's "overdue" (red) already follow the rule.

**eyw-system's view** was asked before the design (a peer session's view, 24 December 2026; it informs this and decides nothing). It was given proposals 1 to 6 and the first five things left alone in proposal 10 (the marks "Action" and "Action required" only, and rating colours without the matrix's pills), and agreed with each. It corrected one reading: the day counter is not a message, so "nearly late" stays red as P3 has it, and is not made amber. It preferred neutral to the brand tint for "Affects this solution". Asked again about proposals 7 to 9, which came from the build's review, it agreed with each, said that red for the whole "Waiting for you" line when only some of its changes are overdue is a reading (the words carry the split), and asked that the change from the agreed mock-up be flagged to Simon; the merge line names it.

**Proposed (not Simon's).** Each is proposed; agreed if Simon merges #150.

1. **"Only Change Radar admins can switch demo data. Nothing was changed."** goes from amber to red: a refusal that wrote nothing.
2. **"N outcome rule setting(s) can't be read and are ignored ..."** goes from amber to red: broken, and needs putting right.
3. **The stopped-sources line** (both forms: sources have stopped, and Change Radar hasn't checked its sources for N hours) goes from a near-white yellow background (`colorPaletteYellowBackground1`) to a red one: something stopped. Its words, its warning mark and its table are unchanged. The 0.6 mock-ups already draw this line on a red background. The red is the lightest (`colorPaletteRedBackground1`), so that the line's link keeps its contrast, with a thin red edge. The priority matrix's High pill uses the same background token, and takes the same red as its outline when an item needs action; the line's mark and its words are what set a message apart from it, and the rule's "a message never borrows a level colour" is read as met by that. Fluent's own status tokens would be the cleaner choice; no page in this repo uses them and whether the platform's Fluent has them was not checked.
4. **The "N to review" chip** on a change, in the cards and in the table, goes from a red outline to an amber one: it is your turn.
5. **"Your estate is still loading"** goes from grey to amber: the counts on screen are not yet the whole estate. The 0.6 mock-ups already draw this line on a pale yellow (warning) background. It is still announced politely to a screen reader, as before.
6. **"Affects this solution"** goes from a red tint to the neutral one: it labels a relationship, and red there did not mean that something was wrong.
7. **"Waiting for you"** (the line above Needs you, ADR 0042) goes from a grey background to a yellow one (`colorPaletteYellowBackground2`: it is your turn, which the rule makes amber), and to the stopped-sources line's red with its edge when any of the changes it counts is overdue ("a message saying something is overdue"). Its words and its mark are unchanged. The 0.6 mock-ups, which Simon agreed, draw this line in a light blue. The rule gives a message its colour from what it means and says grey is "never a brand colour"; pattern 4's "Blue is for selection and focus only" (marked "(Risk Sizer)" there) points the same way. So the mock-up's colour is not followed here, and the merge line says so.
8. **The message in the review dialog** (where a person confirms, dismisses, assigns or reopens) was always red. It stays red where nothing was changed (the role can't record decisions; the decision could not be recorded; the item's status could not be read). It is amber where part was written and "Try again" finishes it, where the item has changed since (no longer dismissed, or no longer there), and where the dialog's own check of what was entered asks for something before saving.
9. **The three message bars that change colour also change their icon,** because Fluent gives each colour its own (proposals 1, 2 and 5), and the red lines gain a thin edge in the same red (proposals 3 and 7). No other shape, word or layout changes, so no mock-up was made: the release plan asks for one "if it changes what people see beyond colour", and this reads the icon and the edge as part of the colour, as the rule's "keeps its words and its icon" does for the icon.
10. **Left as they are:**
    - the day counter (red inside `deadline_days`, 14 by default; P3);
    - the "Action" and "Action required" marks, the "N action" text and the red outline on the timeline and the matrix (the signal's own flag from its source, a category);
    - "To benefit" and "To cope" (categories);
    - rating colours (one warm hue), and the priority matrix's own level pills (red, marigold and light green: levels, in a palette this build doesn't touch);
    - "Reviewed by" (plain: a record, not a message);
    - the red target text on the "To review" and "Critical waiting" tiles (red only when the target is missed);
    - the demo-data banner and chip (amber already), the "no outcome rules are loaded" bar (amber already) and the load-error bars (red already).
11. **The Fingerprint review page is not changed.** Read against the rule: "To review: N" is amber when there is something to review and neutral at none; "Accepted" is green; "Rejected", "Below threshold" and "Not in the vocabulary" are red, amber and dark orange; its error bars are red. A strict reading would change two things: "Rejected: 0", red even at none; and "Not in the vocabulary, so it can't match any asset", which is nearer "broken, and needs putting right" (red) than its dark orange. Both are left, so that this build changes one page.
12. **Nothing else is changed.** The model-driven app's own forms and views take the platform's colours, and the cards and emails are not pages.

**Not done here.** The page is not uploaded to any environment and was not loaded in a browser, so the new colours have not been seen, in light or dark mode. eyw-system's pattern note still says Change Radar does not follow pattern 14; it is told when this merges, with the two points left on the Fingerprint review page (proposal 11).

**Uploaded since (Claude's note, 24 December 2026).** After #150 merged, the page was uploaded to the development environment from `main`, at 20:48 UK time. Simon was asked "After the merge, shall I upload the Radar page to pp-lab, the dev environment, so the new colours can be seen on screen? I recommend yes.", and answered "merge 150, yes upload the page to pp-lab" (recorded on #150). It has still not been loaded in a browser by Claude, so nobody is recorded as having seen the new colours, in light or dark mode. eyw-system was told by a handover note the same evening.

## Addendum, 28 December 2026: the Critical waiting tile (Claude's note)

Added with release plan 0.7, row 1. The red target text (the addendum of 24 December 2026, item 10) is unchanged: the tile's line is red only when the Critical target is missed.

**What Simon decided.** Asked on 27 December 2026, among other options, "**(d) count, next release:** show the number of Critical exposures waiting, with "oldest N working days · target 1" under it, as the "To review" tile does, in the release after 0.6.1.", he answered "a, d" ((a) is the Active incidents tile: ADR 0007's addendum of 28 December 2026). The questions in full are in release plan 0.6.1, "Run 8's findings 3 and 4".

**What the mock-up's merge agreed.** The mock-up `docs/decisions/mockups/0.7-keep-running-tiles.html` was merged on Simon's "merge 166, yes start row 3 and row 5" (28 December 2026). The merge line he saw said that merging agreed to these choices, among others: "Critical waiting counts exposures;", ""oldest N working days · target T", with "1 working day" and "0 working days" as described;" and "your wording on the Critical tile, and To review left as it is;". The merge record is on #166.

**The tile now** (Keep running; `Get-CriticalTile` in the engine and `getCriticalTile` on the page, with the `criticalTile` cases in `tests/outcomes/outcomes.json`):

- the number: the Critical exposures waiting, counted as "To review" counts exposures (live, status New), where the change's rating (a person's rating if there is one, otherwise the rating for the estate) is Critical;
- under it: "oldest N working days · target T", where T is `triage_target_days_critical` (1 by default); "oldest 1 working day" in the singular, and "oldest 0 working days" on the day one arrives;
- red when the oldest has waited more working days than T;
- with none waiting: 0 and "no Critical exposure waiting", as before.

The "To review" tile is unchanged: "oldest waiting N working days · target T".

**Proposed (not Simon's).** The rating read for "Critical" is a person's rating if there is one, otherwise the rating for the estate: the page's existing rule, which no record names for this tile. `Get-TriageStatus` and `getTriageStatus` gain `criticalToReview`, the count; `criticalWaiting` keeps its meaning (the oldest Critical exposure's working days) and its name, so the cases and the browser kit's oracle that read it don't change meaning.

**Not done here.** The page is not uploaded to any environment, and the browser kit was not run.
