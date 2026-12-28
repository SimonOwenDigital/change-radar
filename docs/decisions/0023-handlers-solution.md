# 0023: The handlers' own solution

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0023-handlers-solution) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0023-handlers-solution)

Date: 2026-11-24. Status: **Accepted** (Simon, 2026-11-24: all four design choices below). **Built and proved 2026-11-24** (install test run 2, parts A and B; done-when met). Item 2 of ADR 0022's product work.

## Context

Spec §7 and §13.2 put the alert handlers in their own solution, `ChangeRadarHandlers`, all disabled by default, so installers choose the ones they want and can add their own without touching the core. Today the four handlers live in `ChangeRadarCore`, and `ChangeRadarHandlers` exists in pp-lab but is empty (version 0.1.0.0).

Facts checked in the repo (2026-11-24):

- **The split is already clean in the design.** The dispatcher doesn't call handlers as child flows: it writes one queued `crdr_handlerrun` per matching enabled subscription. Notify-Teams and Notify-Email trigger on new handler runs whose name starts with their own name; Digest-Weekly and Digest-Email run on a schedule and collect their queued runs. So Core never depends on a handler.
- **Only the four handlers use Teams or Outlook.** Every other flow uses Dataverse (and the estate flow, Power Platform for Admins V2).
- `seed/subscriptions.csv`: 7 subscriptions each for Notify-Teams and Digest-Weekly (enabled), Notify-Email and Digest-Email (disabled).

## Decision

1. **What moves.** Notify-Teams, Digest-Weekly, Notify-Email and Digest-Email, and the `crdr_teams` and `crdr_outlook` connection references, move to `ChangeRadarHandlers`. Core keeps event raising, the dispatcher, and the tables for subscriptions, handler runs and alert logs. Handlers depends on Core; Core never depends on Handlers. Core installed alone gives the Radar, the app and Ask, with no alerts.
2. **All handlers arrive switched off** (Simon: "All off"). Nothing posts until the admin turns handlers on, after setting destinations. The install guide gets a "turn on alerts" step.
3. **One script switches a handler on or off** (Simon: "One script does both"). `setup/Set-Handlers.ps1 -On <names>` / `-Off <names>` switches each handler's flow and its subscriptions together; plans by default. Subscriptions are seeded disabled, so no runs are queued for a handler nobody runs. `Test-Install.ps1` warns about runs queued more than a day for a handler that's off.
4. **A template for your own handler** (Simon: "Template flow + guide"). `ChangeRadarHandlers` ships a "Handler template" flow, switched off: it triggers on its own queued runs, reads the event, and marks the run Succeeded or Failed with a detail, which is the contract every handler keeps. `extend.md` gets a "write your own handler" section: the writes-outside rule (CLAUDE.md, spec §7), idempotency against the event id, logging to the handler run, and adding a subscription.
5. **Handlers reuse Core's Dataverse connection reference** (Simon: "Reuse Core's"): one Dataverse connection per install.

## Consequences

- **Simpler core install.** Core needs only the Dataverse and Power Platform for Admins V2 connections, and its data policy group shrinks to Dataverse, HTTP with Microsoft Entra ID, HTTP, Power Platform for Admins V2 and AI Builder. Teams and Office 365 Outlook are needed only with the handlers.
- **Existing installs move by upgrade order** (proved in install test run 2, part A): import `ChangeRadarHandlers` first, so the flows are in two solutions with the same ids, then upgrade `ChangeRadarCore` to a version without them; the flows stay because Handlers still holds them. The flows' on or off state survives (an import over existing flows keeps their state; shipping off applies to new installs), as do their ids and run history. Core's upgrade needs `--stage-and-upgrade`: a plain import never removes components.
- **Releases build three solutions** (`New-Release.ps1`), installed in the order Core, Handlers, Ask.
- **Subscriptions change meaning slightly:** enabled now also means "this handler is on". The seed ships them disabled; `Set-Handlers.ps1` enables them.
- pp-lab is unmanaged: the flows are added to `ChangeRadarHandlers` and removed from `ChangeRadarCore` there, and both are exported.

