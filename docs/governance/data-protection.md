---
title: Change Radar
subtitle: Data Protection Screening
document: CR-GOV-03
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Data protection officers and privacy teams
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Data protection screening

> **For:** data protection officers and privacy teams. **Kind:** reference, with a pre-filled screening and a processing record.
> **Status:** pre-filled from the design of release 0.7.0. Your organisation is the controller and makes every decision here; the answers below describe what the software does, so that your assessment starts from facts. This is not legal advice.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=data-protection) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=data-protection)

**In your organisation.** Most privacy reviews of AI tools stall on one question: what exactly does the AI see? For Change Radar the answer is short, and this document gives it with the evidence. For a structured way to think about the risks of any AI use case, see [Risk Anatomy of an AI Use Case](https://www.empoweryour.world/modellibrary/06-risk-anatomy-of-an-ai-use-case?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=data-protection) on Empower Your World.

## 1. Purpose of the processing

Change Radar helps the people who run Power Platform and Copilot keep up with Microsoft's changes: it collects Microsoft's announcements, works out which of the organisation's apps, flows, agents and prompts each change touches, rates the impact and alerts the right admins. The processing is about **technology assets, not people**. Personal data is incidental: who owns an asset, who made a decision, who a change is assigned to, who receives alerts.

## 2. Personal data processed

| Category | Data | Whose | Source | Why it's needed |
|---|---|---|---|---|
| Asset ownership | Entra object id of each app, flow, agent or prompt's owner (an identifier, not a name or email) | Makers and owners in the tenant | Power Platform inventory; Dataverse detail | To show who owns an affected asset (backlog: telling solution owners directly) |
| Asset names | Names given by makers, which sometimes include a person's name | Makers | Power Platform inventory | To show which assets a change touches |
| Decisions | The decision log: who confirmed, dismissed, changed a rating or assigned a change, when, with the reason and any note; for an assignment, the name and Microsoft Entra object id of the person assigned (anyone in the tenant, who need not use Change Radar) and the due date; created by and modified by on every row. The name of the person who last reviewed a change, with the date, is also shown on that change's rating cards in Teams and email, to whoever receives them; a rating card doesn't name the person assigned. From 0.6.1 the weekly digest, in Teams and by email, also names people in its Needs you block, where an admin has that block switched on (the digest's "Ratings" subscription, which ships off and is enabled with the digest's other subscriptions when the digest is switched on by script), on the line of each change that still needs someone: the person who last reviewed the change, with the date, and the person the change is assigned to, with the due date or "overdue". The line is there in each week a digest is sent, until the change needs no one, and not only in the week it was rated. Everyone who can read the chat or channel, or who receives the email, sees them. The line of a rating with fixed text (nothing is affected any more) names nobody. If the Create-Planner-Task handler is switched on (it ships off), the person assigned, the due date and the reviewer's name also go to a Planner task, which everyone who can see that plan can read. When a change is assigned again, the person assigned before can stay on its task until someone takes them off in Planner (seen once, in the install test of 0.7.0; release notes, 0.7.0, "Known limits") | Change Radar's users, and anyone in the tenant a change is assigned to | The app, and the tenant's directory for the person assigned | Accountability for decisions about changes |
| Alert recipients | Teams user ids, channels and email addresses set by an admin; the alert log of what was sent to whom | Admins who receive alerts | Configuration | To deliver alerts and keep a record of them |
| Feed contact (from 0.4.0, if regulatory feeds are on) | `feed_user_agent`: an organisation name and a web address or email address, set by an admin and sent with every feed request | Whoever the admin names; use a team mailbox or web page, not a person | Configuration | legislation.gov.uk's fair use policy asks callers to name themselves and give contact details |
| Questions to the agent (optional) | The question asked of Ask Change Radar, in Copilot Studio's conversation records | Users of the agent | The user | To answer the question |

**Not processed:** special category data; data about customers or the public; the contents of apps, flows or business records; message or email content; activity or productivity monitoring of individuals. Change Radar doesn't profile people or make decisions about them. (It does show the people who receive its alerts when a change assigned to a named person is overdue: see section 3.)

## 3. Screening questions

Answer these with your own policy; the second column says what Change Radar does.

| Screening question | What Change Radar does | Likely answer |
|---|---|---|
| Is special category or criminal offence data processed? | No | No |
| Is there large-scale or systematic monitoring of individuals? | No: it monitors technology assets. Owners are recorded as identifiers to route information about their assets. From 0.6.0 a change can be assigned to a person with a due date, and the Radar page marks it overdue. From 0.6.1 the weekly digest can say so too, in the chats, channels and email addresses it goes to, where an admin has its Needs you block switched on: while a change still needs someone, its line in the digest's Needs you block (one of the first ten lines) names the person assigned, with the due date or, once the due day has passed, "overdue" (not on a rating with fixed text), in each week a digest is sent and not only the week it was rated. Change Radar records the decisions people make in it (section 2), but not whether or when the person assigned did the work | No |
| Is there automated decision-making with legal or similarly significant effects on people? | No. Decisions are about changes and assets, and people review and override them | No |
| Is there profiling or scoring of individuals? | No | No |
| Is new technology, such as AI, used? | Yes: AI writes ratings' rationale and describes Microsoft's announcements. It receives no personal data (section 4) | Yes, low risk |
| Are data sets matched or combined? | Inventory metadata is matched with Microsoft's announcements. No personal data sets are combined | No |
| Is data transferred outside the organisation's geography? | Data is stored in the environment's region. AI prompts may be processed in another region only if an administrator allows data movement across regions, and they contain no personal data. If you connect an AI tool from outside Microsoft through the Dataverse MCP server (optional; the Connecting AI Tools guide), the rows it reads go to that tool's provider | Check your environment's setting, and which AI tools you allow |
| Are vulnerable people's data processed? | No | No |
| Could the processing prevent people exercising rights or using a service? | No | No |

**Likely outcome:** a full data protection impact assessment is **not usually required**, because none of the high-risk indicators applies and the AI receives no personal data. Record the screening, and repeat it if you switch on an option that changes the answers: Ask Change Radar, email alerts to wide distribution lists, the Create-Planner-Task handler, the weekly digest's Needs you block, an AI tool connected through the Dataverse MCP server, or a future feature that notifies owners directly. An install upgrading from 0.6.0 with a digest switched on by script has that block on from the upgrade, and no digest named people before 0.6.1, so repeat the screening before upgrading, or switch the block off (section 2 names its subscriptions; disable them under Operations, Subscriptions).

## 4. What the AI receives

| Prompt | Receives | Personal data |
|---|---|---|
| Fingerprint | A Microsoft announcement's title, products and summary | None |
| Rating | The announcement, and counts and facets of affected assets ("3 cloud flows, 2 in production") | None: no asset, owner or environment names |
| Text recognition | Microsoft's public licensing guides | None |
| Ask Change Radar (optional) | The question, and the rows the asker is allowed to read | Possibly: asset names and owner ids, if the asker's role shows them |
| An AI tool you connect through the Dataverse MCP server (optional, from 0.6.1; none is connected by the install) | The rows the person using it is allowed to read | Possibly: asset names and owner ids, and the decision log's names of people who decided and who were assigned. A tool from outside Microsoft sends what it reads to its provider (the Connecting AI Tools guide) |
| Regulatory change (from 0.4.0) | Nothing: regulatory items are never fingerprinted or rated | None |

**Regulatory sources** (from 0.4.0, all switched off until an admin chooses). The collectors read public pages and APIs: the EU Publications Office, the European Commission's digital strategy site, legislation.gov.uk and the US Federal Register. Each request carries only the `feed_user_agent` value; no estate data, user data or Change Radar records leave the environment.

Microsoft states that AI Builder prompt inputs and outputs aren't used to train foundation models and aren't shared with the model's maker (Learn, 2026-11-24, [AI Builder architecture](https://learn.microsoft.com/ai-builder/ai-builder-architecture)).

## 5. Record of processing (a draft entry)

| Field | Draft entry |
|---|---|
| Name of the processing | Change Radar: Power Platform and Copilot change monitoring |
| Purpose | Keeping the organisation's Power Platform and Copilot estate safe and supported as Microsoft changes the platform |
| Lawful basis | To decide. Legitimate interests (operating and securing IT services) is a common choice; record your balancing test |
| Data subjects | Makers and owners of Power Platform assets; Change Radar's users; anyone in the tenant a change is assigned to; alert recipients |
| Data categories | Entra object ids; asset names; user records of decisions; the name and Entra object id of a person a change is assigned to, with the due date; Teams ids and email addresses for alerts |
| Recipients | The platform team and admins with a Change Radar role; alert destinations set by an admin (Teams chats and channels, and email addresses), where a rating card names the person who reviewed the change and, from 0.6.1, where that block is switched on, a change's line in the weekly digest's Needs you block names the person who reviewed the change, with the date, and the person it is assigned to, with the due date or "overdue", in each week a digest is sent until the change needs no one; if the Create-Planner-Task handler is on, everyone who can see its plan; if regulatory feeds are on, the public sites they read receive the `feed_user_agent` contact |
| Processors | Microsoft (Dataverse, Power Automate, AI Builder, Teams, Exchange, and Planner if that handler is on), under your existing Microsoft agreements. If you connect an AI tool from outside Microsoft, its provider |
| International transfers | None by design. AI prompts only if an administrator allows data movement across regions, and they contain no personal data. An AI tool from outside Microsoft, if you connect one, sends what it reads to its provider: check where that is |
| Retention | To decide. Suggested: 13 months for run logs, events and the alert log; the life of the installation for decisions (see Security and Data Handling, section 4) |
| Security measures | See Security and Data Handling: least privilege, read-only identities, certificate in Key Vault, Dataverse security roles, no telemetry |

## 6. People's rights

- **Access:** an owner's assets can be found by their Entra object id in the Assets view; decisions by the user who made them, and assignments by the person assigned, in the app's Decisions view.
- **Erasure and correction:** asset data is refreshed from Microsoft's inventory every night, so an asset reassigned in the tenant changes in Change Radar. An asset deleted in the tenant keeps its row, with the date it was last seen and, from 0.6.0, the date it was marked as gone, until a Change Radar admin deletes it. The alert log can be deleted by a Change Radar admin. From 0.6.0 the decision log is append-only: no Change Radar role can change or delete a row, so correcting or erasing one is for a System Administrator, and Dataverse auditing records the deletion if the environment's auditing is on. Deleting either removes the audit trail, so record why. A Planner task the handler made is never deleted by Change Radar: delete it in Planner.
- **Objection:** the asset data comes from Microsoft's tenant inventory, which every Power Platform administrator can already see. Change Radar has no per-owner exclusion today; if your balancing test calls for one, raise it as an issue in the repository.

## 7. Decisions for your organisation

1. The lawful basis, and the balancing test if it is legitimate interests.
2. Retention periods, set as Dataverse bulk delete jobs.
3. Whether data movement across regions is allowed for the environment.
4. Who receives alerts, and whether email is used; from 0.6.1, whether each weekly digest carries its Needs you block, which names reviewers and assignees to everyone the digest goes to.
5. Whether Ask Change Radar is enabled, and for whom.
6. Whether the privacy notice for staff needs a line about IT asset monitoring (it usually already covers it).
7. Whether the Create-Planner-Task handler is switched on, and who can see its plan.
8. Whether any AI tool may be connected through the Dataverse MCP server, and which.
