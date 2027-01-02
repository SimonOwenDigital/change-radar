---
title: Change Radar
subtitle: Security and Data Handling
document: CR-GOV-02
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Security reviewers, the Centre of Excellence, data protection and IT risk
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Security and data handling

> **For:** security reviewers, the Centre of Excellence, data protection and IT risk. **Kind:** reference.
> **Status:** as built in release 0.7.0. Releases are proved by install tests in a separate environment (fresh installs, and an upgrade for each release since; `install-test-log.md`); where a part of 0.6.0 to 0.7.0 has not yet been seen working in a live environment, this document says so. It answers one question: what does Change Radar read, write, store and send, as whom, and at what cost? Every identity and permission here is one the install creates; nothing else is needed.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=permissions-and-data) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=permissions-and-data)

**In your organisation.** A tool that watches the whole Power Platform estate needs broad visibility, and that is exactly what a security reviewer should be wary of. Change Radar takes the opposite approach to most estate tools: it reads, it never writes to the estate, and every identity it uses is the least that Microsoft's APIs accept. Its rules are data you can inspect, and its behaviour is the same in every tenant. For a wider view of governance that is written as rules and data, not as documents, see [Governance as Code](https://www.empoweryour.world/modellibrary/11-governance-as-code?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=permissions-and-data) on Empower Your World.

## 1. Summary

| Question | Answer |
|---|---|
| What does it read? | Microsoft's change announcements (service health and Message Center through Microsoft Graph; the public roadmap, Learn pages, blogs and licensing guides), and metadata about the organisation's apps, flows, agents and prompts (the Power Platform inventory, and solution and prompt detail in the environments you name). When someone assigns a change, the page also searches the names of people in the tenant's directory, as the person signed in |
| What does it write? | Only its own tables, in its own environment. Nothing in the estate is changed. One optional handler, Create-Planner-Task, makes and updates Planner tasks in one plan you name; it ships switched off (section 6) |
| What does it store? | Signals, the estate's metadata (names, types, environments, connectors, models, owners' Entra object ids), what each change touches, ratings and their reasons, the decisions people record (who decided, and who a change is assigned to), events, run logs and an alert log. No business data from inside apps or flows |
| What does it send, and where? | AI prompts run by Microsoft in the environment's AI Builder service receive Microsoft's announcement text and facet counts, never asset, owner or environment names. Alerts, if you switch them on, go only to the Teams chats, channels and email addresses you set. Planner tasks, if you switch that handler on, go only to the plan you set |
| As whom? | A reader app (read-only Graph and Dataverse permissions, certificate in Key Vault), and a connection owner whose connections the flows use. Planner tasks, if that handler is on, are made as the account behind the Planner connection |
| Anything outside Microsoft's cloud? | Nothing is sent. Public pages are read with a plain request that identifies itself (the `feed_user_agent` setting). If you switch on the regulatory feeds (ADR 0028; all ship off), it also reads official EU, UK and US government sites; the request carries only the search terms and dates in the feed's address, and the User-Agent you set (with the contact details legislation.gov.uk asks for). There is no telemetry. The one exception is your choice: if you connect an AI tool from outside Microsoft ([Connect AI tools to Change Radar](../connect-ai-tools.md)), what it reads goes to that tool's provider (section 5) |

## 2. Identities and permissions

![Figure 1. Identities and permissions: every identity, what it can do, and to which resource](../diagrams/09-security.svg)

