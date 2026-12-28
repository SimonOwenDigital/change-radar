# Local matching engine

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=engine-readme) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=engine-readme)

A PowerShell 7 reference implementation of spec §5: deterministic matching of signal fingerprints against asset fingerprints, with evidence. Runs locally on files only, with no tenant access and no network. It's the executable specification for the matching that phase 3 will build in flows and Dataverse. It isn't shipped in the solution.

| File | Purpose |
|---|---|
| `ChangeRadar.Matching.psm1` | Loads seed data, fingerprints assets, validates signal fingerprints, finds exposures |
| `Invoke-MatchingTests.ps1` | Runs `tests/cases/*.json`, reports pass/fail per case, exit code 1 on any failure |
| `Invoke-Matching.ps1` | Matches signals against an estate file; writes `exposures.json` and a Markdown summary |
| `ChangeRadar.Watch.psm1`, `Invoke-WatchTests.ps1` | The watch list (ADR 0015): which signals a topic matches, the watch events a signal version raises, and the words a watch.updated card uses. Cases: `tests/watch/watch.json` |
| `ChangeRadar.Solutions.psm1`, `Invoke-SolutionTests.ps1` | See the estate by solution (ADR 0020): an asset's object id, which solutions count, membership, grouping and the per-solution summary. Cases: `tests/solutions/solutions.json` |
| `ChangeRadar.Estate.psm1`, `Invoke-EstateTests.ps1` | The estate at scale (ADR 0040): what one night saves, marks as gone and leaves for later, whether the run was complete, and an exposure's status when its asset goes or comes back. Cases: `tests/estate/estate.json` |
| `ChangeRadar.Sources.psm1`, `Invoke-SourceTests.ps1`, `SourceCaseTimeline.ps1` | Say when a source stops (ADR 0039): which sources are expected to run, whether a collection run was a good one, what one check leaves in `crdr_sourcestatus`, when `collection.stopped` is raised and what it carries, and the line the Radar page shows above "Needs you". `Test-ReadNothing` says whether a stopped source's latest run succeeded but read no row in scope (ADR 0044; 0.6.1), from its stored latest error. Cases: `tests/sources/sources.json` |
| `Invoke-SourceFlowTests.ps1` | Runs the generated Check sources flow in memory (`FlowRunner.cs`) on the same cases, and compares its rows and events with the engine's after every check; and runs the flow's own expression for a latest run that read nothing on the `readNothing` cases (ADR 0044) |
| `Invoke-DateTests.ps1` | The date a notice gives only in its text (ADR 0041): the rule (`Get-TextDate` in `ChangeRadar.Text.psm1`), where a notice is placed (`Get-PlacementDate` in `ChangeRadar.Radar.psm1`) and the line that shows both dates. Cases: `tests/dates/text-dates.json` |
| `Invoke-DateFlowTests.ps1` | Runs the generated Readable summary and Recompute horizons flows in memory on the same date cases and on the readable text cases |
| `Invoke-CardFlowTests.ps1` | Works out, from the generated Notify-Teams and Notify-Email flows' own expressions, the stopped-sources cards and the cards that show a date from a notice's text; and checks that Notify-Email holds the same three card steps as Notify-Teams (`email-same-*`), since the card's fields are worked out from Notify-Teams. Cases: `tests/events/card.json` (`card-src-*`, `card-td-*`) and `tests/events/destinations.json` (`mail-src-*`, `mail-td-*`) |
| `Invoke-FeedFlowTests.ps1` | Runs the generated Learn tables flow in memory (`FlowRunner.cs`) on every `learnpage_tables` case of `tests/feeds/cases.json`, with the case's page served to its Http step, and compares the signals it would write, its gaps, the feed's marker and stored in-scope count, and the run's name with the case and with `Invoke-FeedAdapter` (ADR 0044: a missing column, a drop to nothing, a repeated model, a heading's date for each table, a heading with no date, and a held row whose date the page now gives differently). A case can say where the flow is expected to differ (`flow`), such as a date cell that isn't a date, which fails the flow's run. It also checks that a feed of another kind and a switched-off feed are left untouched. `-FlowPath` runs another copy |
| `Invoke-DigestFlowTests.ps1` | Runs the generated Digest-Weekly and Digest-Email flows end to end in memory (`FlowRunner.cs`) and compares the digest's text with the cases: each line of the Needs you block, or that the change is not listed (`dline-*`, also compared with `Get-DigestNeeds` and `Format-DigestNeedsBlock`), whole digests with their order, and with the block's switch off and on (`digest-all-*`; the switch is the digest's own subscription to ratings, `Test-DigestNeedsOn`), what each included handler run's detail would say (`*-detail`, worked out from `Mark_included`'s own expression, since no destination is set), and the flows' shape (`shape-*`: live rows only, newest decision first, no loop, ten lines shown, the digest still sent when a read fails, nothing written but the handler runs). Cases: `tests/events/digest-lines.json` and the `digestLine` cases of `tests/events/labels.json`. `-FlowsDir` runs it against another folder of flows |
| `FlowRunner.cs`, `Invoke-EstateFlowTests.ps1` | Runs the generated estate flow in memory, against made-up tables and a made-up inventory, on the same nights and on connector failures. It covers only the functions, actions and connector calls that flow uses, and stops on any other. It runs every loop one item at a time, so it can't show how long a run takes, or whether Microsoft's connectors accept the design: that takes a run in the development environment |
| `Invoke-LoadTestFlowTests.ps1` | Runs the load test's copy of the estate flow (`setup/dev/load-test/`) and the real one in memory on the same made-up items: they must leave the same rows and counts, and the copy must touch no other row. `-FlowPath` runs another copy, such as one broken on purpose |
| `Invoke-FlowTests.ps1` | Checks the generated flow designs themselves: start times of the nightly chain, inventory types left out, environment capabilities given to prompts, no inner loop set to run side by side (Microsoft ignores that), and no step that reads a step which doesn't run before it (`order-reads`). No module. Cases: `tests/flows/flows.json` |
| `ChangeRadar.Config.psm1`, `Invoke-ConfigTests.ps1` | Configuration switches shared by flows and the Radar page: `demo_data` (ADR 0022); `Get-AssessmentStep`, the `assessment_max_per_run` prompt/defer/rescore rule; `Get-EffectiveCap`, the first-weeks catch-up; `Get-FeedStateSteps`, what `Import-Feeds.ps1 -AcceptEmptyPage` and `-ClearTableMarkers` would change (ADR 0044). Cases: `tests/config/config.json` |
| `ChangeRadar.Credits.psm1`, `Invoke-CreditTests.ps1` | `Get-CreditForecast`: the credit estimate in `docs/requirements.md` 3.1, used by `setup/Get-CreditEstimate.ps1`. Cases: `tests/credits/credits.json` (the doc's worked examples) |

## Data it reads (all in `seed/`)

- `vocabulary.csv`: the allowed facet values. Signal facets outside it are **rejected**.
- `rules.csv`: facet joins (`signal_facet` → `asset_facet`, `condition`, `role`). Same shape as the proposed `rule` table.
- `config.csv`: `fingerprint_confidence_threshold` (below it, facets go to the **review** queue).
- `asset-signatures.json`: how estate fields become asset facets (type → product, SKU → environment type, the T5 scheduled-prompt placeholder, and so on).

## Matching semantics

1. Signal fingerprint rows are validated: out-of-vocabulary → rejected; low confidence → review; the rest are accepted.
2. Accepted rows are grouped by `group`. Groups are alternatives (OR).
3. Within a group, every facet must be satisfied by the asset (AND); any value within a facet will do (OR).
4. Rules with `role = scope` (product, resource type, environment type, harness) narrow matches but never create one alone. A group needs at least one `trigger` facet (connector, capability, auth mode) to expose assets.
5. `role = setting` rules check `tenantSettings`: missing, disabled or not covering the signal's products → a setting exposure; otherwise an all-clear finding.
6. Every exposure lists the rules and, for each, the estate field and value that satisfied it.
7. The engine refuses an estate with more than one `meta.source`, or a non-live estate without `meta.syntheticOrg`.

## Run

```powershell
pwsh -File engine/Invoke-MatchingTests.ps1 -ReportPath tests/results.md
pwsh -File engine/Invoke-Matching.ps1 -EstatePath samples/synthetic/mid-size-enterprise/estate.json `
     -SignalPaths "tests/cases/[mrp]*.json" -OutDir samples/synthetic/mid-size-enterprise/exposures
```

`-SeedDir` on the test runner points at an alternative seed folder, which is how rule changes can be tried (and how the suite was mutation-checked overnight).
