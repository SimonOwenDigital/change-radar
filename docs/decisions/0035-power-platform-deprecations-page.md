# 0035: Power Platform deprecations page as a source

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0035-power-platform-deprecations-page) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0035-power-platform-deprecations-page)

Date: 2026-12-10. Status: **Accepted** (Simon, 10 December 2026: "go ahead, add the deprecations page as a source").

## Context

On 10 December 2026, while the LinkedIn series was being drafted, the delivery session asked why Change Radar's candidate list had no item for "Deprecation of unmanaged developer environments and the Power Apps Developer Plan". The deprecation runs in three phases:

- creation ended on 15 November 2026;
- suspension starts on 15 December 2026;
- deletion starts on 15 January 2027.

Change Radar had only two Power Platform Licensing Guide change log entries saying the Developer Plan is deprecated. They had no action flag, none of the phase dates and no environment angle, and there was no Message center item.

Microsoft lists these changes on one Learn page, [Important changes (deprecations) coming in Power Platform](https://learn.microsoft.com/power-platform/important-changes-coming). Checked 2026-12-10 through the Learn MCP, the page has 104 deprecations, one `h2` each, most with `h3` parts ("Timeline", "Impact", "Action required"). The dates are in the text, mostly "November 15, 2026", sometimes "Effective April 2026". The page has no table of dates. It wasn't a Change Radar source.

## Decision

1. **Add the page as feed `PP-CHANGES`** of the existing `webpage_sections` kind (ADR 0019). It needs no new kind and no new flow.
2. **Three new optional profile keys**, used only by this feed. The engine (`Get-WebSectionSignals`, `Get-SectionDate`) and the collector flow read them the same way:
   - `unit: "h2"`: a section runs to the next `h2`, so its `h3` and `h4` parts stay in its summary rather than becoming signals of their own.
   - `keydateFrom: "body"`: a section is dated by the **latest** date in its text. A date is a month name followed by "D," and a year, or by a year alone, which is read as the 1st of the month. The reader uses words only, with no regex, so the flow can mirror it. The latest date is the final milestone (for developer environments, deletion on 15 January 2027). It doesn't depend on today, so a stored date doesn't drift while the page is unchanged. The horizon follows a lifecycle row: a past date is "future", as for a retired model.
   - `keepWithinDays` (90) and `actionRequired` (true): undated sections, and those whose latest date is more than 90 days ago, are left out. That leaves 12 of 104 on 10 December. Every kept section is marked Action required, as Microsoft's page is a list of things to act on.
3. **The signals are rated** (`unrated` false) and have nature `deprecation`.

## Consequences

- **Tests:** cases `feed-81`, `feed-45` and `feed-46` (`feed-81` was numbered `feed-44` until 28 December 2026, an id another case also had). Their expected counts (14 within 90 days and 19 within 300 days, before 22 November 2026) come from an independent regex reader, not from the engine. Feed tests pass 29 of 29.
- **pp-lab, 10 December 2026:** the collector was redeployed and run. It stored 12 signals, and feed parity matches the engine. Developer environments: key date 15 January 2027, horizon Imminent, Action required.
- **The intermediate phase dates aren't separate signals.** Developer environments are keyed to deletion, not suspension on 15 December. The section summary still holds the timeline, and the readable summary and rating show it.
- **Sections without a full date or month and year aren't collected.** On 10 December, all 49 of them were years old.
- **Exposure angle:** added by ADR 0036. Apps, flows and agents in unmanaged developer environments are exposures for the developer environments signal.
