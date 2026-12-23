# 0032: Change Radar and the tenant registry: what it owns, publishes and reads

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0032-tenant-registry-boundary) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0032-tenant-registry-boundary)

Date: 2026-12-01. Status: **Accepted** (Simon, 2026-12-01: "accept the ADR 0032 suggestions"; see [Decisions](#decisions-simon-2026-12-01)). Draft by Claude. Nothing here is scheduled to build: it waits for a registry host (decision 5).

## Context

Empower Your World is building a family of products around one **tenant registry**. The registry is a thin shared record of a tenant's business solutions: who owns each one, the assets each runs on, and the decisions people made about them. Each fact in it has exactly one writer. Its contract is public: [EmpowerYourWorld/eyw-tenant-registry-contract](https://github.com/EmpowerYourWorld/eyw-tenant-registry-contract), Apache 2.0. This ADR is written against version **0.1.0**, a draft, tagged [`v0.1.0`](https://github.com/EmpowerYourWorld/eyw-tenant-registry-contract/tree/v0.1.0). Its schema is `https://raw.githubusercontent.com/EmpowerYourWorld/eyw-tenant-registry-contract/v0.1.0/tenant-registry.schema.json`. Where the registry is hosted hasn't been decided.

Change Radar already holds much of what the registry needs: the estate inventory (`crdr_asset`, ADR 0008) and Power Platform solution membership (`crdr_solution`, `crdr_solutionmember`, ADR 0020). The family has decided that Change Radar is the registry's **first source and first consumer, not its owner**:
- Change Radar keeps working exactly as it does today when there's no registry.
- It depends only on the public contract.

Until this boundary is set, Change Radar has paused any change that would deepen its estate and solution tables.

Two meanings of "solution" have to stay apart:
- **A Power Platform solution** is a packaging unit. One component can be in several, and everything is in Default.
- **A business solution** is what someone owns, funds and is accountable for. It's the registry's Solution.

Change Radar knows only the first.

## Decision

### 1. What Change Radar owns, and keeps to itself

Signals, fingerprints (signal and asset), exposures, assessments and ratings, events, handler runs, watch topics, settings and the regulatory items. None of these go into the registry. When a registry is present, they **refer** to a registry asset or solution by its ID.

Change Radar's estate tables stay as its **local copy**: `crdr_asset`, `crdr_assetfingerprint`, `crdr_solution` and `crdr_solutionmember`. Matching, ratings and the Radar page keep reading them, with or without a registry.

### 2. What Change Radar publishes, when a registry is present

| Change Radar | Registry (contract 0.1.0) | Rule |
|---|---|---|
| A `crdr_asset` row | **Asset**, `recorded.method = discovered`, `recorded.by = change-radar` | Published for every asset Change Radar discovers. Change Radar is that record's only writer. |
| `crdr_sourceid` | `recorded.sourceKey` | How Change Radar matches its row to the registry record (section 4). |
| `crdr_resourcetype` | `resourceType`, and `kind` | Canvas and model-driven apps are `app`; flows are `flow`; Copilot Studio agents are `agent`; AI Builder prompts are `prompt`. |
| `crdr_environmentid` | `environmentId` | |
| `crdr_source` (live, synthetic, fixture) | `dataSet` | The same three values. Demo and test assets are published only to a registry that allows them, labelled, and never linked to live data. |
| `crdr_lastseen`, created on | `lastSeen`, `firstSeen` | Assets age out and are never deleted, in both. From 0.6, see the addendum of 2026-12-16. (Since 0.5.1 the estate flow removes rows of inventory types that were never assets, such as environment group rules.) |
| A `crdr_solutionmember` row | A **proposed asset link**, `basis = platform_solution_membership`, `evidence` = the solution's unique name | A proposal, never a fact. The business solution's owner confirms or rejects it. Default, Active, the Common Data Services Default Solution and Microsoft's own solutions never produce a proposal. |

**Never published:**
- `crdr_ownerobjectid`: it's the component's **maker**, not the person accountable for the business solution. At most it's a hint.
- `crdr_criticality`: business criticality is a sizing input, owned by the risk sizer.
- Anything from section 1.

### 3. What Change Radar reads, when a registry is present

| From the registry | What Change Radar does with it |
|---|---|
| **Solutions** (name, status, route, size, review state) | The Solution filter and By solution can group by business solution as well as Power Platform solution. Retired solutions are labelled. |
| **Owners** (Entra object IDs) | The owner of a business solution: ADR 0021 question 1 (section 6). Change Radar resolves names through Microsoft Entra under its own permissions, and stores none. |
| **Confirmed asset links** | Which assets belong to which business solution. Proposed and rejected links are never shown as fact. |
| **Review state** | Shown beside a solution. Change Radar can **propose** a re-check when a change touches a solution, but a person decides, and pausing a solution stays with the Platform Admin. |

### 4. Asset identity: one asset per resource (checked)

The contract wants one registry asset per deployed resource, and that's what Change Radar already has.

**How the source id is built:**
- The live collector writes `environment id | resource id |`, and leaves the trailing solution slot empty.
- The estate file adapter adds a `source/organisation` prefix for demo and test estates.
- Power Platform solution membership is held separately, in `crdr_solutionmember`.

**What pp-lab showed (1 December 2026, read-only):**
- 1,038 assets: 125 live, 912 synthetic and 1 fixture.
- The solution slot is empty in every one, and no resource appears as more than one asset.
- 19 synthetic assets are in two Power Platform solutions each: each is one asset with two member rows.

So no identity fix is needed. The empty solution slot is a leftover from the original design and can stay.

### 5. Holding registry IDs, and working without a registry

**Options for the asset ID:**
- **A. A registry asset ID column** on `crdr_asset`, filled when Change Radar publishes or matches.
- **B. Use `crdr_assetid` as the registry asset ID.** The contract says the writer that creates a record creates its UUID, and for a discovered Power Platform asset that writer is Change Radar. No new column is needed. Another installation, or a hand entry made first, would be matched by `sourceKey`, falling back to A for those rows.
- **C. A separate mapping table** (Change Radar ID, registry ID, kind).

**Suggestion: B**, with A only if matching ever finds a registry record created by someone else.

**For solutions,** Change Radar reads them and stores no copy. If a cache is needed for speed, it's one table with the registry ID as its key and nothing Change Radar writes back.

**Without a registry:** a setting names the registry, and an empty setting means none. Everything in sections 2 and 3 is then skipped, and Change Radar behaves exactly as in 0.4.1. The connector or API it uses waits for the hosting decision.

### 6. Bringing ADR 0021 (solution owners) in line

- **Question 1, who owns a solution:** the owner comes from the registry when one is present, and the registry's own writer records it. When there's no registry, ADR 0021's option A (a mapping kept in Change Radar) is the fallback. Option B (the most common maker) stays a hint only. Option C (the SG Sizer) now reaches Change Radar through the registry, not directly.
- **Question 6, risk tier from the sizer:** the size comes from the registry, where the risk sizer writes it. Whether it changes the rating or stays information only is still open.
- **Questions 2 to 5** (what owners see, what they do, where their alerts go, licensing) stay open, as in ADR 0021.

## Options considered

| Option | Why not |
|---|---|
| **Change Radar owns the registry,** and other products read its tables | Makes a public product the owner of other products' data, and ties every engine to Change Radar's release cycle. The family rejected it. |
| **Change Radar ignores the registry** | Two copies of the estate drift apart, and solution owners would be recorded twice. |
| **Change Radar replaces its tables with the registry** | It would stop working without a registry, and matching would depend on a remote service. |
| **Publish and read through the public contract, keep the local copy (proposed)** | Needs a setting, a matching step, and later a connector, which is more to build. |

## Consequences

- **The pause continues** on deepening `crdr_solution` and `crdr_solutionmember` until Simon accepts this ADR and a registry host exists. Then the work is: a setting, a publish step after the estate run, a read step, and the Radar page's business-solution grouping. That's one release, with tests first, as usual.
- **No change in 0.4.1,** and none until it's built.
- **Public documents** refer to the public contract only, by version.
- **Personal data:** owners arrive as Entra object IDs. The Data Protection Screening gains a row when this is built.
- **Licensing:** reading the registry adds no new readers to Change Radar. ADR 0021 question 5 is unchanged.
- **Re-check proposals** add an output Change Radar doesn't have today. Like a handler that writes outside Change Radar, it ships switched off, and its documentation says what it writes, where and as whom.

## Questions for Simon

Each has a suggestion.

1. **The boundary in sections 1 to 3.** Suggestion: accept as written.
2. **Registry asset IDs (section 5).** Suggestion: option B (reuse `crdr_assetid`), with option A as the fallback.
3. **ADR 0021 alignment (section 6).** Suggestion: accept, and add an addendum to ADR 0021 that points here.
4. **Re-check proposals.** Should Change Radar propose re-checks at all, or only show review state? Suggestion: show review state first, and add proposals once the risk sizer can receive them.
5. **When to build.** Suggestion: not before a registry host exists. Until then this ADR is the agreement, and the contract can change without breaking Change Radar.

## Decisions (Simon, 2026-12-01)

Simon accepted the suggestion on each question:

1. **The boundary in sections 1 to 3: accepted** as written.
2. **Registry asset IDs: option B.** A discovered Power Platform asset's registry ID is its `crdr_assetid`, because Change Radar creates that record. Option A, a registry ID column, is the fallback for any asset someone else created in the registry first, matched by `sourceKey`.
3. **ADR 0021 alignment: accepted.** The ADR 0021 addendum now records it as decided.
4. **Re-check proposals: not yet.** Change Radar shows a solution's review state first. It proposes re-checks only once the risk sizer can receive them, and then the proposal ships switched off, like a handler that writes outside Change Radar.
5. **When to build: not before a registry host exists.** Until then this ADR is the agreement, and the pause on deepening `crdr_solution` and `crdr_solutionmember` continues.

## Addendum, 2026-12-16: where `lastSeen` comes from (ADR 0040)

Simon accepted ADR 0040 on 16 December 2026; its details are Claude's design. Once it's built, section 2's `lastSeen` is the start of the last complete run for an item that's there, and `crdr_lastseen` for one that's gone. Prompts, and demo or fixture estates loaded by script, still use `crdr_lastseen`.
