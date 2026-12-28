# 0040: Collect a large estate, and say when something has gone

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0040-estate-at-scale) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0040-estate-at-scale)

Date: 2026-12-16. Status: **Accepted** (Simon, 16 December 2026: "merge 103", after a merge request that named its main choices; recorded on the pull request). Details the request didn't name, such as the percentages, are Claude's and can change in the build. Written as a design, and built for 0.6.0: see "Built so far".

Simon agreed the aim on 16 December 2026, by merging a proposal in the family's design repository ("merged 45, yes open change radar"). Its merge request named "fix scale in Change Radar first, including how "last seen" is recorded". How to do it, below, was Claude's proposal.

## Context

The estate flow reads the whole inventory in large pages, then works through every item, every night, whether or not it changed.

**What an unchanged item costs: 18 actions** (counted from `CollectEstate.json`, 16 December 2026). Microsoft counts every action that runs, and slows a flow that goes over its daily limit. A flow that stays over for 14 days is switched off ([limits](https://learn.microsoft.com/power-automate/limits-and-config#throughput-limits), [allocations](https://learn.microsoft.com/power-platform/admin/api-request-limits-allocations), checked 16 December 2026).

| Licence | Actions in 24 hours | Unchanged items that covers |
|---|---|---|
| Premium | 40,000, shared by all of that user's flows | about 2,200 |
| Premium, until Microsoft's transition period ends (from April 2027) | 200,000 for each flow | about 11,100 |
| Process | 250,000 | about 13,900 |
| Process, until the transition period ends | 500,000 | about 27,800 |

**Other limits in the flow today:**
- **Reading stops after 100 pages or an hour, and the run still says it succeeded.** Nothing checks that the last page was reached.
- **The stored list is read up to 100,000 rows,** the most a flow can page through. An item past that would look new. Creating it again would be refused as a duplicate, and the run would fail.
- **Pages are read without a sort order.** Microsoft's paging examples sort by a unique field.

**What the development environment shows** (read-only check, 16 December 2026):
- A run of 127 items takes about 15 seconds. No larger run has been tried.
- **26 of its 158 live and fixture assets weren't seen in the latest run. Five of them still hold 10 of the 47 open exposures.** ADR 0008 says removed assets "age out visibly", but matching never reads the last-seen date, so something deleted can stay on the Radar page as affected.
- **Matching took 34 minutes and ended after rating had started** (06:00 to 06:34; rating starts at 06:30). The time goes on signals (538) more than on assets, and it also updates every matching exposure each night.

## Decision

### 1. Save only what changed

- Each asset keeps a copy of the inventory values that its row and facets were made from (a new column, `crdr_collectedkey`), with the version of the rules that made them and the model name after mapping.
- Each night the flow compares the copies in bulk. An item that matches costs no actions of its own.
- An item that's new or different goes through the same steps as today. The copy is saved last, so an item that fails part way is done again the next night. The first write empties it. Otherwise an item that failed part way and then changed back would match its old copy, and its half-written row would stay.
- The inventory's modified date isn't enough to decide: it's blank for all 20 agents in the development environment. It's one of the values in the copy, so a new date counts as a change. The app shows that date, and it would otherwise go out of date.
- A release that changes the rules, or a renamed environment, makes every affected item count as changed once.

### 2. Read in parts, in a fixed order

The inventory and the stored list are read and compared in matching parts, sorted by a unique field, so no list nears 100,000 rows. How to split them is under "Checked before building".

### 3. Limit how many changes one night saves

A new setting, `estate_max_changes_per_run`, stops a first run or a release upgrade using the day's allowance. It starts at 1,000: about 23,000 actions, if a new item costs 23. The test in section 7 sets the shipped value, and the documents give one for each licence.

**The cost is a slow first load on a small licence.** Until it finishes, the Radar shows too little. After an upgrade, items already stored keep their old details until their turn.

| Items saved a night | 10,000 items | 50,000 items |
|---|---|---|
| 1,000 (about 23,000 actions) | 10 nights | 50 nights |
| 10,000 (about 230,000 actions, so a Process licence) | 1 night | 5 nights |

Whether 1,000 fits Premium's standard 40,000 is for the test to confirm. All of that user's flows share it, and matching alone uses a large part.

- The run says how many items are waiting, and the Radar page says that the estate is still loading.
- At least a fifth of the limit is kept for changed items, so a long first load doesn't hold them up. Each night starts from a different point in the list, so the same items aren't always last.
- If more items change every night than the limit allows, the number waiting keeps growing. `Test-Install.ps1` warns when it has grown for a week.
- Clearing the gone-since date of an item that's back doesn't count towards the limit. Marking items as gone has its own limit, of the same size.

### 4. "Last seen" is recorded for the run, and "gone since" on the item

These rules cover only the items the estate flow finds: apps, flows and agents from the inventory, including ones relabelled as fixtures. Prompts, and demo or fixture estates loaded by script, keep their own last-seen dates and are never marked as gone.

| | Today | From 0.6 |
|---|---|---|
| **An item that's there** | Last seen is rewritten every night | `crdr_gonesince`, a new column, is empty. It was last seen at the start of the last complete run, so `crdr_lastseen` is left empty when it's saved |
| **An item that's gone** | Keeps its old last-seen date, with nothing to say it's gone | `crdr_gonesince` holds the start of the first complete run that didn't find it. `crdr_lastseen` holds the start of the last complete run before that |
| **An item that comes back** | Last seen is rewritten | `crdr_gonesince` and `crdr_lastseen` are cleared the same night, even if nothing else changed |

- **Before items are marked as gone, the flow looks them up in the inventory again, in batches** (twice: see "Checked before building"). One that's found either time isn't marked. If a look-up fails, the run is incomplete. The safety limit in section 6 is checked first. Items over the night's limit wait, and the run says how many. They count as there until they're marked, so both their dates can be late by the nights they waited.
- **The app shows "In the tenant" or "Gone since" with its date,** not an empty Last seen. For prompts and loaded estates it still shows Last seen.
- Assets that have gone are still never deleted.
- **The registry's `lastSeen`** (ADR 0032, section 2) becomes the last complete run for an item that's there, and `crdr_lastseen` for one that's gone. Prompts and loaded estates still use `crdr_lastseen`.
- **On upgrade,** the first complete run also marks what was already missing: items whose last-seen date is older than the last good run before the upgrade. They keep that date.

**Note, 24 December 2026:** the bullet above on the registry's `lastSeen` is changed by ADR 0046, a later design that isn't built: for an item that's there, the registry's `lastSeen` would be refreshed about weekly. See the note of the same date at the end of "Built so far". Nothing else in this section changes.

### 5. Something that has gone no longer counts as affected

Matching leaves out assets with a gone-since date. Their open exposures become "No longer matches", as for any other exposure that stops matching, and the exposure's history stays. If the item comes back, its exposures reopen as new. An exposure someone dismissed stays dismissed.

### 6. An incomplete run says so, and marks nothing as gone

- **A run is complete** only if:
  - the last page was reached and every part was read;
  - the number of items read is within 1% of the total the inventory reports, or within 5 items if that's more, because items come and go while it's being read;
  - it read at least one item, if any are stored;
  - it stayed within the safety limit below.
- **An incomplete run** saves the changes it found, marks nothing as gone, and starts its name with `INCOMPLETE` and the reason. `Test-Install.ps1` warns about it. It isn't a good run under ADR 0039, so two in a row are reported. It never counts as the last complete run.
- **The safety limit:** if more than 20% of the stored inventory items not already marked would be marked as gone, and more than 20 of them, none are. That is what it would look like if the connection's account lost access to part of the tenant. An admin who knows the items really went raises `estate_gone_limit_percent` for one night. Items already missing before an upgrade aren't counted.
- **Changes left for the next night don't make a run incomplete,** and nor does an item that couldn't be saved. Both were still seen. The run says how many failed, carries on with the rest, and tries them again the next night. Today one failed item fails the whole run.
- **If more than 10% of the night's saves fail, and more than 5, the run is marked `FAILED`,** as today, and marks nothing as gone. `Test-Install.ps1` warns about any failed saves.

### 7. Prove it with 10,000 and 50,000 made-up items, then publish the limit

- **A test copy of the flow,** made by the same generator (since built by a script from the generated flow: see "Built so far"), reads made-up inventory pages instead of the live inventory. It runs in pp-lab only, labels every item synthetic under its own organisation, and can't touch a live row. It never ships.
- **The fingerprint and rating flows are switched off for the test,** so it spends no AI credits. (Setting their limits to 0 would remove the limits.) `demo_data` is on only while matching is measured, and is off again before those flows go back on. A script removes the test rows afterwards. Simon is asked before the load, because it uses storage and his daily allowance.
- **One very large item is included.** Microsoft limits some text functions to 131,072 characters. If that applies to the saved copy, one flow with very many operations could stop its whole part being read.
- **At each size:** a first load, a night with nothing changed, a night with 1% changed, a night with 1% gone, and a run cut short.
- **At 10,000 items, only the first night of the first load goes through the flow** (added 18 December 2026). A night saves at most 1,000, as the shipped setting does, and Premium allows 40,000 actions a day for all of a user's flows, so saving 10,000 items through the flow would take ten nights. `setup/dev/load-test/Add-LoadTestRows.ps1` writes the rest straight into Dataverse, after checking every row the flow saved against the rows it works out in memory; the night with nothing changed then checks the rows it wrote. Simon was asked "Shall I build the script that writes made-up items straight into pp-lab as a PR, and then, once you've merged it, run the 10,000-item test in pp-lab with the 1,000-a-night limit, followed by its four follow-up nights?", and answered "yes build the script and run the 10,000 test" (18 December 2026).
- **The 50,000-item test is run the same way, and a whole first load's time and actions are estimated from its first night,** as both grow with the number saved. Both were named in #112's merge line, and Simon merged it ("merged 111 and 112", 18 December 2026). The 50,000-item test is still asked for separately.
- **Matching isn't measured with the made-up items included at 10,000** (added 22 December 2026). Claude's estimate showed that, with demo data on, they would cost more actions than a day allows (see "A load of 10,000 made-up items" under "Built so far"). Simon was asked "Shall I skip measuring matching, remove the 10,000 made-up items from pp-lab, switch demo data back on, and then write up the results in ADR 0040 as a reviewed PR? I recommend yes.", and answered "yes, skip matching, clean up pp-lab and write it up" (22 December 2026).
- **It measures** time, actions, and whether every item was right, checked against the engine's answers.
- **The nightly chain is measured too.** Dataverse detail starts 30 minutes after the estate flow, and rating 30 minutes after matching. 0.6 ends the overlap shown above, either by starting rating later or by making it wait. The measurements decide which. Built as a wait (see "What people see, and the nightly chain" under "Built so far"). Proposed; agreed if Simon merges #118.
- **`requirements.md` will then give** the largest size that passed, by licence. It gives no tested estate size today.
- **Work moves out of flows only if the test fails,** as a separate decision.

### 8. It goes in 0.6, and is built first

0.6 already changes the tables, the Radar page and the nightly checks, so this saves installations a second upgrade. If the rest of 0.6 takes longer, this can ship on its own.

## Alternatives

- **Keep the nightly date and write it in batches.** Fewer flow actions, but it still writes every row every night to record that nothing happened.
- **Refresh the date weekly.** A seventh of the cost, but it still grows with the estate, and "last seen" could be six days out.
- **Leave last seen as it is and only skip unchanged items.** The least work, but live items would look as if they had gone.
- **Leave exposures on gone items alone.** Smaller, but people would go on being asked to fix things that no longer exist.
- **Mark gone only after two complete runs without it.** It needs another write for each item. Looking each one up again (section 4) covers the same fault on the same night.
- **Move to an Azure service now.** More capacity, but more cost and setup for every installation, and the inventory still needs a person's sign-in.

## What it doesn't cover

- **AI prompts.** The Dataverse detail flow finds them, not the inventory, so a deleted prompt can still look affected.
- **Dataverse detail** still works through items one by one, but only in the environments listed in its settings.
- **A facet edited or deleted by hand** is no longer put right the next night, only when the item next changes. Clearing the item's copy makes the flow redo it.

## Consequences

- **Core:** two columns on the asset table, two settings, and a changed meaning for last seen. No new table, role or permission. ADR 0032's pause on deepening the solution tables isn't affected.
- **Everything that reads assets is checked for gone items:** matching, the Radar page, Ask Change Radar, the solution views, and the parity and coverage scripts.
- **More exposures close on the first night after an upgrade.** The release notes say so. The rating text must say when nothing is affected any more, which is already planned for 0.6.
- **Cases first** (`CLAUDE.md`), then the engine, then the flow. They include:
  - nothing changed, and each kind of change;
  - a failure part way through an item;
  - a cut-short read, an empty answer, and a total just inside and just outside the tolerance, for a small estate and a large one;
  - an item gone, and back both unchanged and changed, with the nightly limit already reached;
  - an item missing from the first read but found when looked up;
  - more items gone than one night's limit;
  - a few failed saves, many, and the only save of the night failing;
  - the safety limit just under and just over, and the night after it trips;
  - an upgrade with items already missing, and one that trips the limit on its first run;
  - prompts, and demo and fixture estates loaded by script, never marked.
- **ADRs 0008, 0032 and 0039** each have an addendum pointing here. For 0039, an incomplete run isn't a good one.

## Checked before building

A trial in the development environment answered these on 16 December 2026 (`spikes/T15/README.md`). It wrote to no table. The tenant it read has about 129 items.

1. **The connector returns the inventory's total, on the first page.** Within seconds of something being created or deleted, answers differed by one item: in the total, in paged reads and in look-ups. At least seven minutes after the last change, everything agreed.
2. **The saved copy was 1,169 characters at most,** for a flow with 4 connectors and 14 operations. It grows with both, so the column must be large.
3. **Comparing 50,000 made-up items took under a second,** in one action each way, with every answer right.
4. **A new item costs 22 to 27 actions, about 23 on average,** with the saved copy included.

**What that means for the build** (Claude's proposals, which can change):
- **Parts (section 2):** by the first character of the item's name, which the stored list can match, with one more part for any other name. Each page asks for what comes after the last item read, so a change can't shift the pages. A part ends on an empty page, not a short one.
- **A complete run (section 6):** repeats are removed first, then the number of different items is checked against one separate count of the whole inventory, grouped by first character so that a part that was never read shows up.
- **Comparing (section 1):** each copy starts with the item's source id. Prompts and loaded estates are left out, and items already marked as gone are checked separately, so that one that's back unchanged is noticed.
- **Marking as gone (section 4):** the second look-up is done twice, at least ten minutes apart, and an item is marked only if both miss it.

Still for the test in section 7: how long reading and saving take at 50,000 items (saving estimated from one night of 1,000, as section 7 says). The 10,000-item results are under "Built so far".

## Done when

In pp-lab, both sizes finish inside their window with the right answers and within the stated allowance. A second run with nothing changed does no work per item. A cut-short run says `INCOMPLETE` and marks nothing. A deleted app shows as gone the next morning and its exposures close.

## Built so far

**The reference engine and its cases** (16 December 2026): `engine/ChangeRadar.Estate.psm1`, with `tests/estate/estate.json`, and matching that leaves out gone items. Writing the cases settled these details, which are Claude's and can change:

- **The first write empties the saved copy** (section 1).
- **A part that reads as empty, when the separate count finds two or more items in it, makes the run incomplete,** even if the total is within the tolerance. One item is let through, because in a small tenant an item can be alone in its part.
- **What changed items don't need of their fifth goes to new items, and the other way round.** A limit of 0 means no limit, as for the other settings.
- **Each night starts one night's worth further on,** for new, changed and gone items alike, so an item that always fails can't block the rest. Items are put in order by their ids in lower case, compared character by character. Ids that differ only by case are the same item.
- **The safety limit is a share of the items stored before the night's saves,** so a large first load doesn't weaken it.
- **"Already missing before an upgrade" is judged against the last good run before the upgrade,** and that date never moves. Otherwise an item still waiting for its first save when it's deleted would keep an old date. An item that was already missing and has returned has its old date cleared the first time it's seen.
- **An item that goes before any run was ever complete** has a gone-since date, and only the last-seen date it already had, if any.
- **One exception to "stays dismissed" (section 5):** a dismissed exposure on something Microsoft ships becomes "system" when it matches, as the matching flow does today.

The engine doesn't cover a failed write when an item is marked as gone or cleared, or a copy too long for its column. The flow does: the first is tried again the next night, and the second counts as a failed save.

**The estate flow** (16 December 2026), with the two columns, the two settings, and matching that leaves out gone items. Building it settled these details, also Claude's:

- **Beyond the part being read, the flow keeps only ids in memory.** It reads the chosen items again by environment and name, up to 500 at a time, when it saves them. An answer that says there's more to come counts as a failed read, for the two look-ups as well.
- **The version of the rules is worked out from the rules themselves** when the flow is generated, so nobody has to remember to raise a number. A change to what a row or its facets are made from saves every item once.
- **Connectors, channels, triggers and kinds of knowledge are sorted in the saved copy.** The inventory returns the same values in a different order from one read to the next: two trial runs each saved one item for nothing until this was added.
- **A run that couldn't read any part is `FAILED`,** not incomplete. An expired sign-in would do that.
- **A complete run's name says `: complete,`** and an incomplete one starts with `INCOMPLETE`. The last complete run is found by that name. The last good run before the upgrade is found by the older wording, `, assets written`.
- **No run that did its job has "failed" in its name.** The count of failed saves reads `not saved`, because `Test-Install.ps1` and Dataverse both ignore case when they look for `FAILED`.
- **Under a limit, the flow's order differs from the engine's.** It goes part by part, then by id. Every item still gets its turn.
- **The safety limit doesn't count items that came back the same night** among those that were there, so it can stop a run the engine would let through. The next night puts that right.
- **A row removed because its type was never an asset** (since 0.5.1) is still removed, even when the run is incomplete.

**How it's tested.** `engine/FlowRunner.cs` runs the generated flow in memory, on the engine's nights and on failures of a connector, a save or a look-up (`Invoke-EstateFlowTests.ps1`). That can't show whether Microsoft's connectors accept the design, so it was also run in pp-lab.

**What it did in pp-lab** (16 December 2026, about 130 items):

| Run | Result |
|---|---|
| The first | Complete in about 14 minutes, with the ten-minute wait. Saved all 130. Marked the 26 already missing before the upgrade, which kept their old last-seen dates |
| Nothing changed (three runs) | Complete in about a minute. Saved none |
| The rules changed | Complete in under 3 minutes. Saved all 130 once |
| Every part cut short (a broken copy of the flow) | `INCOMPLETE`, naming the parts. Marked nothing, though a made-up row was missing. Saved an item whose copy had been emptied, and cleared the dates of one that was back |
| The next run, with the proper flow | Complete in about 11 minutes, with the wait. Marked the made-up row as gone, last seen at the last complete run and not the incomplete one |
| After the review's fixes, with the same test rows | Complete. Saved all 132 once, as the rules had changed, cleared the item that was back and marked the made-up row |
| Just after someone installed 37 apps and flows | Complete in about 2 minutes. Saved the 35 that were new since the run before |

`Test-EstateParity.ps1` found the same live items and facets as the engine after the last run (171 items, prompts included, with 724 facets), and every item no longer in the inventory marked as gone. The longest saved copy was 1,145 characters. Matching then closed all 10 open exposures on items that had gone, and `Test-ExposureParity.ps1` agreed with the engine on every exposure.

**The load test's flow and scripts** (17 December 2026) are in `setup/dev/load-test/`, with instructions. Building them settled these details, also Claude's:

- **A script makes the test copy from the generated estate flow,** rather than the generator making both, so the released generator holds nothing for testing. The tests fail if the copy falls behind.
- **The flow makes up its items as it goes,** in expressions, so no pages have to be stored. This means the test can't time Microsoft's inventory: the real flow's requests have to be timed separately and added on.
- **The scripts work only in an environment named `pp-lab`,** which can't be changed by a parameter. They won't run a night while the AI flows are on, or while demo data is on, unless matching is being measured.

In memory, the copy and the real flow left the same rows, facets and counts over six nights with 1,900 items. A new item cost about 26 actions with these made-up items, against about 23 in the trial.

**A trial of the load test with 200 made-up items** (17 December 2026, in pp-lab) found that the estate flow saved one item at a time. It was set to save 10 at once, but that loop was inside another, and Microsoft runs an inner loop one item at a time whatever its setting ("the inner actions always execute sequentially": [Learn](https://learn.microsoft.com/power-automate/guidance/coding-guidelines/implement-parallel-execution#control-concurrency-in-apply-to-each-loops), checked 17 December 2026). Now the outer loop runs side by side:

- **The items to save are dealt into up to nine batches** of at least 25 (the last can be smaller), and three batches are saved at once. Above about 4,500 items, the batches hold 500 each. A night with 25 or fewer is still one batch.
- **Three, not 10,** because Dataverse allows a user 6,000 calls in five minutes on each web server ([Learn](https://learn.microsoft.com/power-apps/developer/data-platform/api-limits), checked 17 December 2026), and a new item makes about 10. At a steady three, that's about 4,500 to 4,900. Four was tried too: it was faster, but on a longer night would make about 6,500.
- **`Invoke-FlowTests.ps1` fails if an inner loop is set to run side by side,** or if a loop that does so sets or reads a variable. Nine loops in other flows have a setting that does nothing. They're listed in `tests/flows/flows.json` and left as they are.

| The same 200 items | One at a time | Four at once | Three at once (kept) |
|---|---|---|---|
| The whole night | 8 min 46 s | 2 min 28 s | 3 min 32 s |
| Saving | 481 s | 105 s | 169 s |
| Average time for an item | 2.2 s | 1.8 s | 2.0 s |
| Calls retried or failed | none | none | none |

The trials of four and three dealt the 200 items into eight batches of up to 26. The flow now deals them into eight of 25, a small change made afterwards and not timed.

Each first load left every row as the engine says. The night cut short, run with one and with four at once, said `INCOMPLETE`. It saved 16 of its 17 changed items, as the other was in the part that was cut. Each removal left nothing behind.

Microsoft warns that variables in a loop that runs side by side can give unpredictable results. This loop only adds to them. A throwaway flow in pp-lab added to a counter 1,000 times and a list 50 times in such a loop, twice, and lost nothing.

**If that speed holds,** saving takes about 11 to 14 minutes for 1,000 items, about 2 hours for 10,000, and 9 to 12 hours for 50,000. The longer times are at the trial's own pace; the shorter ones assume three items are always being saved at once.

**What the trial doesn't show:**
- **A night long enough to fill Dataverse's five minutes.** The larger sizes have to count retried calls as well as time. (The 1,000-item load below ran for longer.)
- **The real flow asking Microsoft's inventory for three batches at once.** The test makes up those answers.
- **Marking items as gone.** At 200 items the test's settings remove none.

**A first load of 1,000 made-up items** (18 December 2026, in pp-lab) kept that pace for longer than five minutes. The AI flows and demo data were switched off for the run and back on afterwards, as for the trial. The flow's rule deals 1,000 items into nine batches (eight of 112 and one of 104).

| 1,000 items, three batches at once | |
|---|---|
| The whole night | 13 min 16 s, complete: read 1,000, saved 1,000, not saved 0 |
| Saving | 752 s (12 min 32 s) |
| Batches saving at once | 3 at most, 2.7 on average |
| Average time for an item | 2.0 s |
| Dataverse calls while saving | 9,800, an average of about 3,900 in each five minutes |
| Calls retried or failed | none |

Every row agreed with the engine. The removal took out the 1,000 items with their facets, and the test's settings, run row and flow; a second look found none left. The other tables' counts then matched those before the run, except for one more run row, from the regular service health collector at 16:35. The saving time is inside the 11 to 14 minutes estimated above. If this pace holds, saving would take about 2 hours for 10,000 items and about 10½ hours for 50,000, where the batches hold 500 each.

The night lasted about two and a half of Dataverse's five-minute windows, at an average of about 3,900 calls in each, under its limit of 6,000, and nothing was retried. That is below the 4,500 to 4,900 expected above for a steady three, partly because fewer than three were saving at some moments. Run history gives no count for a single window, or for each web server (the limit counts each separately), so the busiest window isn't known; 3,900 is all servers together. The night's actions weren't counted. At the earlier estimate of about 26 an item, it used about 26,000: inside Premium's 40,000 before matching and the user's other flows, which share it (section 3).

What the 1,000 items still don't show: the real flow's three inventory requests at once, marking items as gone, and the nights that follow a first load (section 7). The 10,000-item load below shows the last two. Neither load can show the first, as the test makes up the inventory's answers: it needs the real flow's requests timed separately.

**A load of 10,000 made-up items** (19 and 22 December 2026, in pp-lab), with the 1,000-a-night limit the shipped setting has. The AI flows were off for each day's nights and back on afterwards, and demo data was off from the first night until the clean-up.

| Night | Time | Result |
|---|---|---|
| First load (19 December) | 13 min 43 s | Complete: read 10,000, saved 1,000, 9,000 waiting. Every saved row agreed with the engine |
| `Add-LoadTestRows.ps1` writes the other 9,000 | 837 s | First checked the flow's 1,000 rows (all agreed), then wrote 9,000 items with 53,554 facets. None failed |
| Nothing changed | 56 s | Complete: saved none. All 10,000 rows agreed with the engine |
| 1% changed (22 December) | 1 min 39 s | Complete: saved 102. All 10,000 rows agreed |
| 1% gone | 11 min 2 s, with the ten-minute wait | Complete: read 9,915, marked the 85 that had gone. All rows agreed |
| Cut short (part `a` made to fail) | 55 s | `INCOMPLETE`, naming part `a`. Read 9,252, saved nothing and marked nothing, though 85 more items had gone. The check can't judge an incomplete night by itself; the counts were checked by hand |
| One very large item (2,000 operations) | 1 min 2 s | Complete: saved it, with a copy of 154,395 characters. All rows agreed |

**Saving on the first night** kept the 1,000-item load's pace: 769 s (12 min 49 s) for 1,000 items, 2.06 s an item on average, at most 3 batches at once and 2.68 on average. It made 9,946 Dataverse calls, about 3,900 in each five minutes at that rate, and none was retried or failed.

**What it shows:**
- **A night with nothing changed reads 10,000 items in under a minute** and saves none, so section 1's aim holds at this size. The made-up items' time doesn't include Microsoft's inventory, which the test makes up (above).
- **Marking items as gone works at this size,** and its ten-minute wait between look-ups is most of that night's time.
- **A cut-short night marks nothing,** as section 6 says.
- **The 131,072-character limit didn't stop the save** of a copy longer than that. A night after it, which compares that copy, wasn't run then; it was run on 22 December with 200 items, and the limit didn't stop the comparison either (see "What people see, and the nightly chain").
- **A whole first load of 10,000 through the flow** would take ten nights at this limit, at about 13 minutes each. The actions weren't counted, as for the 1,000-item load; at the estimate of about 26 an item, a night of 1,000 uses about 26,000.
- **The real estate and matching flows succeeded each night from 20 to 22 December,** with the made-up rows in the tables. Matching took about 28 minutes each night, against about 33 in the nights before the load. Demo data was off, so it left out every synthetic item: this doesn't show what the made-up rows would cost it. The estate flow took 11.6 minutes on 20 December, against about 1.3 on the other nights, because it marked 2 real items as gone and so had the ten-minute wait.

**Matching wasn't run with the made-up items in it.** A script repeated matching's own search for candidates over pp-lab, reading only, and counted each signal and item it would pair as a match. With demo data off, 9 signals made 31 matches, none on a made-up item. With demo data on, 18 signals would make 7,057 matches, 6,459 of them on made-up items, from 7,061 candidates. Claude's estimate: at 3 actions for each candidate and about 8 for each match (7 where the exposure already exists), that is about 78,000 actions, nearly twice the 40,000 a day that Premium allows all of a user's flows. That is a lower bound: it leaves out the actions for each signal and group, and the dispatch flow, which each new event starts. It would make about 6,500 exposures, with an event for each, so dispatch would run about 6,500 times, and so would any handler switched on. Claude's findings, which can change:
- **Matching's cost grows mainly with the number of matches, not with the number of items.** A signal that matches thousands of items in a large tenant is the case to design for.
- **The made-up items match far more often than real ones:** 6,459 matches on 10,000 made-up items, against 31 on every item matching reads with demo data off, because they are built from ten kinds of item with the same few connectors. A run over them wouldn't show what a real tenant costs.
- **Proposed (not Simon's):** measure it later with fewer matches, or with dispatch and the handlers switched off.

**The removal took three runs of `Remove-LoadTest.ps1`** (22 December 2026). It deletes 100 items in each request, six requests at once, and each item's facets go with it. In the first two runs, one request took longer than the script's ten minutes and stopped the run, after 3,000 and then 5,000 items had gone. The third deleted the last 2,000 in about a minute. Running it again is safe, as it deletes only what it still finds, and its plan, run again afterwards, found nothing left. Proposed (not Simon's): smaller requests, or a longer wait, so it finishes in one run; that change isn't made here. (It has since been made in #119, which merges before #118, and tried on 200 items: see "What people see, and the nightly chain".) Demo data was then switched back on. Against the counts before the load, pp-lab had 1 more item, 4 more facets, 12 more events and 432 more run rows. None is from the test, as none is left; all 432 run rows are from the regular collectors (266 service health, 78 feed, 67 Message Center, and 3 each for the seven nightly flows).

**Against "Done when":** at 10,000 items every answer was right, a night with nothing changed saved nothing, and a cut-short run said `INCOMPLETE` and marked nothing. A whole first load's window and its actions weren't measured, only estimated from its first night.

### What people see, and the nightly chain (22 December 2026)

Built in pp-lab, in stage 2 of the 0.6.0 plan. Choices marked proposed are Claude's, and agreed if Simon merges #118.

- **The Radar page** shows "Your estate is still loading: N of M items are still to be read, so counts may be low until it finishes." above "Needs you", from the newest estate run that didn't fail, while its name says some items are waiting. Each card has a "What it touches" table, whose last column says "In the tenant", "Gone since <day>: not counted", or "Last seen <day>" for a prompt or a loaded estate. The engine works both out (`Get-EstateLoading`, `Format-AssetPresence`; cases in `tests/radar/radar.json`), and the page's copy is checked against the same cases. **The page wasn't uploaded or loaded in a browser when this was written.** Stage 3 of 0.6.0 (23 December 2026) uploaded it to pp-lab, and the browser check of the Overview numbers passed; nobody has yet looked at the loading line or the "What it touches" table in a browser. Proposed: the singular wording ("1 of 1 item is"); "Last seen: not recorded" where there's no date; no line for the demo organisation; no line when the newest run's name has no counts; and that the table lists the items of open exposures only, so a gone item shows there only until matching closes its exposure.
- **The app** lists what is in the tenant under "Estate assets", has a new view "Gone from the tenant" (newest first), and shows "Gone since" on the item's form. Proposed: a filtered view, not the words "In the tenant" in a column, which would need a calculated column.
- **`Test-Install.ps1`** warns when the last estate run couldn't save some items, and when the number waiting has grown every night for a week (eight nights' counts, each higher than the one before; proposed). It says how many wait when some do. In pp-lab: none failed, nothing waiting; 66 pass, 0 warn, 0 fail.
- **Rating waits for the night's matching** (section 7; proposed). The rating flow still starts at 06:30. It first looks for a match run started since midnight UTC, every five minutes for up to two hours, then goes on whether it found one or not. A match run that failed still records its run, so it doesn't hold rating. If it found none, the rating run's gaps start "Rated without tonight's matching", and `Test-Install.ps1` warns. A wait was chosen over a later start because matching took 28 to 34 minutes here and grows with the number of matches, so no fixed time is safe. A night when matching has already ended costs one look-up. Run by hand in pp-lab after the day's matching: the wait took 0.4 seconds and the run succeeded. A night on which it has to wait wasn't run. The flow test `wait-01` failed on a copy without the wait, on a copy that stops when the wait times out, and on copies whose loop or pause condition was changed. A rating run started by hand on a day with no match run waits the two hours: `troubleshooting.md` says to run matching first.
- **Ask Change Radar:** its instructions now say what `crdr_gonesince` means, and to leave gone items out of counts and lists unless asked what has gone. Proposed: that wording, and the new question ask-27. `tests/ask/ask.json` counts only items still in the tenant (ask-14) and asks what has gone (ask-27). **Not imported, published or scored:** the replies come from the Copilot Studio test chat, with someone at the screen.
- **Scripts:** `Show-EstateCoverage.ps1` lists gone items and fails if one is marked as gone while the inventory has it; `Test-SolutionParity.ps1` reports gone items and any still in a solution; `Test-RadarParity.ps1` prints the "still loading" line. In pp-lab: covered, parity, and no line. `Test-EstateParity.ps1` and `Test-ExposureParity.ps1` also passed.
- **The real flow's inventory requests, timed** from its run history (19 to 22 December, pp-lab's tenant of about 170 items): 33 page requests a night, 0.80 to 0.91 seconds each on average and 3.43 at most, 26 to 30 seconds in all; the count request took 1.7 to 2.9 seconds. None failed. This tenant is small, so each part needs only a page or two: it doesn't show how long a page of a large tenant takes.
- **A night that compares a copy longer than 131,072 characters** (22 December, 200 made-up items, one with 2,000 operations): the first night saved all 200 in 3 min 28 s, one with a copy of 154,385 characters (a different run from the 10,000-item night's 154,395 above, so a different copy). The same night again read 200 and saved none in 38 seconds, and that row wasn't written again. Every row agreed with the engine after each. So the limit applies to neither the save nor the comparison.
- **The removal, with smaller requests** (the fix is in #119, which merges before #118): 200 items went in one run of 46 seconds, and its plan then found nothing left. That is its only real run so far; 10,000 items haven't been tried with it.
- **The registry's `lastSeen`** (section 4) isn't built. It waits for the registry's host, which ADR 0032 hasn't decided.

**Not built yet:** the load test's results at 50,000 items (section 7), matching with many matches, the registry's `lastSeen`, a night on which rating has to wait, the Radar page's upload and a look at it in a browser, Ask Change Radar's import and scoring, and the documents' full read for the release (stage 5 of the plan). That read includes three documents that don't yet mention items that have gone or the wait: `docs/governance/data-protection.md` (what is kept about an item), `docs/reference/technical-reference.md` (generated from the unpacked solutions, so it follows the next export) and `docs/architecture.md` (the nightly chain). Also left: the page's "What it touches" table shows an environment's name without its type, where the mock-up shows both; and `Test-RadarParity.ps1` reads seven days of estate runs, where the page reads the newest 500 runs of every collector (about three and a half days here), which gives the same newest run unless the estate flow hasn't run for longer than that.

**Note, 24 December 2026:** two items in the list above have moved on. The Radar page was uploaded to pp-lab on 23 December 2026 (`solutions/design/pages/radar-home/workflow-log.md`), and `docs/reference/technical-reference.md`, regenerated after the exports since, lists the item's `crdr_lastseen` and `crdr_gonesince` columns. The rest of the list was not re-checked for this note.

**Note, 24 December 2026: the registry's `lastSeen` (ADR 0046).** Claude's note, added in #152. Nothing here is built.

- **What ADR 0046 changes.** Section 4 has the registry's `lastSeen` become "the last complete run for an item that's there". ADR 0046 (publishing assets and proposed links to the tenant registry of ADR 0032) departs from that in its item 3.
  - For an item that's still there, the registry's `lastSeen` would be refreshed about weekly, not after every complete run. The refresh is spread across the nights, about a seventh of the items each night, with its own share of the publish run's limit.
  - Why: writing it every night for every item would cost a flow action for each, which this ADR was written to stop.
  - So the registry's `lastSeen` can be a week behind for an item that's there, and more while a first publish is still under way.
  - An item that has gone gets its final `lastSeen` once, and one that comes back is written the night it is found.
  - The week and the share are starting figures, for that build's test to set.
- **What Simon agreed.** ADR 0046 is agreed as a design: he merged its pull request 148 on 24 December 2026 ("merge 148"). Its merge line said "Merging agrees to no build, no permission, no write to any registry and no release. It agrees to these choices as a design", and named this choice: "the registry's `lastSeen` is refreshed about weekly for an asset that's still there, not nightly as ADR 0040 (estate at scale) has it". ADR 0046 is held back from the public repository, because it names designs that aren't public.
- **What doesn't change:** `crdr_lastseen` and `crdr_gonesince` in Change Radar's own tables, and everything built for 0.6.0.
- **"It waits for the registry's host, which ADR 0032 hasn't decided"** (the list above) has been overtaken. The registry now has a host (ADR 0045, "What has changed since ADR 0032", checked on 24 December 2026; ADR 0032 has an addendum of the same date). The registry's `lastSeen` still isn't built: it now waits for ADR 0046's publish step, which isn't built and needs Simon's yes to build.

Proposed (not Simon's), each "Proposed; agreed if Simon merges #152", which agrees to no build and no release: the wording and place of these two notes. The status line is untouched.
