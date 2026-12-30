# 0007: Signal horizons and the phase 1 demonstration

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0007-signal-horizons) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0007-signal-horizons)

Date: 2026-11-19. Status: **Accepted**, 2026-11-19 (Simon).

## Context

Phase 1 is done when "the prototype's Now and Imminent tabs work from live tenant data" (spec §9). The prototype isn't in the repo, so its horizon rules can't be copied. `crdr_signal.horizon` is a choice with the values `now`, `imminent` and `future`.

The inputs differ by source:

- **Service health issues:** open or resolved, with a start time and a classification (incident or advisory).
- **Message Center posts:** `actionRequiredByDateTime` is optional, and `startDateTime` and `endDateTime` are always present.
- **Roadmap items:** dates are month precision only (spike T3), with a `status` of In development, Rolling out, Launched or Cancelled.

## Decision

The horizon is computed by rule, at collection time and again daily, so items move from Imminent to Now as their dates approach.

| Horizon | Rule |
|---|---|
| **Now** | Service health issue that isn't resolved (incident or advisory). Message Center post whose action-required date is in the past or within `horizon_now_days`. |
| **Imminent** | Message Center post whose action-required date (or start date if there's none) is within `horizon_imminent_days`. Roadmap item with status Rolling out, or a GA month within `horizon_imminent_days`. |
| **Future** | Everything else, including resolved incidents (kept for history and the digest). |

Thresholds are installer-editable `crdr_config` rows:

- `horizon_now_days` = 14
- `horizon_imminent_days` = 90

**Demonstration surface for phase 1:**

- A minimal model-driven app, "Change Radar", in `ChangeRadarCore`, with "Now" and "Imminent" system views on Signals.
- An example clickable dashboard: a standard Dataverse dashboard with charts by horizon and source, and lists that drill into the signals behind them.

Phase 6 builds on this app. ADR 0005 (generative page as the home view) is still the plan for phase 6.

## Amendment, 2026-11-19 (Simon): Message Center Imminent rule

The first live collection put 221 of 224 in-scope Message Center posts in Imminent. A post's `startDateTime` is its **publish date**, not a rollout date, so it's almost always in the past and always "within 90 days". Only 7 of 224 posts carry `actionRequiredByDateTime`. Rollout dates appear only in the body text, which phase 3 extraction can handle.

The rule for Message Center posts is now:

| Horizon | Rule |
|---|---|
| **Now** | Action-required date in the past or within `horizon_now_days` (unchanged) |
| **Imminent** | Action-required date within `horizon_imminent_days`, **or** a `planForChange` post published within `horizon_recent_days` (new config row, 30) |
| **Future** | Everything else, including `stayInformed` posts |

On live data this gives 5 Now and about 27 Imminent. The date label records the category ("Plan for change · published", "Stay informed · published") so that the daily recompute can apply the same rule from stored columns.

## Amendment, 2026-11-19 (Simon): roadmap Imminent window

At the phase 1 demonstration, roadmap items were 69 of 91 Imminent signals, which crowded out Message Center. Roadmap items now use their own window, `horizon_roadmap_days` (new config row, 45), in place of `horizon_imminent_days`, which now applies to Message Center action dates only.

On live data this moves only 5 items. GA dates are month precision, stored as the first of the month, so a 45-day window still covers the next two months. And 39 of the 62 remaining "In development" items have a GA month that has already passed (slipped items), which any forward window counts as due.

**Slipped items (Simon, 2026-11-19).** A roadmap item still "In development" whose GA month started before the current month is **slipped**. Its date label becomes "Slipped · In development · GA <month>" and it stays in **Future**. The roadmap collector applies this when it writes an item. The daily recompute applies it as months roll over, because Microsoft doesn't always edit an item when its date slips. On live data, roadmap Imminent drops from 69 to about 25.

## Consequences

- A daily recompute is needed, because a horizon depends on today's date and not only on the item. It runs in the roadmap flow or as a small scheduled flow.
- Resolved incidents leave Now automatically once the health flow sees them resolved.
- The rules are assumptions until Simon compares the Now and Imminent views against his experience of the prototype at the phase 1 demonstration. Tune the thresholds before changing the rules.

## Addendum, 28 December 2026: incidents on the outcome views (Claude's note)

Added with release plan 0.7, row 1. It changes nothing above: the horizons and their rules stay as they are.

**What was wrong.** From 0.5.0 the outcome views (ADR 0031) didn't follow this ADR for incidents. The Radar page's `inOutcomeWindow` and the engine's `Test-InOutcomeWindow` kept an incident in every window for 14 days after it started, resolved or not, so the Active incidents tile on Keep running counted incidents that were over (run 8's finding 3, `docs/install-test-log.md`). The older Radar view already counted active incidents by horizon (`Get-RadarSummary`: source service health, horizon Now).

