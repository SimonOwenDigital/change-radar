# 0044: Say when a table feed runs and reads nothing

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0044-table-feed-reads-nothing) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0044-table-feed-reads-nothing)

Date: 2026-12-23. Status: **Agreed as a design:** Simon, 23 December 2026: "merge 131, merge 132", after a merge request that named its choices and said that merging agrees to them "as a design, not to building it or to a release"; recorded on the pull request. (Until then this read "Proposed; agreed if Simon merges #132".) Design only: nothing is built, and nothing here is in 0.6.0. Simon asked for this to be drafted on 23 December 2026 ("draft the top 3", of the improvements in the stage 4 agent retro); every choice below is Claude's. No release is named: when it is built is Simon's to decide, and merging doesn't decide it.

## Context

Feed `ML-CSM` read nothing in scope from 16 to 23 December 2026. Microsoft had split the page's one retirements table into three and renamed its date column. Every morning's run succeeded, recorded no gap, and told nobody. It was found by the 0.6.0 upgrade trial (install test log, run 7, finding 4), not by the product.

ADR 0039 says when a source stops. It already counts a run as not good when its gaps say `page shape changed`, and it lists as not covered "a source that runs but returns too little". This is that case, for Learn table feeds.

What exists today, read from `engine/ChangeRadar.Feeds.psm1` (`Get-LifecycleSignals`) and `solutions/design/flows/New-CollectorFlows.ps1` (the Learn tables flow) on 23 December 2026:

- **The page hasn't changed since the last run:** the flow reads no tables. The run is named `unchanged`, carries no count, and is good.
- **No table has the profile's headers:** the engine and the flow both record `page shape changed: no table with headers ...`. The feed's marker isn't moved on, so the page is read again next run, and "Check sources" (ADR 0039) reports the feed as stopped after `source_stopped_hours`.
- **A table has the headers but its date column can't be found** (the `ML-CSM` case: the profile's `requires` didn't name the date column): the engine records `unreadable date '' for '<model>'` for each row. The flow gives each row a date in 1900, treats it as long retired and drops it, with no gap. Neither says `page shape changed`, so the run is good and the marker moves on.
- **A table matches and every row is read, but none is in scope:** no gap, in either. This is right when a page really has nothing due.
- **The in-scope count** is kept only as text in the run's name ("in scope N, new or changed N"), and only on runs that read the page. The run's item count holds new-or-changed, not in-scope. Collection runs can be removed by retention.
- ADR 0013's addendum of 23 December lists three limits left after 0.6.0's fix: a model in two matching tables; a date taken from a heading when several tables match; and the date column above.

## Decision

1. **A matched table with a column missing is a changed page.** When a table has the profile's headers but the profile's model column, or its date column (unless the profile takes its date from a heading), isn't among them, the engine and the flow each record one gap for that table: `page shape changed: no column '<name>' in a table with headers ...`. That table's rows are not read; other matching tables are. Because the gap begins `page shape changed`, the existing rules apply with no change to them: the marker stays, the run isn't good, and "Check sources" reports the feed as stopped. The engine's per-row `unreadable date` gap stays for a row whose date cell is there but can't be parsed.
2. **A table feed that drops to nothing is a changed page too.** The feed's row gains one column, the in-scope count of the last run that read the page, succeeded, and recorded no `page shape changed` gap. A run that doesn't read the page (`unchanged`), or that fails, leaves it alone. When a run reads the page, records no gap of its own for any table (a missing table, item 1, or `no date in the heading before the table`), reads no row in scope, and the stored count is 1 or more, it records `page shape changed: nothing in scope (N when last read)` and leaves the stored count as it is. So the marker stays, the page is read again each run, and the gap repeats until a run reads at least one row or an admin accepts the empty page (item 3). A feed whose stored count is empty or 0 is not flagged: that covers a feed that has never read a row. On an existing install the count starts empty and would stay empty until each page next changed, so a page that emptied at its first change after the upgrade would go unflagged. The upgrade steps therefore clear the marker of every Learn tables feed once, so the first run after the upgrade reads each page and stores its count.
3. **An admin can accept an empty page** by setting the stored count to 0, through a new switch on `setup/Import-Feeds.ps1` that names the feed. The next run then reads nothing, finds 0 stored, and is good. Clearing the marker doesn't accept anything, and nor does a profile change: after either, the page is read again and judged against the stored count as before.
4. **The flow takes a repeated model once,** as the engine does and as the Learn sections flow already does: the first row in page order wins (ADR 0013 addendum, limit 1).
5. **A date taken from a heading belongs to its own table.** This is for a profile entry with `dateFrom: heading`. With a `headingPrefix` (`ML-PR`), the engine today reads the first place the prefix appears on the page and the flow the last, whatever the table; without one, the engine reads the nearest heading before the table and the flow has no such path. Proposed for both: with a prefix, each table takes the date from the nearest place the prefix appears before that table; without one, from the nearest heading before it (limit 2).
6. **Cases first** (`CLAUDE.md`): engine cases and flow cases for each of items 1, 2, 4 and 5, each shown to fail on the code as it is now, before the change. `feed-51` (the old `ML-CSM` page) changes from ten per-row gaps to one `page shape changed` gap, from item 1 alone: item 2 doesn't apply to a run that item 1 has already marked.
7. **No new table, event, screen, role or setting; one new column.** The column in item 2 is on the feed table; which roles read and write it is checked against the records when it is built (Consequences). A feed reported this way appears on the stopped-source card, email and page line that ADR 0039 already gives, with the gap as its latest error.

