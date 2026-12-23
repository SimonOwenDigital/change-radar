# 0033: Recording decisions: the decision log, roles and audit

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0033-decisions-roles-audit) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0033-decisions-roles-audit)

Date: 2026-12-07. Status: **Accepted** (Simon, 2026-12-07: "Agreed", to all four questions). Recommendation by Claude, asked for by Simon the same day ("make a recommendation"). Builds on ADR 0029 (the review dialog), 0030 (evidence of response) and 0032 (what Change Radar owns).

## Context

The outcome views (ADR 0031) let people act from the Radar page: confirm or dismiss an exposure, and override a rating. The Governance persona (ADR 0030) needs to show afterwards **who decided what, when and why**, as evidence for an audit pack. Three questions follow: where decisions are stored, who may make them, and what audit backs them up.

**What exists today:**
- **Current state only.** `crdr_exposure.status` holds the latest confirm or dismiss. `crdr_assessment` holds one override (`overrideimpact`, `overriddenby`, `overriddenon`, `overridereason`), and a new override replaces the old one. There's no history and no reason for a dismissal.
- **Roles.** Change Radar Admin (everything), Change Radar User (reads everything; sets exposure status, overrides, Watched and fingerprint review) and Change Radar Reader. Reader is the reader app's role in each detail environment, and `Test-Install` checks the app holds only that role, so it isn't a role for people.
- **Dataverse auditing** is on for `crdr_assessment` and `crdr_signal`, and off for `crdr_exposure`.

**What Dataverse auditing gives, and doesn't** (Microsoft Learn, checked 2026-12-07, recorded in `verified-facts.md`):
- It records only when auditing is on at **three levels**: environment, table and column. The environment level is an organisation setting, changed by a System Administrator or System Customizer. A solution can't switch it on.
- **Retention defaults to 30 days** (`auditretentionperiodv2`), and the logs use log storage capacity.
- It records old and new values, not **why**.
- Reading it needs the `prvReadAuditSummary` and `prvReadRecordAuditHistory` privileges. It can't be read through the TDS (SQL) endpoint, and logs can arrive with a delay.

So Dataverse auditing alone can't be the evidence: it may be off, it may have expired, and it has no reasons.

## Decision (recommended)

### 1. A decision log in Change Radar: `crdr_decision`, append-only

One row for every decision a person makes about a Change Radar record:

| Column | Holds |
|---|---|
| `name` | A readable line, for example "Dismissed: Invoice flow · GPT-4o retires" |
| `kind` | Choice: exposure confirmed, exposure dismissed, exposure reopened, rating overridden, override removed. It can grow later |
| `signal` | The change it's about (lookup, required) |
| `exposure`, `assessment` | The record decided on (lookups; one of them is filled) |
| `fromvalue`, `tovalue` | The state before and after, as text (for example New → Dismissed, High → Medium) |
| `reason` | Choice: the reason pills from the review dialog (ADR 0029 M5), for example "Not in use", "Sandbox only", "Already handled", "Owner accepts the risk", "Rating too high", "Rating too low", "Other" |
| `note` | Free text, up to 2,000 characters. Required when the reason is Other |
| `source` | Live, synthetic or fixture, copied from the exposure, so test decisions are never mixed with live evidence |

**Who and when** come from the platform's own `createdby` and `createdon`, which the caller can't set. No column of Change Radar's repeats them.

**The current state stays where it is.** `crdr_exposure.status` and the override columns keep working, so every existing reader (the page, cards, digest, Ask) is unchanged. The page writes the decision row first, then the status. If the second write fails, the page shows the error and offers a retry, and the install test reports any exposure whose latest decision disagrees with its status.

**Forms make the decided columns read-only** (exposure status, override impact and reason). People change them through the page's review dialog, so every change has a decision row. An admin can still change them through the API; Dataverse auditing (section 3) catches that.

**Scope (ADR 0032).** The log holds decisions about records Change Radar owns: exposures and ratings. Decisions about a **business solution or asset** (its owner, retiring or merging it, its review state) belong to the tenant registry and its single writer, not here. The technology radar and capability gaps (ADR 0030, 0031) aren't decided yet; they'd get their own store with the same rules, not rows in this table.

### 2. Roles

| Role | For | Decision log | Other change |
|---|---|---|---|
| **Change Radar Admin** | Whoever runs Change Radar, and the flows' connection owner | Create, read | Unchanged: settings, rules, vocabulary, feeds, subscriptions |
| **Change Radar User** | The Platform Admin persona, who triages | Create, read | Unchanged. Status and overrides now go through the page |
| **Change Radar Viewer** (new) | CoE Lead, Governance and compliance, Architect, business sponsor, FinOps | Read | None. Reads every Change Radar table |
| **Change Radar Reader** | The reader app only, in detail environments | None | Unchanged |