**What Simon decided.** Asked on 27 December 2026, among other options, "**(a) resolved-out, next release:** count only incidents that aren't resolved, as ADR 0007 says, in the release after 0.6.1.", he answered "a, d" ((d) is the Critical waiting tile: ADR 0029's addendum of 28 December 2026). The questions in full are in release plan 0.6.1, "Run 8's findings 3 and 4".

**What the mock-up's merge agreed.** The mock-up `docs/decisions/mockups/0.7-keep-running-tiles.html` was merged on Simon's "merge 166, yes start row 3 and row 5" (28 December 2026). The merge line he saw said that merging agreed to these choices, among others: "resolved incidents leave the outcome views once resolved, whatever their age;" and ""none active" on the Active incidents tile when there are none;". The merge record is on #166.

**The rule now,** in the engine and the page alike (`tests/outcomes/outcomes.json`, the `windows` and `keepRunning` cases): a service health issue (source `graph_health`) is in every outcome window while it isn't resolved, whatever its age, and in none once it is. Any other signal that counts as an incident (nature incident, or theme Service incidents, from Message Center or a feed, for example) keeps the rule from 0.5.0: in every window from 14 days before its key date, whatever its horizon, since only service health issues carry a resolved state. That covers the Active incidents tile, the incidents in Needs you, the Home card's "incidents" count, and the outcome lists and charts that list incidents. With none, the Active incidents tile reads "none active". A resolved incident stays in Dataverse with the Future horizon, as above.

**What the stored horizon holds, checked at its source on 28 December 2026.** The service health collector's generator (`solutions/design/flows/New-CollectorFlows.ps1`, `$healthShape`) writes `crdr_horizon` as `if(equals(item()?['isResolved'], true), future, now)` each time it writes an issue. The daily recompute (RecomputeHorizons) reads Message Center and roadmap signals only (its `$filter`), so it never changes a health issue's horizon. So a service health issue's horizon is Now while Graph says it isn't resolved and Future once it is, as of the collector's last run. The page already read `crdr_horizon`; it now carries it into the outcome model, and the browser kit's oracle reads it too.

**Which incidents, answered by Simon.** The merged line covers "resolved incidents"; the build first read every signal that counts as an incident that way, then narrowed it to service health. The mock-up's own line (section 3, proposal 1) said "An incident is shown on the outcome views only while it isn't resolved, whatever its age", so the narrowing was put to him on 28 December 2026: "Row 1: which incidents does "leave once resolved" cover? Reply with a label: **(y) service health only:** a service health incident leaves once it's resolved, whatever its age. A Message Center post or feed item counted as an incident stays for 14 days after its date, as today. I recommend this one: only service health issues can be resolved. **(z) every incident-like signal:** each is shown only while its horizon isn't Future. The 2 Message Center posts in pp-lab, and any like them, would never show on the outcome views." He answered "merge 168, y service health only" (the question and the explanation he saw are recorded on #169).

**Proposed (not Simon's).** These choices are the build's; no record settles them.

1. **A service health issue is resolved when its stored horizon is Future** (what the collector writes, above). Any other signal that counts as an incident keeps the 14-day rule whatever its horizon, as (y) says: its horizon comes from its own source's rule above (a feed post's is always Future, for example) and says nothing about whether it is over.
2. **A service health issue with no horizon stored is in,** since nothing says it is resolved.
3. **A service health issue with no key date is in while it isn't resolved,** since age plays no part. Before, it was in no window. Service health issues always carry a start date, so this is not expected to happen.

**A known limit.** A service health issue that the collector stops seeing (for example, once its service is taken out of `graph_services`) keeps the horizon Now it last had, so it stays active on the outcome views until it is written again. The 14-day rule used to bound that. No cap is added here.

**Not done here.** The page is not uploaded to any environment, and the browser kit was not run.
