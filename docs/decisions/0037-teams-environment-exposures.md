# 0037: Exposures for Dataverse for Teams environments

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0037-teams-environment-exposures) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0037-teams-environment-exposures)

Date: 2026-12-10. Status: **Accepted** (Simon, 10 December 2026: "add Dataverse for Teams environments too").

## Context

The Learn deprecations page (ADR 0035) also deprecates Microsoft Dataverse for Teams environments:

- creation ended on 15 November 2026;
- environments that aren't upgraded to Dataverse are marked as suspended from 15 September 2027 (a warning state: everything keeps working);
- they're deleted from 30 October 2027, with their apps, flows, agents and data.

An environment upgraded to Dataverse isn't affected, and neither are apps, flows and agents in Dataverse environments that are only added to Teams. Change Radar collects this as signal `PP-CHANGES-deprecation-of-microsoft-dataverse-for-teams-environments`, keyed to 30 October 2027.

Checked on 2026-12-10: Microsoft doesn't document the literal `environmentType` the inventory returns for these environments.

- The inventory schema reference describes the types as "Production, Default, Sandbox, Trial, Developer, or Dataverse for Teams".
- The admin centre shows the Type "Microsoft Teams".
- The admin API's `environmentSku` value is `Teams`. This one is an assumption, not checked on Learn.

The value couldn't be observed on a live environment.

## Decision

1. **New asset capability `teams_environment`.** An asset gets it when its environment's `environmentType` is exactly one of `Teams`, `Dataverse for Teams` or `Microsoft Teams`. Any other spelling, including a different case, adds nothing. It's a match on known values, never a guess.
2. **ADR 0036's rule becomes a list.** `seed/asset-signatures.json` `environmentCapabilities` holds both entries: capability, environment types and an optional `isManaged`. The engine and the estate flow read the list the same way, and the flow now matches types exactly (`intersection`), as the engine does. The unmanaged developer environment facet and its evidence are unchanged.
3. **The signal matches it through a manual fingerprint** (`seed/manual-fingerprints.csv`, group M1). The match flow is unchanged.
4. **The entry is marked `placeholder`** until a live Teams environment confirms the spelling. Then the list is cut to the verified value.

## Consequences

- **Tests:** `tests/cases/pp-changes-teams-environments.json`, written before the rule. Four positives: an app, a flow and an agent across the three spellings. Four near misses: an environment upgraded to Dataverse, which is now Production; an agent in a Dataverse environment published to Teams; an unknown spelling; an unmanaged developer environment. Matching tests pass 69 of 69, and all 16 engine suites pass.
- **pp-lab, 10 December 2026:** the estate flow was redeployed and run, and estate and exposure parity hold; the solution export checks pass. The rule hasn't been seen to match a live Teams environment, and the synthetic estate has none. The unmanaged developer environment facets are unchanged.
- **Risk:** if the inventory uses a fourth spelling, assets in Teams environments get neither this facet nor an `environment_type` facet. They'd show as "unknown" environment type in the rating's environment split, which is the visible clue. Checking the spelling against a tenant that has a Teams environment is the open step.
- **AI prompts** get this capability too since 15 December 2026, from the Dataverse detail flow (ADR 0036, addendum).
- `environment_type` still has no Teams value. Adding one needs a new choice value in the Dataverse schema, and no rule needs it yet.
