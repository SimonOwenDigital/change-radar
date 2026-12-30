---
title: Change Radar
subtitle: Accessibility Statement
document: CR-GOV-07
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Accessibility leads, procurement and the service owner
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Accessibility statement

> **For:** accessibility leads, procurement and the service owner. **Kind:** reference.
> **Status:** describes release 0.7.0. Change Radar has not had a formal accessibility audit. The Radar page as 0.6.1 builds it had a keyboard, focus, reflow and zoom walkthrough on 28 December 2026, and its colour contrast was worked out from its source (section 2); 0.7's fix for long names was seen on screen in its upgrade trial on 30 December 2026. This statement says what was designed for, what was checked, and the known gaps.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=accessibility) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=accessibility)

## 1. What Change Radar's interface is made of

| Part | Built by | Accessibility |
|---|---|---|
| The Radar page and the Fingerprint review page | Change Radar (generative pages: React with Microsoft's Fluent UI components) | Designed to WCAG 2.1 AA; partly checked (section 2) |
| Forms, views and navigation in the Change Radar app | Microsoft (model-driven app) | Microsoft's own conformance |
| Teams cards and the weekly digest | Microsoft (adaptive cards in Teams), content by Change Radar | Microsoft's own conformance for the card; Change Radar's text is plain and short. From 0.6.1 each line of the digest's Needs you block starts with a coloured mark, always followed by the rating in words |
| Email alerts (optional) | Change Radar's HTML, sent through Outlook | Simple HTML with headings and lists; not separately checked. From 0.6.1, in the email digest's Needs you block, "Not yet reviewed" and "overdue" are bold as well as coloured, and each line's coloured mark is hidden from screen readers, since the rating follows it in words |
| Ask Change Radar (optional) | Microsoft (Copilot Studio in Teams and Microsoft 365 Copilot) | Microsoft's own conformance |

## 2. What was checked

On the Radar page as 0.6.1 builds it, in a walkthrough on 28 December 2026 in a development environment, with the keyboard only, then a reflow and zoom check:

- **Keyboard:** the views down the side, "Viewing as", the time control and the filters, "Who acts" among them, and a column or count in "What lands when" can all be reached and used. On a change's card, the "Reviewed by" or "Not yet reviewed" line, the folded "What it touches" table (opened with Enter) and the "Assigned to" and "Due by" lines can be reached and read, as can the decision log in the Obligations view ("Evidence of response"). The review dialog's fields, the search for a person to assign and the due date included, can be reached without a mouse; Escape or Cancel closes it, and the focus goes back to a sensible place. The lines at the top of the page that were showing can be read, and their links reached.
- **Visible focus:** the keyboard focus is visible throughout the keyboard steps.
- **Messages:** each coloured bar and status line says in words what it means.
- **Reflow:** at about half the browser's width, apart from the long-name overlap below, nothing overlaps or is cut off, and the page doesn't scroll sideways. The same at 200% zoom at full width.
- **One fault found, fixed in 0.7:** in "What it touches", an item name with no spaces (a long technical name) ran into the "Kind" column beside it, so the two overlapped. 0.7 changes the page so that these cells wrap inside their columns. In 0.7's upgrade trial (install test, run 9, step 23, 30 December 2026) an 88-character name with no spaces was seen on screen wrapping over four lines inside the "Item" column, with "Kind", "Environment" and "Where it is" each in its own column and nothing overlapping.

The folded "Earlier assessment", the Planner line and the line that gives both dates show only on some changes, and weren't reported on separately (section 3).

**Contrast,** worked out from the page's colours (Fluent UI's light theme) with the WCAG 2.1 formula, not measured on screen: every text colour meets 4.5:1 on the backgrounds it sits on, except the small red "action" label in a low-impact cell of "What lands when", shown as a matrix (section 3, which also records how its new colour looked on screen). The focus outline is black.

Earlier, on the two generative pages, in a walkthrough on 23 November 2026, before the parts added in 0.6.0:

- **Keyboard:** the outcome list, filters, buttons, the Overview's sectors and the chart's columns can all be reached with Tab and used with Enter or Space, without a mouse.
- **Visible focus:** the keyboard focus is visible throughout.
- **Reflow:** at about half the browser's width, nothing overlaps and the page doesn't scroll sideways.
- **Plain language:** British English throughout; no jargon a colleague would need explained.

The pages were also built to these rules: accessible names (ARIA labels) on controls, semantic HTML, keyboard navigation, and a confirmation dialog for actions that close or widen matches, and the Fingerprint review page designed to announce the result of each change to screen readers (not yet checked with a screen reader).

## 3. Known gaps

- **No formal audit** against WCAG 2.1 AA has been done.
- **Screen reader testing** (NVDA, JAWS, VoiceOver, Narrator) has not been done.
- **The Fingerprint review page** has not been checked since 23 November 2026.
- **The small red "action" label** in a low-impact cell of the Radar page's "What lands when", shown as a matrix, had a contrast of 3.95:1, below the 4.5:1 that small text needs; the count and the cell's red outline also show it. 0.7 changes its colour to a darker red, calculated at 7.26:1 against that cell's background in Fluent UI's light theme (dark theme not calculated). On 28 December 2026, in the development environment with the 0.7 page uploaded, the label in its new colour was seen on screen on a medium-impact (amber) cell and found easy to read; no low-impact cell there had an action, so it has **not yet been seen on a low-impact cell**, and this stays listed until it has been. In 0.7's upgrade trial (install test, run 9, step 13, 29 December 2026) the Low row was empty, so it wasn't seen there either; the labels on the medium-impact cells were dark red on amber (read from screenshots of the page).
- **Not all the parts added in 0.6.0 were seen on 28 December 2026:** only one of the review dialog's ways in (Review, Review again, Reopen or Change assignment) was used; the folded "Earlier assessment", the Planner line and the line that gives both dates weren't reported on; and the lines at the top of the page were checked only where they were showing.
- **Colour:** ratings use one hue, light to dark from Low to Critical, and the Overview uses orange (push) and blue (pull); every colour has a legend, and each item also has its rating or kind in words. From 0.6.1 the Radar page's messages take their colour from what they mean: red for something stopped, refused or overdue, amber for something that is your turn or not yet complete, grey for information. Each keeps its words, so colour is never the only sign.
- **Charts:** how the Overview radar, the What lands when chart and the matrix read to a screen reader is **to verify**. Each has the same numbers as text: the Overview's table, each column's label, and the lists (cards or a table).
- **Zoom** beyond 200% (for example 400%) has not been tested.

## 4. Reporting a problem

Open an issue in the GitHub repository with the label "accessibility", describing the page, what you tried, and the assistive technology you use. Don't include tenant data. Fixes ship in the next release.

## 5. If you adopt Change Radar

If your organisation must meet a legal accessibility standard, run your own check of the two generative pages with your usual tools and assistive technology before go-live, and report what you find.
