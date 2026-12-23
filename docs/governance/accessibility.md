---
title: Change Radar
subtitle: Accessibility Statement
document: CR-GOV-07
version: "0.3"
date: 24 November 2026
status: For review
audience: Accessibility leads, procurement and the service owner
owner: Simon Owen
release: Change Radar 0.6.0
intro: keep
breaks: none
---

# Accessibility statement

> **For:** accessibility leads, procurement and the service owner. **Kind:** reference.
> **Status:** describes release 0.6.0. Change Radar has not had a formal accessibility audit, and the parts of the Radar page added in 0.6.0 have not been checked (section 3). This statement says what was designed for, what was checked, and the known gaps.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=accessibility) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=accessibility)

## 1. What Change Radar's interface is made of

| Part | Built by | Accessibility |
|---|---|---|
| The Radar page and the Fingerprint review page | Change Radar (generative pages: React with Microsoft's Fluent UI components) | Designed to WCAG 2.1 AA; partly checked (section 2) |
| Forms, views and navigation in the Change Radar app | Microsoft (model-driven app) | Microsoft's own conformance |
| Teams cards and the weekly digest | Microsoft (adaptive cards in Teams), content by Change Radar | Microsoft's own conformance for the card; Change Radar's text is plain and short |
| Email alerts (optional) | Change Radar's HTML, sent through Outlook | Simple HTML with headings and lists; not separately checked |
| Ask Change Radar (optional) | Microsoft (Copilot Studio in Teams and Microsoft 365 Copilot) | Microsoft's own conformance |

## 2. What was checked

On the two generative pages, in a walkthrough on 23 November 2026, before the parts added in 0.6.0:

- **Keyboard:** the outcome list, filters, buttons, the Overview's sectors and the chart's columns can all be reached with Tab and used with Enter or Space, without a mouse.
- **Visible focus:** the keyboard focus is visible throughout.
- **Reflow:** at about half the browser's width, nothing overlaps and the page doesn't scroll sideways.
- **Plain language:** British English throughout; no jargon a colleague would need explained.

The pages were also built to these rules: accessible names (ARIA labels) on controls, semantic HTML, keyboard navigation, and a confirmation dialog for actions that close or widen matches, and the Fingerprint review page designed to announce the result of each change to screen readers (not yet checked with a screen reader).

## 3. Known gaps

- **No formal audit** against WCAG 2.1 AA has been done.
- **Screen reader testing** (NVDA, JAWS, VoiceOver, Narrator) has not been done.
- **The parts of the Radar page added in 0.6.0** were built to the same rules but have not been checked, with a keyboard or otherwise. They include: the review dialog, with its search for a person to assign and its due date; the "Review again", "Reopen" and "Change assignment" buttons; the "Who acts" filter and labels; the "Reviewed by" line; the folded "Earlier assessment"; the "What it touches" table; the list of decisions; the Planner line and the line that gives both dates; and the lines for a stopped source, an estate that is still loading and "Waiting for you".
- **Colour:** ratings use one hue, light to dark from Low to Critical, and the Overview uses orange (push) and blue (pull); every colour has a legend, and each item also has its rating or kind in words. Colour contrast has not been measured.
- **Charts:** how the Overview radar, the What lands when chart and the matrix read to a screen reader is **to verify**. Each has the same numbers as text: the Overview's table, each column's label, and the lists (cards or a table).
- **Zoom** beyond half width (for example 400%) has not been tested.

## 4. Reporting a problem

Open an issue in the GitHub repository with the label "accessibility", describing the page, what you tried, and the assistive technology you use. Don't include tenant data. Fixes ship in the next release.

## 5. If you adopt Change Radar

If your organisation must meet a legal accessibility standard, run your own check of the two generative pages with your usual tools and assistive technology before go-live, and report what you find.
