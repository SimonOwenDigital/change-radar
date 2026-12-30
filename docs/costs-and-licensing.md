---
title: Change Radar
subtitle: Licensing and Cost Summary
document: CR-COS-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Procurement, licensing and budget holders
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Licensing and cost summary

> **For:** procurement, licensing and budget holders. **Kind:** reference.
> **Status:** from the Requirements reference (Microsoft Learn checked 24 November 2026, and measured in a development environment and two clean installs). Microsoft's licensing is changing; the Microsoft licensing guides are the authority, and this is not a licensing opinion. Prices are not given: use your own.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=costs-and-licensing) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=costs-and-licensing)

**In your organisation.** The cost of Change Radar is mostly a question of AI capacity, and AI capacity is a question every organisation adopting Copilot now faces: who allocates it, to what, and how it's watched. For how to make that kind of decision once and reuse it, see the [Make AI Adoption Safe](https://www.empoweryour.world/journeys/make-ai-adoption-safe?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=costs-and-licensing) journey on Empower Your World.

## 1. What's free

- **The software:** open source under the Apache License 2.0. No subscription, no per-user charge.
- **Hosting:** none. It runs entirely in your own tenant.
- **Matching, collection and alerts:** no AI, so no credits.
- **Recording decisions and assigning changes** (from 0.6.0): no AI, so no credits.
- **The weekly digest's Needs you block, and saying when a Learn table feed reads nothing** (from 0.6.1): no AI, so no credits. Each digest flow reads one row a week to see whether its block is switched on and, where it is, makes four more Dataverse reads a week, also in a week when it sends nothing. A Learn table feed flagged for reading nothing has the page it already fetches each day read again in full, until it reads a row, an admin accepts an empty table (`-AcceptEmptyPage`), or, for a heading with no date, the page or the feed's profile gives a date again: no extra page request.
- **Reading public sources:** no cost.
- **Regulatory change** (from 0.4.0, off by default): no credits. Regulatory items are never fingerprinted or rated, and the register is loaded by a script.

## 2. Licences

| Who | Licence | How many |
|---|---|---|
| The connection owner (the account the flows run as) | **Power Automate Premium**, or Process licences on the flows | One |
| People who open the Change Radar app | A licence with **premium Power Apps** use rights: Power Apps Premium, Power Apps per app, or pay-as-you-go | One per person, whatever their role. From 0.5.0 the outcome views are written for more roles (CoE Lead, governance and compliance, architects, business sponsors, FinOps), usually with the read-only Change Radar Viewer role; each of them needs the licence too. Microsoft tightens enforcement for model-driven apps from February 2027 |
| People who only receive Teams cards and the digest | A Teams account | No extra licence |
| People a change is assigned to (from 0.6.0) | None to be assigned: it can be anyone in the tenant. To open the change in the app they need the app licence above and a Change Radar role | As assigned |
| People who use Ask Change Radar (optional) | Nothing more with a **Microsoft 365 Copilot** licence; otherwise each question is billed in Copilot Credits | As used |

## 3. Capacity

| Capacity | Need |
|---|---|
| **Dataverse database** | At least **1 GB available** in the tenant to create the environment. Change Radar's own data is small (a first night held 773 signals, 76 assets and 572 events); its size after a year is **to verify** |
| **AI Builder credits or Copilot Credits**, allocated to the Change Radar environment | See section 4 |
| **Dataverse log capacity** | Only if you turn on auditing for the environment, which the Installation Guide recommends from 0.6.0 as a second line behind the decision log. Audit logs use the environment's log storage; how much is **to verify** |
| **Azure** | One Key Vault holding one certificate, for the reader identity |

## 4. AI credits by estate size

One prompt call costs about **5.5 AI Builder credits**, or about **0.46 Copilot Credits** (measured; the Copilot Credit figure was checked against billing in November 2026). The cost depends mostly on how many Microsoft changes you watch, not on the size of your estate. From 0.6.0 each rating also returns one short field, who acts; these figures were measured before that and have not been measured again.

The flows spend AI Builder credits while your environment has any, then Copilot Credits. As seeded AI Builder credits end at licence renewal, plan in Copilot Credits.

| | Small | Medium | Large |
|---|---|---|---|
| Assumed estate | 10 signals touching your estate | 50 | 150, with every feed on and every signal rated |
| **First month** (one-off backlog plus a normal month) | About 5,400 AI Builder credits, or 455 Copilot Credits | About 7,100, or 595 | About 19,300, or 1,610 |
| **Each month after** | About 2,200, or 185 | About 3,700, or 310 | About 9,100, or 760 |

- **The ceiling:** per-run caps (25 each by default) hold any month to about **12,400 AI Builder credits, or 1,035 Copilot Credits**, whatever happens. In the first fortnight a catch-up allowance raises the ceiling to about 29,700, or 2,480, so the backlog clears in about a week.
- **Capacity resets monthly** and doesn't roll over: allocate for the first month.
- **For scale:** a Copilot Credit pack is 25,000 credits a month, and a Power Automate Premium licence bought before 1 November 2026 includes 5,000 AI Builder credits a month until it renews.
- **Your own figures:** after a fortnight, `setup/Get-CreditEstimate.ps1` forecasts your use from your own data.

## 5. Optional extras

| Extra | Cost |
|---|---|
| Ask Change Radar | About **10 Copilot Credits a question**, unless the asker has a Microsoft 365 Copilot licence |
| Licensing guide text recognition | About 3 AI Builder credits each time Microsoft publishes a new guide (billing per page is **to verify**) |
| Email alerts | An Office 365 Outlook connection; no extra licence |
| Azure updates on AI services (the `AZ-AI` feed, from 0.6.0; ships switched off) | Nothing until you switch it on. Each item it then brings is fingerprinted and rated, at the cost of a prompt call each (section 4), within the same caps. How many items it adds is **not yet measured**: a test on 22 December 2026 brought in 20 from the 30 days before |
| Planner tasks for assigned changes (the Create-Planner-Task handler, from 0.6.0; ships switched off) | No AI credits. A Planner connection and a plan; Planner's own licensing isn't covered here |
| AI tools reading Change Radar through the Dataverse MCP server (from 0.6.1, a guide: Connecting AI Tools) | Microsoft says billable use of the server is measured in Copilot Credits, and that whether it is billed depends on how you reach the server and on your licence (Learn, checked 28 December 2026). The credit estimate script doesn't count it |

## 6. What to budget

| Item | Unit | Typical quantity |
|---|---|---|
| Power Automate Premium | Per user, per month | 1 |
| Premium Power Apps use rights | Per user, per month (or per app) | The platform team and anyone who opens the app |
| AI capacity | AI Builder credits or Copilot Credits, per month | From section 4; the first month is the peak |
| Dataverse database capacity | GB | 1 GB to create the environment |
| Azure Key Vault | Per operation and per certificate renewal | One vault, one certificate a year |
| People's time | Hours per week | About 10 minutes a day of triage, and a short weekly review (User Guide) |

The Requirements reference gives the evidence and the Learn links for every line here.