## Build plan

1. Tests first: `Set-Handlers` plan cases (on, off, unknown name, already on, a handler whose flow isn't installed) and the template's contract.
2. Generator: tag the four handler flows and the template with their solution; the template flow.
3. pp-lab: create the template; move the four flows and two connection references to `ChangeRadarHandlers`; export both solutions (the export checks extended: every flow in either solution matches the generator; Core contains no Teams or Outlook reference).
4. `setup/Set-Handlers.ps1`; `seed/subscriptions.csv` all disabled; `Test-Install.ps1` checks for handlers.
5. `New-Release.ps1` builds three; `deploymentSettings.template.json` split per solution.
6. Docs: `install.md` (connections per solution, "turn on alerts" step), `requirements.md` (data policy), `architecture.md`, `configure.md`, `extend.md`.
7. **Install test run 2** in the test environment: upgrade (Handlers first, then Core) with flows and history intact, and a fresh install of Core alone, then Handlers, in a new Developer environment.

## Done when

- `ChangeRadarCore` holds no handler flow and no Teams or Outlook connection reference; `ChangeRadarHandlers` holds the four handlers and the template, all off when imported.
- In the test environment, the upgrade keeps the handler flows, their run history and the existing handler runs, and `Set-Handlers.ps1 -On Notify-Teams,Digest-Weekly` brings cards back (a test incident card arrives).
- A fresh install of Core alone passes `Test-Install.ps1` with alerts reported as not installed; adding Handlers and switching them on passes it fully.
- Release 0.3.0 contains three solutions, checked and checksummed.

## Addendum, 24 December 2026: a second Dataverse connection reference, for registry calls only (ADR 0046)

Claude's note, added in #152. Nothing here is built: an install today has one Dataverse connection, as decision 5 says, and no sentence above is reworded.

ADR 0046 (publishing assets and proposed links to the tenant registry of ADR 0032) is agreed as a design. Simon merged its pull request 148 on 24 December 2026 ("merge 148"), and its merge line said "Merging agrees to no build, no permission, no write to any registry and no release. It agrees to these choices as a design". It is held back from the public repository, because it names designs that aren't public, so this addendum says what it changes here.

- **Decision 5 gets one exception when that design is built.** "One Dataverse connection per install" becomes two connection references: Core's, which the handlers still reuse, and a second, `crdr_registry`, in `ChangeRadarCore`, used only for calls to the registry (ADR 0046, item 5). The publish step and ADR 0045's read of the registry use it. Removing that one connection stops every registry call.
- **Simon's words for it** (recorded on pull request 148). Asked "As whom should Change Radar write to the registry: (A) a connection of its own, which can be limited to the registry's roles for Change Radar, at the cost of one more connection at install and a change to ADR 0023's "one Dataverse connection per install"; or (B) the flows' existing Dataverse connection? I recommend A.", he answered "So my chosen option is A : first confirmed link and own connection, as recommended". The reference's name, its place in the core solution and the read using it too are details the merge line named, which he agreed as a design by merging it.
- **Why:** where the registry shares Change Radar's environment, the owner of the flows' existing connection holds System Administrator, so no registry role would limit what it could write (ADR 0046, item 5).
- **Two points about this ADR are left to that build** (ADR 0046, item 7; its merge line named both). The publish step is a scheduled flow in `ChangeRadarHandlers`, shipped switched off, that no event starts.
  - `setup/Set-Handlers.ps1` (decision 3) learns that a handler writes outside Change Radar from its subscription, and this flow has none.
  - Whether each run is recorded as a handler run (decision 4, "the contract every handler keeps") or as a row of another kind; a handler run is preferred.
- **Not settled by ADR 0046:** whether an install that names no registry must still make the second connection. That is for the build.

**Proposed (not Simon's).** Each is "Proposed; agreed if Simon merges #152", which agrees to no build and no release:

1. The wording and place of this addendum. The status line is untouched.
2. Naming the two points left to the build here, and the unsettled point about an install with no registry.