**Nobody gets write or delete on `crdr_decision`,** not even Admin, so the log is append-only by privilege, not by convention. Deleting a row (for example a data subject's request) is left to a System Administrator, and Dataverse auditing records that deletion.

**The Viewer role answers ADR 0030's question 5 (Simon, 7 December: yes).** It's a new role rather than Reader, because Reader is installed in other environments for the app and is checked to hold exactly that set.

### 3. Dataverse auditing as the second line

- **Turn table and column auditing on in the solution** for `crdr_decision` and `crdr_exposure.status`. `crdr_assessment` is already on.
- **Environment auditing stays the organisation's choice.** The install guide recommends turning it on, with retention at least as long as the organisation keeps audit evidence, and says what it costs in log storage. Change Radar works without it: the decision log is the evidence, and auditing shows any change made outside the page.
- **`Test-Install` reports,** for information only, whether environment auditing is on and its retention period. It reads the organisation row and changes nothing.

### 4. Evidence for an audit pack

- **In the app:** a "Decisions" view (date, kind, change, record, reason, note, by), filterable by date and kind, exported with the platform's Export to Excel. This needs no new code.
- **On the page:** the Obligations outcome lists recent decisions, with the same filters, so Governance sees the response without leaving the page.
- **It's a record, not a judgement.** The log shows that a person decided and why. Change Radar never says that a decision was right, or that anything is compliant (claim limits, ADR 0028).

### 5. Addendum, 2026-12-07: the decisions the six outcomes invite

With all six outcomes in scope (ADR 0031), two more kinds of decision join the log in 0.6, with the same rules (append-only, reason and note, who and when from the platform):
- **A resourcing choice on a capability need** (build, buy, borrow, bot or defer, tagged tactical, strategic or cultural; ADR 0031 answer 4).
- **An enablement status on a change that reaches people** (to plan, planned, done).

Both are about records Change Radar owns (a capability need from its capability map, and a signal), so they fit section 1's scope. Dispositions on assets and business solutions don't: they wait for the tenant registry (ADR 0032).

## Options considered

| Option | Why not |
|---|---|
| **Dataverse auditing only** | It may be off, keeps 30 days by default, and holds no reasons (section Context) |
| **History columns on the exposure and assessment** (last decision by, on, reason) | Keeps only the last decision, which is what today's override columns already do |
| **Notes (annotations) on each record** | Free text, no reason codes, and hard to report on |
| **A decision log in Change Radar, append-only, with auditing behind it (recommended)** | One more table, and the page writes two rows instead of one |

## Consequences

- **0.6, not 0.5.** The log, the review dialog and the read-only form columns ship together in 0.6, with tests first. The Viewer role ships earlier, in 0.5, because the new personas need to open the page before anything writes (release plan 0.5.0).
- **Personal data:** each decision row names the person who made it (`createdby`) and may hold a note about a solution. The Data Protection Screening gains a row, and the permissions guide says who can read the log.
- **Licensing:** unchanged in kind. Anyone who opens the Change Radar app, Viewer included, needs premium Power Apps use rights (`costs-and-licensing.md`). The Viewer role adds readers, and so licences; cards and the digest in Teams reach people without the app.
- **The generative page's table count:** Microsoft Learn says a generative page uses up to six Dataverse tables; the Radar page already reads more than that and works. The decision table adds one more, to be checked at build.
- **Nothing writes outside Change Radar.** The tenant stays read-only.

## Questions for Simon

Simon agreed to each suggestion on 2026-12-07: the append-only log with auditing behind it, read-only status and override on the forms, the seven reason pills (reviewed after a month of use), and the Viewer role in 0.5.0.

The questions as asked, each with its suggestion:

1. **A decision log table, append-only, with auditing as the second line?** Suggestion: yes, as above.
2. **Read-only status and override on the forms,** so every change goes through the page and is logged? Suggestion: yes.
3. **The reason pills** in section 1: right list? Suggestion: start with these seven and review after a month of use.
4. **A Viewer role in 0.5,** before the log exists? Suggestion: yes.

## Built so far (Claude's note)

Added with part 2.2 of release 0.6.0, stage 2. This section records what was built and the choices made in building it. It changes nothing above: the decision and its status are as Simon agreed them.

**Built, by section:**

- **Section 1, the decision log.** `crdr_decision` in `solutions/design/schema.json`, with the columns the section lists and the two choices `decisionkind` and `decisionreason`. The rules are in `engine/ChangeRadar.Decisions.psm1`, with their expected cases written first in `tests/decisions/decisions.json`; the Radar page carries a copy, checked against the same cases. The page's review dialog writes the decision row first, then the status or the override. The exposure and assessment forms show status and the override read-only (`setup/dev/Deploy-AppToDev.ps1`).
- **Section 2, roles.** `solutions/design/roles.json`: User creates decisions; Admin creates and reads them; no role holds write or delete on the table. `setup/Test-Install.ps1` fails if a Change Radar role can change or delete a decision. The Reader role has no access to the log, as section 2's table says: `setup/New-ReaderIdentity.ps1` leaves `crdr_decision` out of the tables it grants read on, and `Test-Install.ps1` fails if the Reader role can read it.
- **Section 3, auditing.** The design flags `crdr_decision` and `crdr_exposure.status` to be audited, and `setup/dev/Deploy-SchemaToDev.ps1` applies the flags. `docs/install.md` recommends environment auditing. `Test-Install.ps1` reports whether it is on and its retention, and warns if the table or column isn't set to be audited.
- **Section 4, evidence.** A "Decisions" view, newest first, and a menu entry, in `Deploy-AppToDev.ps1`. The Obligations view's "Evidence of response" lists the log.
- **The install test's report** of exposures whose latest decision disagrees with their status: `Get-DecisionMismatches`, used by `Test-Install.ps1` (a warning, with the first five).

**Not built here:** the two kinds in section 5's addendum (resourcing and enablement decisions). Nothing in stage 2's parts asks for them yet.

**Proposed (not Simon's).** Each is proposed; agreed if Simon merges #122.

1. **One decision for the whole change.** Confirm records one "confirmed" row for each New exposure of the change in the estate shown; Dismiss records one "dismissed" row for each New or Confirmed exposure. The dialog doesn't pick single exposures.
2. **Decision row names:** "Confirmed: Invoice triage · the change's title", cut to 400 characters; a rating change or an assignment names only the change. `fromvalue` and `tovalue` hold labels ("New", "Confirmed", "High", "Lee Okafor, due 15 January 2027").
3. **Write order, and retry.** For each exposure the page writes its decision row, then its status, before moving to the next, so a failure leaves at most one decision without its state. The dialog then says what was and wasn't saved and offers "Try again", which carries on from that point and never writes a decision twice.
4. **After a decision the item stays on screen** with its result until the page is refreshed, as the mock-up shows for a dismissal. After a rating change the page reloads, because the rating moves the item on every view.
5. **Buttons beyond the mock-up,** so that read-only form columns take no ability away: "Review again" on a change that is already confirmed (the same dialog, so it can still be dismissed or its rating changed); "Go back to the worked-out rating" in the dialog when a rating has been changed (it records "override removed"); and "Reopen" beside a dismissal in Evidence of response (it records "exposure reopened" and puts the exposure back to New, after reading its status again).
6. **Who sees the buttons.** They show for Change Radar User, Change Radar Admin and System Administrator, read from the app's own list of the person's roles; a Viewer sees none. If the roles can't be read, the buttons show, and Dataverse still refuses the write, which the dialog explains.
7. **The override reason** written to the assessment is the reason's label, then the note ("Rating too high: only a pilot uses it"), so the existing column and the override flow keep working.
8. **Reading the log.** The page reads the whole log for the estate shown and lists the newest 200 in Evidence of response, with filters for kind and for the last 30, 90 or 365 days. The Decisions view in the app lists them all.
9. **Auditing other columns of `crdr_exposure`.** Only `status` is flagged, so the deploy script sets the exposure table's other Change Radar columns not audited. Otherwise the nightly match would fill the audit log.
10. **`crdr_decision.signal` is a referential lookup,** so a decision row outlives a deleted change with its name intact, but loses the link.
11. **The append-only exception in `roles.json`** is written as `"except": { "write": ["decision"], "delete": ["decision"] }` on the Admin role, read by `setup/dev/Deploy-RolesToDev.ps1`.
12. **Going back to the worked-out rating needs a reason too,** from the same list as a rating change, so the log says why the override was taken off.
13. **In the app's Decisions view the kind "rating overridden" is labelled "Rating changed",** the page's wording.

**Known limits of "Try again".** It carries on with the steps as they were when the save failed, so an edit made in the dialog after a partial failure (other than choosing a different kind of decision) is not applied. And if a decision row is saved but the page gets no answer (a time-out), the dialog reports it as not saved, and trying again writes that decision a second time. Neither is tested.

**Run in the dev environment (22 December 2026).** The schema, the audit step, the roles, the flows and the app (the Decisions view and the read-only forms) were deployed there. `setup/Test-Install.ps1` then gave 68 pass, 0 warn, 0 fail, including "decision log is append-only", "tables set to be audited" and the reader's "no access to the decision log". That last check was seen to fail first: the first deploy had given the Reader role read on the log, against section 2; the review caught it, and the privilege was taken off again.

**Not proven yet.** When this was written the page hadn't been uploaded or loaded: it can't be type-checked on the build machine, its pure functions pass their cases, and the rest was checked for syntax only. Stage 3 of 0.6.0 (23 December 2026) uploaded it to pp-lab, and the browser check of the Overview numbers passed; that check doesn't open the review dialog or write a decision. The User role also holds Append on the decision log and Append To on the signal, exposure and assessment tables (`solutions/design/roles.json`, #122): a row with lookups can't be created without them, and section 2 doesn't name them. Proposed (not Simon's): that they stay. Still to prove in the dev environment: the page's reads and writes of `crdr_decision`; the read-only forms and the Decisions view as a person sees them; whether the page's table count still works with one more table (Consequences, above); and `setup/dev/Test-UserRole.ps1`, which refuses to run as a System Administrator and so needs someone who holds only Change Radar User.
