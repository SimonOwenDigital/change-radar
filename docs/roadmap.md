---
title: Change Radar
subtitle: Roadmap
document: CR-RMP-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Adopters deciding whether Change Radar is heading where they need, and contributors
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Roadmap

> **For:** adopters deciding whether Change Radar is heading where they need, and contributors. **Kind:** explanation.
> **Status:** **not committed.** These are directions, drawn from the backlog, the specification's enhancements (section 14) and the design decisions (ADRs). Nothing here has a date, and anything may change or be dropped. What exists today is in the Architecture Definition and the release notes.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=roadmap) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=roadmap)

## Near term

| Item | What it would do | Where it stands |
|---|---|---|
| One-step install | A Package Deployer package alongside the manual install, so connections, environment variables and seed data are set in one guided run | Idea; the manual install stays the reference |
| **Regulatory register refreshes** (ADR 0028) | A new snapshot of the EYW regulatory register with each release, so the dates when provisions start to apply stay current. Regulatory change itself shipped in 0.4.0 | 0.6.0, 0.6.1 and 0.7.0 ship the same snapshot as 0.5.1, `snapshot-2026-12-09` (140 rows), in which six Product Liability Directive rows are in force |
| **Outcome views** (ADR 0029 to 0031) | The Radar page rebuilt around six outcomes (Keep running, Obligations, Value, Capability, Adoption, Estate) for six roles, with an Overview radar, a Home for each role, a time range, and a read-only Change Radar Viewer role | Shipped in 0.5.0. 0.7.0 corrects two Keep running tiles, Active incidents and Critical waiting |
| **Same item, two sources** (ADR 0028) | When a document arrives both from a feed and from the register, keep both, each with its own source, and show that they're the same item | Shipped in 0.5.0 |
| **Recorded decisions** (ADR 0033) | An append-only decision log for confirm, dismiss and override, with who, when and why, plus a review dialog on the page; later, resourcing and enablement choices from the Capability and Adoption views | Shipped in 0.6.0 for confirm, dismiss and override; a decision recorded through the page was first seen in a live environment in 0.7.0's install test, as an account that also held System Administrator (release notes, 0.7.0, "Known limits"). The resourcing and enablement choices are not built: later |
| **Say when a source stops** (ADR 0039) | A Teams card or an email, and a line on the Radar page, when a feed or collector has stopped (two failed mornings, or 6 hours for service health and Message Center), so a stopped source doesn't look like a quiet week | Shipped in 0.6.0; the card and the email ship switched off. From 0.6.1 a Learn table feed that runs but reads nothing where it read rows before, or whose table has lost a column or the date in its heading, is reported as stopped too (ADR 0044), and the card, the email and the page's line say when a source's latest run read nothing. A card, for such a feed, was first sent from a live environment in 0.6.1's install test; the email hasn't yet been sent from one. From 0.7.0 a heading that gives a month and no day is read as the first of that month, not as a lost date |
| **Say when nothing is affected any more** (ADR 0043) | When a signal's last exposure closes, its estate summary, rationale and recommended action say so, in fixed text. Up to 0.5.1 the rating dropped to None with 0 affected, but all three kept the old text, so a problem you'd fixed could still look open | Shipped in 0.6.0; the new texts have passed their tests but have not yet been written by a live run. A rating already at None before 0.6.0 keeps its old texts. Still open: what happens to an assignment and a Planner task |
| **Large estates, and things that have gone** (ADR 0040) | Collect big estates within the daily limits by saving only what changed. Show when an app, flow or agent has gone, and stop counting it as affected | Shipped in 0.6.0, with rating made to wait for the night's matching. Tested with 10,000 made-up items in a development environment. Later: a 50,000-item test, and matching with many matches |
| **Dates in a notice's text** (ADR 0041) | When a Message Center notice gives a later date in its text, show it beside Microsoft's own date with the sentence it came from, so a retirement months ahead doesn't look as if it has already landed | Shipped in 0.6.0 |
| **From alert to action** (ADR 0042) | A confirmed change can be assigned, with a due date, and made into a Planner task (a handler that ships disabled); each rating says who has to act; cards say when a person has reviewed them; a guide to reading Change Radar from AI tools through the Dataverse MCP server (0.6.1); Azure updates on AI services as an optional feed | Shipped in 0.6.0, with limits (release notes, "Known limits"): who acts is unproven. In 0.7.0's install test the handler made a Planner task, and when the change was assigned again the person before stayed on it. In 0.6.1: the guide to connecting AI tools through the Dataverse MCP server, its local proxy route followed end to end in a development environment; connecting straight to the endpoint is untried. Also in 0.6.1: the weekly digest opens with Needs you, the changes that still need someone, each with who acts, "Reviewed by" and the assignee, wherever its "Ratings" subscription is on; first sent from a live environment in 0.6.1's install test, where no line yet named a reviewer or an assignee; in 0.7.0's, lines named the reviewer and the person assigned. Later: the assignee and what is overdue in Ask Change Radar |

## Later (proposed, not decided or scheduled)

| Item | What it would do | Where it stands |
|---|---|---|
| **Solution owners** (ADR 0021, backlog B2) | Solution owners see and manage their own solutions' exposures, get their own alerts, and record remediation; the platform owner keeps the overview | Proposed; open questions on ownership, row-level security and licensing |
| **Risk-sized ratings** (spec E1) | Weigh a change's impact by the risk tier of the solution it touches, from a risk-sizing source | Idea; asset ids already stable for it |
| **Owner facets** | Match changes by who owns an asset (a user or a service principal) | Not collected today; needs principals from the inventory |

## Ideas

| Item | What it would do | Where it stands |
|---|---|---|
| **Match changes to ideas and use cases** (spec E2) | Not only "what could this break?" but "what could this enable?": a change that unblocks, simplifies, changes or makes obsolete an idea on your backlog. "Makes obsolete" is the most valuable: it stops investment in something Microsoft is about to ship | Idea |
| **Consumption exposure** (spec E4) | Match billing and limit changes against where credits are actually spent | Idea |
| **Many tenants** (spec E3) | One change-impact service across organisations. Probably one installation per tenant, not a central collector, with consent, isolation and a processing agreement | Idea; a separate decision |
| **An open signal model** (backlog B3) | Publish the signal and fingerprint data (which changes touch which kinds of component), without anything from a tenant, so other tools can use it. Message Center text needs checking against Microsoft's terms first | Idea |
| **Other models for prompts** (ADR 0004, option A+) | Claude as a Microsoft subprocessor, opt-in | Deferred: may process data outside the EU Data Boundary |
| **Copilot Studio Kit inventory** | More agent facets (MCP use, autonomous triggers, HTTP actions) | Optional source; names not yet verified |

## How to influence it

Open an issue on the repository: describe the change you'd like to see in your own words, and what it would let you do. Contributions are welcome (Developer Guide, section 10).
