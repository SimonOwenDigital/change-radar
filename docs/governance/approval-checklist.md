---
title: Change Radar
subtitle: Governance Approval Checklist
document: CR-GOV-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: Change advisory, architecture, security and data protection boards
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Governance approval checklist

> **For:** change advisory, architecture, security and data protection boards. **Kind:** checklist.
> **Status:** pre-filled for release 0.7.0; the release notes list, under "Known limits", the new parts not yet proved in a live environment. Each line gives the answer and where the evidence is; the reviewer marks whether it is accepted. The last section records what your organisation must decide, and the sign-off.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=approval-checklist) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=approval-checklist)

**In your organisation.** Governance boards are asked to approve tools they can't see inside. This pack is built so they can: every answer below points to a document, a script that proves it, or the source. For how governance can scale without a board reviewing every request, see [Scalable Governance](https://www.empoweryour.world/modellibrary/01-scalable-governance?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=approval-checklist) on Empower Your World.

## 1. The governance pack

| Document | Answers |
|---|---|
| Governance Approval Checklist (this document) | Is it safe to approve, and what must we decide? |
| Security and Data Handling | What does it read, write, store and send, as whom? |
| Data Protection Screening | Is personal data involved, and is a full impact assessment needed? |
| AI Use Statement | Where is AI used, what does it see, and who stays in control? |
| Risk Register | What could go wrong, and what controls exist? |
| Open Source and Support | What are we adopting, who supports it, and how do we leave? |
| Architecture Definition | How is it built, and how does it support the process? |
| Prerequisites and Requirements | What does it need: people, roles, licences, capacity? |

## 2. Security

| Question | Answer | Evidence | Accepted |
|---|---|---|---|
| Does it change anything in the estate? | No. It writes only to its own tables; alerts, and Planner tasks for assigned changes, are the only outputs, and both ship switched off | Security and Data Handling, sections 1 and 6 | ☐ |
| Are permissions least privilege? | Yes: two read-only Graph permissions, a read-only Dataverse role (plus two SharePoint defaults every role gets), Global Reader for the inventory | Security and Data Handling, section 2; `Test-ReaderIdentity.ps1` proves read-only | ☐ |
| Are there secrets in code or settings? | No. The reader's certificate is generated and kept in Key Vault. The flows and the setup scripts read it, with its private key, to sign in; it is never stored in code or settings, and the flows hide it in their run history | Security and Data Handling, section 7 | ☐ |
| Does anything go outside Microsoft's cloud? | No external services and no telemetry. The optional regulatory feeds (from 0.4.0, off by default) read public government sites and send them only the `feed_user_agent` contact. The one exception is the organisation's choice: if it connects an AI tool from outside Microsoft ([Connect AI tools to Change Radar](../connect-ai-tools.md)), what that tool reads goes to the tool's provider | Security and Data Handling, section 5; Data Protection Screening, section 4 | ☐ |
| Can users see more than they should? | Access is by Dataverse security role; the agent reads as the user; a User role was tested with a non-admin account at the first clean install (32 of 32), and again on 0.7.0 in its install test, as an account holding only Basic User and Change Radar User (35 of 35; not run on 0.6.0 or 0.6.1). The reader app can't read the decision log | Security and Data Handling, section 2 | ☐ |
| Is the release what it claims to be? | Built from a named commit, solution checker passed, SHA-256 checksums | Open Source and Support, section 3 | ☐ |

## 3. Data protection

| Question | Answer | Evidence | Accepted |
|---|---|---|---|
| Is personal data processed? | Incidentally: owners' Entra object ids, asset names, who made decisions, who a change is assigned to (anyone in the tenant), alert recipients. From 0.6.1 the weekly digest's Needs you block, where it is switched on, names, on its first ten lines, who reviewed a change and who it is assigned to, to everyone the digest goes to | Data Protection Screening, sections 2 and 3 | ☐ |
| Does the AI receive personal data? | No. Prompts receive Microsoft's announcement text and counts, never names | Data Protection Screening, section 4 | ☐ |
| Is a full impact assessment needed? | Not usually: no high-risk indicator applies. Your DPO decides | Data Protection Screening, section 3 | ☐ |
| Where is data stored? | In the organisation's own Dataverse environment and region | Security and Data Handling, section 4 | ☐ |

## 4. AI

| Question | Answer | Evidence | Accepted |
|---|---|---|---|
| Does AI make decisions? | No. AI describes changes, proposes a generic impact, names who has to act and writes the rationale; matching is by rules, the estate rating adds rule-based weights, and people review, confirm, dismiss and override. Each rated change says whether a person has reviewed it | AI Use Statement, sections 1 and 2 | ☐ |
| Is it tested? | Fingerprint test set 8 of 10 with no false triggers; matching parity 44 of 44. "Who acts", new in 0.6.0, is unproven | AI Use Statement, section 3 | ☐ |
| What happens when Microsoft changes the model? | Change Radar detects it; rerun the test set | AI Use Statement, section 4 | ☐ |
| Is spend controlled? | Per-run caps bound any month; a forecast script | AI Use Statement, section 6; Requirements, section 3 | ☐ |

## 5. Operations and support

| Question | Answer | Evidence | Accepted |
|---|---|---|---|
| Who supports it? | Your platform team; community support with no service level | Open Source and Support, section 2 | ☐ |
| Can we check it's working? | `Test-Install.ps1` checks the install in one read-only run; collection runs record every run and gap; from 0.6.0 the Radar page says when a source has stopped, and so does `Test-Install.ps1`; from 0.6.1 that includes a Learn table feed that runs but reads nothing | Installation Guide, step 9 | ☐ |
| Can we leave cleanly? | Yes: an exit plan that needs nothing undone in the estate | Open Source and Support, section 6 | ☐ |
| Are the risks understood? | Twenty-two risks with controls and actions, including reading a regulatory item as legal advice (R17) | Risk Register | ☐ |

## 6. Decisions for your organisation

| Decision | Options | Decided |
|---|---|---|
| Service owner | A named person or team | |
| Connection owner | A named admin or a service account (Global Reader) | |
| Environment and region | A dedicated environment; whether data movement across regions is allowed | |
| Detail environments | Which environments' solutions and prompts are read | |
| Alert destinations and handlers | Teams chats, channels, email; which handlers are on; from 0.6.1, whether each weekly digest carries its Needs you block, which names reviewers and assignees (its "Ratings" subscription, which `Set-Handlers.ps1 -On` switches on with the digest; an upgrade from 0.6.0 leaves it as it was, so the block starts with the upgrade wherever it is on) | |
| Planner tasks (from 0.6.0) | Whether Create-Planner-Task is switched on; which plan, and whose Planner connection. Everyone who can see the plan can read the tasks | |
| Environment auditing | On or off, and how long the log is kept (the Installation Guide recommends on) | |
| Ask Change Radar | Enabled or not, and for whom | |
| Regulatory change (from 0.4.0) | Which jurisdictions' feeds are on (all ship off); who reads them; where legal questions go; the `feed_user_agent` contact (a team mailbox or web page) | |
| Retention | Periods for run logs, events, the alert log and decisions | |
| Lawful basis | As recorded in the Data Protection Screening | |
| AI capacity | Credits allocated, and who monitors them | |
| Support model | Internal support, and how upgrades are taken | |

## 7. Sign-off

| Role | Name | Decision | Conditions | Date |
|---|---|---|---|---|
| Service owner | | | | |
| Security | | | | |
| Data protection | | | | |
| Architecture | | | | |
| Change advisory board | | | | |
