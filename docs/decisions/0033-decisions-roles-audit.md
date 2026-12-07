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