## Alternatives

- **Leave it to the release trial.** That is how this was found, a week late, and only because a release happened to be due.
- **Flag any feed with nothing in scope for some days,** whatever it read before. Simpler to say, but most feeds are quiet for weeks at a time; the card would be ignored.
- **A separate "reads too little" event.** More exact, but a second kind of health alert for one case; ADR 0039's one card already says which source and why.
- **Only item 1.** It would have caught `ML-CSM`, whose date column was renamed. It would not catch a page whose tables keep their headers but move their rows elsewhere.
- **Read the last count from the collection runs,** with no new column. No schema change, but the count is text in a run's name, most runs are `unchanged` and carry none, and retention can remove the run that had it.
- **Accept an empty page by clearing the marker.** It needs no new switch, but the next run would read nothing again and flag it again, and a profile change, which also clears the marker, would count as acceptance.

## What it doesn't cover

- **Other feed kinds.** Web page sections and the licensing guide record their gap once and then look healthy (ADR 0039, "What it doesn't cover"). RSS and Learn sections feeds aren't changed here.
- **A page that drops from many rows to a few.** Only a drop to none is flagged.
- **A feed that has never read a row,** such as one switched on against a page that was already unreadable.
- **A table whose headers change so that it no longer matches while another still does.** The other table is read and nothing is flagged.
- **A date cell that is there but can't be parsed, in the flow.** The engine records a gap for the row; what the flow does was not examined for this record.
- **Columns other than model and date** (status, replacement). A profile that names one the page no longer has reads the rows without it, as now.

## Consequences

- **Core:** the Learn tables flow changes (generated, then exported) and the feed table gains a column, so this needs a build and a schema change (`solutions/design/schema.json`). **Engine:** `Get-LifecycleSignals`. **Tests:** feed, model and flow cases, and the feed parity script if it compares the new column. **Setup:** `Import-Feeds.ps1` gains the switch in item 3, and a way to clear every Learn tables feed's marker once on upgrade (item 2), which `install.md`'s upgrade steps then name. **Docs:** `add-a-signal-source.md`, `troubleshooting.md` and `operate/tuning.md` say what the new gaps mean and how to accept an empty page; when this is built, ADR 0039 gets a short addendum narrowing "a source that runs but returns too little", as ADR 0040 added one.
- **A false alarm is possible:** a page whose last retirement passes out of scope is reported as stopped until an admin accepts it. The card's wording for it should say "read nothing" and not "failed".
- **The one-off clear on upgrade has three effects the build must settle or say** (from this record's review, 23 December 2026):
  - a page that is already empty, or already unreadable in a way item 1 doesn't catch, stores 0 at that first run and isn't flagged until it reads a row: it is the "never read a row" case under "What it doesn't cover";
  - the first run also applies items 4 and 5 to rows already held. A held row whose date they change keeps its key while the page is unchanged; whether it is updated then, or left until the page next changes, is decided when it is built, with a case for it;
  - a feed whose profile already lacks a model or date column records `page shape changed` at once, and is reported as stopped 48 hours later. The upgrade steps warn that such cards can arrive in the first days.

  What else an empty marker changes in the tables flow on that run was not checked for this record.
- **The role check applies when it is built** (`CLAUDE.md`, "Check a role or permission change against the record"): the new column must give no role anything the records don't.

## Open questions

None is put to Simon as a question: each choice above has a recommendation and is carried by the merge. The one he is most likely to want to decide himself is item 2 (whether to flag a drop to nothing at all, given the false alarm). When to build it is left to him and is not asked here.