| Identity | Permission | On | Why | How to revoke |
|---|---|---|---|---|
| **Reader app** (Entra app registration, certificate credential) | `ServiceHealth.Read.All` and `ServiceMessage.Read.All`, application permissions with admin consent | Microsoft Graph | Service health and Message Center | Remove the consent or delete the app registration |
| | **Change Radar Reader** role: organisation-level read only (section 3) | Each detail environment (`detail_environments`) | Solution, prompt and caller detail | Remove the application user from the environment |
| **Connection owner** (a named admin or service account) | Query Power Platform resources, delegated; the account is a **Global Reader** (or a Power Platform administrator) | Power Platform inventory, tenant-wide | The estate inventory, and the type and managed state of each detail environment. The inventory API accepts only a signed-in user, not a service principal | Delete the connection |
| | Write Change Radar's own tables (System Administrator in the Change Radar environment today) | The Change Radar environment | The flows record signals, exposures, ratings and events | Delete the connection; the flows stop |
| | Post cards to Teams; send email (Office 365 Outlook) | The destinations in `alert_destinations` | Alerts, only from handlers that are switched on | Switch the handler off (`Set-Handlers.ps1 -Off`), or delete the connection |
| | Create and update Planner tasks (Planner connection; none is created by the install) | The one plan named in `crdr_plannerplan` | A task for each assigned change, only when the Create-Planner-Task handler is switched on (section 6) | Switch the handler off (`Set-Handlers.ps1 -Off`), or delete the connection |
| **People** | **Change Radar User**: read every table; set an exposure's status, an override, a signal's Watched flag (and clear its Planner task id, section 6) and a fingerprint's review status; add rows to the decision log. **Change Radar Admin**: the same, and configure settings, rules, vocabulary, feeds and subscriptions. No Change Radar role can change or delete a row of the decision log (ADR 0033); a System Administrator still can, and Dataverse auditing records it when the environment's auditing is on. **Change Radar Viewer** (from 0.5.0, ADR 0033): read every table and change nothing, for people who follow the outcome views without triaging. When assigning a change, the Radar page searches the tenant's directory by name (Dataverse's read-only table of Microsoft Entra users) and reads the chosen person's own security roles, as the person signed in (built; in the install test of 0.7.0 a person was found and assigned from the page, but whether the search across the tenant found them was not recorded: run 9, step 25) | Change Radar's tables | Using and running it | Remove the role |
| **People asking Ask Change Radar** (optional) | Read, **as themselves**, through the Dataverse MCP tool with only `read_query` and `describe` switched on | Change Radar's tables | Questions in Teams and Microsoft 365 Copilot. Without a Change Radar role, they get no data (tested) | Stop sharing the agent |
| **People reading through their own AI tool** (optional; nothing is connected by the install) | Read, and change, **as themselves**, only what their own Dataverse roles allow, through Microsoft's Dataverse MCP server. An administrator must first allow the tool's client in the environment. Give **Change Radar Viewer** to people who should only read | The Change Radar environment | Questions from a tool such as GitHub Copilot or Claude ([Connect AI tools to Change Radar](../connect-ai-tools.md)). Written from Microsoft's documentation (Learn, 2026-12-28), and tried with Change Radar on 2026-12-28 through the local proxy: a Viewer could read, and was refused a write | Switch the client off in the environment's Dataverse Model Context Protocol settings, or remove the person's role |
| **Dataverse service principal** | Key Vault Secrets User | The reader's Key Vault only | Dataverse reads the reader's certificate, with its private key, through a secret environment variable, for the flows | Remove the role assignment |
| **Whoever runs the install** | Key Vault Certificates Officer and Key Vault Secrets User | The reader's Key Vault only | `setup/New-ReaderIdentity.ps1` gives both to the person who runs it: the first to create the certificate, the second to point Change Radar at it and to run the reader check. Some later tasks need them again | The script doesn't remove them: remove both role assignments after the install, and check the flows still sign in ([Installation Guide](../install.md#4-give-the-reader-access-to-the-environment), step 4) |

The **User** role was tested at the first clean install with a real account holding only Basic User and Change Radar User: 32 of 32 checks passed, including refusals (HTTP 403) to change settings, feeds or rules. It wasn't run on 0.6.0 or 0.6.1, where the install check read the roles' privileges instead (install test, runs 7 and 8). It was run again on 0.7.0, in its install test, as an account holding only Basic User and Change Radar User: 35 of 35 checks passed, including refusals (HTTP 403) to change a setting, a feed, a rule or a decision, and to create a rule, a subscription, a vocabulary value or a signal (install test, run 9, step 26).

## 3. The reader's Dataverse role

Organisation-level **read** on the tables below. `setup/New-ReaderIdentity.ps1` grants it and `setup/Test-ReaderIdentity.ps1` proves it, failing on any create, write, delete, append, assign or share privilege, with one exception: the two platform defaults described under the table.

| Privilege | Tables it reads | Why |
|---|---|---|
| `prvReadcrdr_*` | Change Radar's own tables, except the decision log (`crdr_decision`), which the reader can't read (ADR 0033) | Its configuration and records |
| `prvReadSolution`, `prvReadPublisher` | Solutions and publishers | Which solutions hold each asset, and whether Microsoft or a maker published them |
| `prvReadbot`, `prvReadbotcomponent` | Agents and their components | Agent detail |
| `prvReadWorkflow`, `prvReadconnectionreference` | Flows and connection references | Component detail; which flows call a prompt |
| `prvReadCanvasApp` | Canvas apps | Which apps use a maker-built code component |
| `prvReadmsdyn_AIModel` | Prompts (and their run configuration) | Which model each prompt uses, so a model retirement shows which prompts it touches |

**Flow definitions.** For each flow that contains an AI Builder action, the detail step reads the definition, keeps only the operation name and the id of the prompt it calls, and records "this flow calls this prompt on this model". The definition itself is never stored, logged or sent anywhere.

**Platform defaults.** Dataverse adds nine baseline privileges to every new security role, and they can't be left out: read on plug-in and SDK metadata and on SharePoint documents and data, plus **create and write on SharePoint data** (`prvCreateSharePointData`, `prvWriteSharePointData`). Basic User and the other standard roles have the same two. `Test-ReaderIdentity.ps1` allows exactly these two and fails on any other. They are understood to back the SharePoint documents grid and hold no Change Radar data (**to verify**). They apply to the Change Radar User and Reader roles alike.

## 4. What is stored

All data stays in Change Radar's own Dataverse environment, in twenty-two tables prefixed `crdr_`, owned by the organisation.

| Data | Examples | Personal data? |
|---|---|---|
| Signals and their versions | Message Center posts, roadmap items, incidents, retirements | No. Message Center text is published to your tenant by Microsoft, so treat it as internal |
| The estate | Asset names, types, environments, connectors, models, solution membership | **Yes, indirectly:** each asset records its owner's **Entra object id** (not a name or email), and asset names sometimes contain a person's name |
| What changes touch | Fingerprints, exposures, matched rules and evidence | No |
| Ratings and decisions | Assessments, rationale, recommended action, overrides with reasons; the decision log (each confirm, dismiss, rating change and assignment, with its reason, note and date) | **Yes:** who decided (a Dataverse user); for an assignment, the name and Microsoft Entra object id of the person assigned, who can be anyone in the tenant, and the due date; and the standard created by and modified by fields on every row |
| Alerts | The alert log: what was sent, to which destination, when | **Yes:** the chats, channels and email addresses you set |
| Settings | `alert_destinations`, `alert_recipient` | **Yes:** addresses or user ids of the people who receive alerts |
| Run logs | Collection runs, handler runs, events, source statuses | No |

The [Data Protection](data-protection.md) screening covers the personal data in detail.

**Retention.** Change Radar keeps the estate current: it replaces fingerprints and solution memberships as the estate changes. It doesn't delete history. An app, flow or agent that has gone from the tenant is kept, marked "Gone since", with its owner's Entra object id. Signals and their versions, exposures (a resolved one is closed, not deleted), assessments, the decision log, events, run logs and the alert log are kept until you delete them. Set your own retention with a Dataverse bulk delete job; a starting point is 13 months for run logs, handler runs, events and the alert log, and the life of the installation for signals, exposures, assessments and the decision log, which together are the audit trail of decisions.

## 5. What is sent, and where

| What | To | Contains | Never contains |
|---|---|---|---|
| **Fingerprint prompt** | AI Builder, in the environment (Microsoft-operated model) | A signal's title, products and summary: Microsoft's own announcement | Anything about your estate |
| **Rating prompt** | The same | The signal, and counts and facets of what it touches, for example "3 cloud flows, 2 in production, matched on capability scheduled_prompt" | Asset, owner or environment names |
| **Licensing guide text recognition** | AI Builder | Microsoft's public licensing guide PDF | Anything from the tenant |
| **Ask Change Radar** (optional) | Copilot Studio, Microsoft-operated model | The question, and the rows the asker's role allows the agent to read | Data the asker's role doesn't allow |
| **An AI tool you connect yourself** (optional; [Connect AI tools to Change Radar](../connect-ai-tools.md)) | That tool's provider. For a tool from outside Microsoft, this is outside Microsoft's cloud | The rows the tool reads to answer, as the person signed in. They can include asset names, owners' Entra object ids and the names in the decision log | Data the person's roles don't allow, as Microsoft documents it (Learn, 2026-12-28). Tried with Change Radar on 2026-12-28: with no Change Radar role, a read was refused |
| **Alerts** (when switched on) | Teams chats and channels, email addresses in `alert_destinations` | Signal title, key date, up to five affected asset names, the recommended action, who acts, and the name of the person who reviewed it, with the date. In the weekly digest, from 0.6.1, where an admin has the Needs you block switched on (the digest's "Ratings" subscription), a change's line in that block also carries the name of the person the change is assigned to, with the due date or "overdue", in each week a digest is sent until the change needs no one; rating cards don't carry the assignment, and the line of a rating with fixed text names nobody. For a stopped source: the sources' names and what their last runs recorded | Anything to a destination you didn't set |
| **Planner tasks** (only if the Create-Planner-Task handler is switched on; it ships off) | Microsoft Planner: the one plan you set | The change's reference and title, the recommended action and its reason, the rating, how many are affected, who acts, the reviewer's name, the person assigned and the due date, and links (section 6) | Asset or environment names; anything to a plan you didn't set |
| **Public page reads** | Microsoft's public sites (roadmap, Learn, blogs, Book of News, licensing guides; Azure updates if you switch that feed on) | A plain GET or HEAD request identifying itself with the `feed_user_agent` setting (without it, `change-radar-collector/0.4` and the project's address); the roadmap collector sends `change-radar-collector/0.1` | Anything from the tenant |
| **Regulatory feed reads** (only if switched on; all ship off) | `publications.europa.eu`, `digital-strategy.ec.europa.eu`, `www.legislation.gov.uk`, `www.federalregister.gov` | A plain GET (or a SPARQL query for the EU feeds) with the same User-Agent | Anything from the tenant |

**Where the AI runs.** Prompts run on Microsoft-operated models through AI Builder in the environment's region. Microsoft states that prompt inputs and outputs aren't used to train foundation models and aren't available to other customers or to the model's maker (Learn, 2026-11-24, [AI Builder architecture](https://learn.microsoft.com/ai-builder/ai-builder-architecture)). Where a model isn't deployed in the environment's region, Microsoft may process the prompt in another region only if an administrator has allowed data movement across regions for the environment (Learn, 2026-11-24, [Move data across regions](https://learn.microsoft.com/power-platform/admin/geographical-availability-copilot)). Check the model's availability for your region before you install. The [AI Use Statement](ai-use.md) covers the AI in detail.

**Not enabled:** an option to run prompts on a non-Microsoft model through Microsoft (ADR 0004, option A+) was considered and deferred. It would need an administrator to allow it, and could process data outside the EU Data Boundary.

## 6. What it writes outside its own tables

Nothing, unless you switch on a handler. Every handler ships switched off.

| Handler | Sends | Where | As whom |
|---|---|---|---|
| Notify-Teams | One card per incident, High or Critical rating, deadline at 14 and 3 days, model change and watch list match, and one when a source stops (ADR 0039). A rating card says who acts, and whether a person has reviewed the change: when someone has, it carries that person's name and the date, from the decision log. A stopped-source card was first sent from a live environment in the install test of 0.6.1, and a rating card with "Reviewed by" in that of 0.7.0 | Each `chat:` and `channel:` entry in `alert_destinations`, plus `alert_recipient` | The Flow bot, through the installer's Teams connection |
| Digest-Weekly | One card each Monday: from 0.6.1 a Needs you block, while the **Ratings in the digest** subscription is enabled, then new and changed signals, newly exposed assets, model changes, watch list items. Needs you lists the changes in the live estate that still need someone, the first ten on their own lines and then "and N more", in each week a digest is sent; a line says the rating, the change's title, who acts and, from the decision log, the name of the person who reviewed the change, with the date, and the name of the person it is assigned to, with the due date or "overdue". Everyone who can read the chat or channel sees those names. A rating with fixed text reads "Fixed text from Change Radar, not AI" and its line names nobody. The digest reads its subscriptions to see whether the block is switched on; with none enabled it reads none of the following. For this block the digest reads the exposures, the ratings and the decision log of the live estate through the Dataverse connection, and with each exposure its signal (the title, the reference, the key date, the signal's own rating, who acts, and whether the signal is active); it writes nothing to them. If it can't read them, the digest still goes, says that Needs you is missing and lists nothing there, and the detail of each handler run it included says so. On an upgrade from 0.6.0 the subscription keeps its state, and `Set-Handlers.ps1 -On` switches it on with the digest's other subscriptions, so the block, and its names, start with the upgrade wherever it is on; to have the digest without them, disable that subscription (Operations, Subscriptions), along with any subscription of your own that sends ratings (`assessment.rated`) to the same digest. A digest with this block was first sent from a live environment in the install test of 0.6.1, where no line yet named a reviewer or an assignee; in that of 0.7.0 its lines named the reviewer and the person assigned (run 9, step 31) | The same | The same |
| Notify-Email, Digest-Email | The same as email. From 0.6.1 the email digest's Needs you block, with the same names, shows only while a subscription that sends ratings to the email digest is enabled, normally its own, **Ratings in the email digest**; with none enabled, the email digest reads nothing for the block. The email digest with this block was first sent from a live environment in the install test of 0.7.0, where a line named the reviewer (run 9, step 32). No stopped-source email has yet been sent from one | Each `email:` entry | The owner of the Office 365 Outlook connection: email comes from that mailbox |
| Create-Planner-Task | **It writes:** one Planner task for each change that is assigned to someone in the review dialog. The task carries the change's reference and title; its summary (the recommended action, the reason for the rating, the rating, how many items are affected, who acts, and who reviewed it); the due date; the person assigned; and links back to the change and to its source. A later assignment updates the same task: its title, description, due date and the person assigned. In 0.7.0's install test the new person was added and the person before stayed on the task, though the handler asks Planner to take them off (release notes, 0.7.0, "Known limits"). It saves the task's id as soon as the task is made, so that it never makes a second task for a change; if that save fails, the handler run says so and gives the id to put on the signal. It never deletes or completes a task. A task was first made with it in the install test of 0.7.0: try it in a test environment first | The one plan named in the environment variable `crdr_plannerplan` (a group and a plan, and a bucket if you name one). Everyone who can see that plan can read the tasks | The account behind the Planner connection (`crdr_planner`): tasks are created and changed in that account's name, and it must be a member of the plan's group |

- **Live estate only:** demo and test data is never posted or sent.
- **Choose destinations with care.** Asset names leave Dataverse only to the destinations you set. A channel is seen by everyone in its team, and email can be forwarded.
- With no destination set, nothing is sent and the handler run records why.
- **Create-Planner-Task is the only handler that changes data in another service.** It asks Planner to make a task, to update a task it made, and to write that task's description; it asks for nothing else. With no plan set it writes nothing, and its handler run is marked Failed and says why. The person assigned can be anyone in the tenant, with or without a Change Radar role; Planner decides whether they can see the plan. In the install test of 0.7.0, Planner accepted as a task's assignee a person who wasn't a member of the plan's group (run 9, step 28).
- A handler you write yourself that changes anything outside Change Radar must ship switched off and say what it writes, where and as whom (the Extend guide).

## 7. Security by design

- **Least privilege:** two read-only Graph permissions, a Dataverse role that only reads (plus two SharePoint defaults every role gets), Global Reader for the inventory, and a User role that can't change settings.
- **No secrets in code or settings.** The reader's certificate is generated and kept in Key Vault. Three flows (service health, Message Center and Dataverse detail) and the setup scripts read it, with its private key, to sign in as the reader. It is never stored in code or settings; the flows hide it in their run history, and the scripts hold it in memory only. So anyone who can read the vault's secrets can sign in as the reader: keep that to the Dataverse service principal (and the connection owner, if the check at install step 4 shows they need it), and remove the installer's two roles after the install (section 2).
- **No writes to the estate.** Handlers are the only way anything leaves Change Radar, and they ship off.
- **No telemetry and no external services.** The one exception is your choice: if you connect an AI tool from outside Microsoft ([Connect AI tools to Change Radar](../connect-ai-tools.md)), what it reads goes to that tool's provider.
- **Honest automation.** Public sources are read with a plain request that names itself. Change Radar never imitates a browser.
- **Demo data is labelled.** Every asset, exposure and rating carries its source (live, test fixture or demo), and they are never mixed in one rating. Demo data is off by default and refused in a Production environment.
- **Release integrity.** Each release is built from a named commit, passes Microsoft's solution checker, is exported through a check that scans the source for tenant identifiers, and publishes SHA-256 checksums.

## 8. Threats and mitigations

| Threat | Mitigation |
|---|---|
| Change Radar changes or breaks the estate | Read-only identities; writes only to its own tables; handlers off by default |
| The reader's credential is compromised | Certificate in Key Vault; two read-only Graph permissions; a Dataverse role that only reads (plus two SharePoint defaults every role gets); single tenant. Revoke by removing consent or the certificate |
| The connection owner's account is compromised | It is a Global Reader: it can read, not change, the tenant. Use a dedicated account with strong authentication and conditional access |
| Someone reads data they shouldn't | Dataverse security roles; the agent reads as the user; no role, no data |
| Alert content reaches the wrong people | Destinations set by an admin; handlers off by default; demo data never sent. A Planner task goes only to the plan you name and carries no asset or environment names. The weekly digest's Needs you block, which names reviewers and assignees to every destination of the digest, can be switched off (section 6) |
| A record of a decision is changed afterwards | No Change Radar role can change or delete a row of the decision log; the table is set to be audited (section 2) |
| An AI rating is wrong and drives a bad decision | See the [AI Use Statement](ai-use.md): matching by rules, AI ratings labelled and overridable |
| Uncontrolled AI spend | Per-run caps, a monthly ceiling and a credit estimate (Requirements) |

## 9. Reporting a vulnerability

See `SECURITY.md` in the repository. Never open a public issue containing tenant data.
