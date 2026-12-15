# 0036: Exposures for unmanaged developer environments

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0036-unmanaged-developer-environment-exposures) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0036-unmanaged-developer-environment-exposures)

Date: 2026-12-10. Status: **Accepted** (Simon, 10 December 2026: "I like the 'possible next step' too! Let's do it!").

## Context

ADR 0035 added the Learn deprecations page as a source, so the deprecation of unmanaged developer environments is a signal: marked as suspended from 15 December 2026 (a warning state: everything keeps working), deleted from 15 January 2027. The signal said what changes, but not which of the estate's apps, flows and agents are affected.

Checked on Microsoft Learn on 2026-12-10 (`verified-facts.md`):

- Every environment row in the inventory carries `properties.environmentType` and `properties.isManaged` (a boolean, generally available).
- Developer environments that are managed environments aren't affected. To keep an unmanaged one, an admin enables Managed Environments on it. Microsoft asked for that before 15 December 2026, but a suspended environment can still be converted until it's deleted (checked 15 December 2026).

Change Radar already reads the environment rows to give each asset its `environment_type` facet. Environments aren't assets themselves.

## Decision

1. **New asset capability `unmanaged_developer_environment`.** An asset gets it when its environment's `environmentType` is `Developer` and `isManaged` is `false`.
   - Only an explicit `false` counts. A missing value is unknown, so it adds nothing, never a guess.
   - The environment types live in `seed/asset-signatures.json` (`environmentCapabilities`, since ADR 0037 a list). The engine (`Get-AssetFingerprints`) and the estate flow add the facet the same way, with the same evidence.
   - The estate flow's environment join now projects `isManaged` too.
2. **The signal matches it through a manual fingerprint** (`seed/manual-fingerprints.csv`, group M1, the ADR 0009 omission path). The match flow is unchanged: it's an ordinary capability join (R-CAPABILITY).
3. **The exposure is the asset, not the environment.** The things lost at deletion are the apps, flows, agents and their data, so those are what the owners and the rating need to see. Each exposure's evidence names the environment.

## Consequences

- **Tests:** `tests/cases/pp-changes-unmanaged-developer-environments.json`, written before the rule. Three positives (a canvas app, a cloud flow and an agent in an unmanaged developer environment) and five near misses: managed developer, developer with `isManaged` not reported, unmanaged sandbox, unmanaged default, managed production. Matching tests pass 61 of 61.
- **pp-lab, 10 December 2026:** the estate flow was redeployed and run, and estate parity holds. The match flow then raised the expected live exposures, and 158 synthetic ones. Exposure parity holds for every signal, and the solution export checks pass (20 of 20 flows match the generator).
- **Synthetic estate:** 158 exposures across the nine unmanaged "Dev - Maker" environments (`samples/synthetic/mid-size-enterprise/exposures`).
- **An empty unmanaged developer environment raises nothing**, because it has no assets. Nothing in it would be lost.
- **The other phase dates still aren't separate signals** (ADR 0035). The exposure is keyed to the signal's date, deletion on 15 January 2027.
- **Dataverse for Teams environments:** the same page deprecates them. Added by ADR 0037.

## Addendum, 15 December 2026: AI prompts too

Install test Run 6 found that AI prompts in an unmanaged developer environment had no exposure. They're deleted with the environment like everything else in it, and the engine already expected them. The inventory doesn't list prompts, so the Dataverse detail flow writes them, and it didn't add the capability.

The detail flow now asks the inventory for its environment's type and managed state, and gives each prompt the same environment capabilities as the estate flow gives the apps, flows and agents. Both flows build the rule from the same code in the generator. If the inventory answers but doesn't report the environment, the prompt gets no capability, and loses one it had, as happens to other assets in the estate flow. If the call fails, the run is recorded as failed, no capability is removed, and that environment's prompts, callers and solutions wait for the next run.

- **The detail flow now uses the Power Platform for Admins V2 connection as well as Dataverse.** It's the connection reference Core already has, with the same read-only query, so an upgrade needs nothing new.
- **Tests:** two prompts added to the cases above (unmanaged developer, managed developer) and one to ADR 0037's. `tests/flows/flows.json` checks that the detail flow covers every capability in the seed.
