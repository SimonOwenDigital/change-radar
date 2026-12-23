# The load test

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=setup-dev-load-test-readme) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=setup-dev-load-test-readme)

Shows whether the estate flow can handle a tenant with 10,000 items, and one with 50,000 ([ADR 0040](../../../docs/decisions/0040-estate-at-scale.md), section 7). It runs only in the maintainer's development environment, and isn't part of Change Radar: nothing here is in a solution or a release package.

**Ask Simon before the first load.** It uses storage and a lot of the day's flow actions: about 26 for each new item saved. A night saves at most 1,000, as the real setting does, so a first load uses about 26,000, out of a Premium licence's 40,000 a day that all of the user's flows share. Saving all 10,000 items through the flow would take about 260,000, and all 50,000 about 1.3 million, so `Add-LoadTestRows.ps1` writes the rest of a first load straight into Dataverse instead, without using flow actions.

## How it works

`New-LoadTestFlow.ps1` makes a copy of the generated estate flow. The copy reads, compares, saves and marks exactly as the real one does. Only these things differ:

- **Its items are made up,** by expressions in the flow. There are ten kinds of app, flow and agent, spread over made-up environments of 500 items each.
- **It can only reach its own rows.** They are synthetic, under the organisation `load-test`, and their ids start `synthetic/load-test/`.
- **It has its own settings and run names,** so the real flow never mistakes a test run for one of its own.
- **It never starts by itself.**

Run `New-LoadTestFlow.ps1` again whenever the estate flow changes. `engine/Invoke-LoadTestFlowTests.ps1` fails until you do. It also runs both flows in memory on the same items and checks that they agree.

| Script | Does | Writes to the environment |
|---|---|---|
| `New-LoadTestFlow.ps1` | Makes the test flow's file | No |
| `Set-AiFlows.ps1` | Switches the two flows that use AI off, and on again | With `-Apply` |
| `Invoke-LoadTestNight.ps1` | Puts the flow in place, sets up one night, runs it and waits | With `-Apply` |
| `Add-LoadTestRows.ps1` | Writes the rest of a first load's rows, as the flow would have saved them. It first checks every row the flow did save against its own, and writes nothing if any differ | With `-Apply` |
| `Test-LoadTestRows.ps1` | Checks every row against the engine | No |
| `Remove-LoadTest.ps1` | Removes the rows, settings, run rows and flow | With `-Apply` |

Those that write show a plan first, and change nothing without `-Apply`. All of them refuse any environment not named `pp-lab`.

## Running it

1. **Get ready.** Every script below takes the environment's address as `-EnvironmentUrl`. Switch the AI flows off with `Set-AiFlows.ps1 -State Off -Apply`. Note the value of `demo_data`, then set it to `off`.
2. **Try it small first:** 200 items, then `Test-LoadTestRows.ps1`, then a night cut short (`-CutPart a`), then `Remove-LoadTest.ps1`. This worked on 17 December 2026 (ADR 0040, "Built so far"). Do it again after any change to the flow or these scripts. To try `Add-LoadTestRows.ps1`: 200 items with `-MaxChanges 50`, then `Add-LoadTestRows.ps1 -Apply`, then the same night again (it should save nothing), then `Test-LoadTestRows.ps1`. This worked on 18 December 2026, once the in-memory runner wrote quotation marks in the saved copies as Power Automate does (`\"`, not `\u0022`): before that, the script found 45 of the 50 rows saved different from its own, and wrote nothing.
3. **Run the nights below** with `Invoke-LoadTestNight.ps1`, at 10,000 items and then at 50,000. After each, run `Test-LoadTestRows.ps1` and write down the time and the counts. (After `Add-LoadTestRows.ps1`, it reports the rows written as a difference from what the first load said was waiting, until the next night has run.) If a run outlasts the script, `-ShowLast` gives its time later.
4. **Measure matching.** Switch `demo_data` on and run the matching flow. **Wait for it to end,** then switch `demo_data` off again. The removal refuses to start before both are done. To run another night while demo data is on, add `-ForMatching`.
5. **Put everything back.** Run `Remove-LoadTest.ps1`, then the matching flow once more if you measured it. The removal is meant to finish in one run: it sends 20 rows in each request, six requests at once, and a request that fails or doesn't answer within two minutes is left for the next round, not allowed to stop the run. A slow or refused request never stops it; nothing going in five rounds in a row does, and so do its safety checks (a row that isn't the test's own, a read that fails, demo data or matching starting part-way). Running it again is then safe, as it deletes only what it still finds. (With 100 rows in each request and a ten-minute wait, removing 10,000 items took three runs on 22 December 2026. With the smaller requests, 200 items went in one run of 46 seconds on 22 December 2026, and the plan then found nothing left; 10,000 haven't been tried. That run was made before the script stopped asking for retries inside a request, and hasn't been repeated since.) Run it once more without `-Apply` afterwards: its plan should find nothing left. Set `demo_data` to the value you noted, then run `Set-AiFlows.ps1 -State On -Apply`.

| Night | Settings | What should happen |
|---|---|---|
| First load | `-Items 10000` | 1,000 saved and 9,000 waiting, as the limit starts at 1,000 (at 50,000: 49,000 waiting). `-MaxChanges 0` would save all of them |
| The rest | `Add-LoadTestRows.ps1`, not a night | The other 9,000 (or 49,000) written, once the 1,000 saved agree with what it works out. If any was saved without its copy, it refuses: run the first load's night again first |
| Nothing changed | the same again | Nothing saved. This also checks the rows written |
| 1% changed | `-Changed 1` | Only those saved |
| 1% gone | `-Changed 1 -Gone 1` | Only those marked as gone, after the ten-minute wait |
| Cut short | `-Changed 1 -Gone 2 -CutPart a` | `INCOMPLETE`. Nothing more marked |
| One very large item | `-Changed 1 -Gone 1 -Operations 2000` | Item 0 is saved with a copy of more than 131,072 characters. If Power Automate's limit on text applies here, its whole part fails instead, which is what this night is for |

## What it doesn't show

- **How long a whole first load takes at 10,000 or 50,000 items, and its actions.** Only one night of 1,000 saves goes through the flow; the rest are written by `Add-LoadTestRows.ps1`. A night's saving time and actions grow with the number saved, so a whole first load can only be estimated from that night.
- **How long Microsoft's inventory takes to answer.** The made-up pages never leave the flow. If names are spread evenly, a tenant of 10,000 items needs about 33 page requests and one of 50,000 about 81. A first load then asks for its items again 500 at a time: 20 or 100 more. Time the real flow's requests and add that on.
- **Exactly how many actions the real flow would use.** Making up the items adds actions of its own: about 110 to 130 a night for 1,900 items, and three more for each extra page, batch saved or look-up.
- **Every column of every row.** `Test-LoadTestRows.ps1` checks names, types, modified dates and facets, and whether each item has a saved copy or is marked as gone. Owners, environment details, evidence and the dates of going are checked only in memory. An item that has gone and whose row is missing altogether isn't noticed either.
- **Changes to what an item is made of.** A changed item has a new name and date, but the same connectors, so its facets stay the same.
