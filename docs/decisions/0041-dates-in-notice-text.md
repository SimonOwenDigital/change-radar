# 0041: Show the date a notice gives in its text

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0041-dates-in-notice-text) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0041-dates-in-notice-text)

Date: 2026-12-17. Status: **Accepted.** Written as a design, and built for 0.6.0: see "Built so far" at the end. Simon asked for this record and its mock-up on 17 December 2026 ("yes to the decision record and mock-up"). The choices below were Claude's. He agreed the six named in the merge request by having it merged the same day ("merge 107 and 108", then "yes, merge 107 and 108 yourself"; recorded on the pull request). Other details are Claude's and can change in the build.

Mock-up, with invented notices: [0041-date-in-text.html](mockups/0041-date-in-text.html). Expected cases: [`tests/dates/text-dates.json`](../../tests/dates/text-dates.json).

## Context

Microsoft moved the retirement of the old scheduled prompts in Microsoft 365 Copilot from 31 December 2026 to [25 January 2027](https://learn.microsoft.com/copilot/manage/scheduled-prompts). The Message Center notice gave the new date in its text. Its "action required by" field stayed at 31 December, so that's the only date Change Radar showed.

It isn't one notice. Change Radar takes the key date of a Message Center notice from that field or, if it's empty, from the **publish date** (ADR 0007). In the development environment on 17 December 2026:

| Notices | Count |
|---|---|
| All | 289 |
| With an "action required by" date | 9 |
| Dated by when they were published | 280 |

A notice with no action date counts as landed the day after it's published (ADR 0012), even if it announces a retirement months ahead.

**What a fixed rule finds** (the rule in decision 1, tried read-only on the same 289 notices):
- 19 notices have a date still to come, written in full, that's later than their key date.
- The rule picks 13 of them: scheduled prompts, and 12 that count as landed today.
- The 6 it leaves are four release dates, a rollout date and a period when dates may display wrongly. None of the six is a deadline.
- Of the 13, one is arguable: the date a retirement is expected to finish, when it began in October.
- In another of the 13, a retirement in three stages, the rule finds the first and last stage but misses the middle one, because of its wording.

This isn't an independent test: the words were chosen while looking at these notices, and Claude judged the results. Dates already past weren't checked.

## Decision

1. **Find the date with a fixed rule, not AI,** for Message Center notices only. The rule reads the readable summary one sentence at a time. A sentence ends at a full stop and a space, or at a line break, and a leading bullet is dropped. A date counts when all of these are true:
   - it's written in full, as Microsoft writes it: `March 9, 2027`;
   - it's later than the key date, and at most 1,095 days (about three years) after today;
   - its sentence holds an **ending word** (retire, retiring, deprecat…, no longer, end of support, end of availability, stop working, will stop, be removed, be deleted, be disabled, be turned off, unavailable), or has "before", "prior to" or "until" directly in front of the date;
   - its sentence holds none of the **words to skip** (rollout, roll out, rolls out, rolled out, rolling out, general availability, public preview, complete by, no longer need).

   Words match in any case.
2. **If several dates count, use the next one still to come.** When it passes, the next takes over. When all have passed, the last one stays, so the notice lands on that day and not on the day it was published.
3. **Store it beside the key date,** in two new columns on the signal: the date (`crdr_textdate`) and the first sentence that counts for it (`crdr_textdatesource`). Microsoft's own date is never changed. If an updated notice no longer gives a date, both are cleared.
4. **Show both dates, and say where the second came from:**
   - with an action date: "Action required by 29 December 2026. The text also gives 19 February 2027.";
   - without one: "Published 2 December 2026. The text gives 12 January 2027."

   Nothing calls the second date a deadline, because a rule found it and a person should read the notice. The sentence is shown on the signal's form. The rating, watch list and deadline alerts get the same line in their Teams cards and emails.
5. **On the Radar page, place a notice by the date that matters next** (its placement date): Microsoft's action date until it passes, then the date in the text if there is one, otherwise the key date, as today.
6. **Change only where a notice is shown. What gets rated, what counts as a deadline and when alerts are sent stay on the key date** until the rule has run for a month and its picks have been checked:

   | Uses the placement date | Stays on the key date |
   |---|---|
   | Overview radar, priority matrix and "What lands when" | The headline's "The next deadline is…" |
   | The outcome lists and their time range, except "Needs you" | "Needs you" and "Action due" on Keep running and Home |
   | The Retiring count, and whether a notice shows as Retiring or Shipped | A solution's next deadline |
   | The 90-day window in Patterns | Ratings, and Now, Imminent and Future |
   | | When deadline alerts are sent, and every event |
   | | Ask Change Radar's answers, and the app's signal views |

   So once the action date has passed, the scheduled prompts notice sits under 25 January with its Action badge, but it isn't listed under "Needs you", as action due or as the next deadline. If it has an exposure to review, it stays under "Needs you" whatever its date.

## Alternatives

- **Ask the rating prompt for the date.** It would read "mid-January" as well. But it costs credits for each new or changed notice, and it can give a date that isn't there. It stays an option for what the rule misses.
- **Replace the key date.** Simpler to show, but it hides Microsoft's own date, and a wrong pick would move ratings and alerts.
- **Use the notice's end date.** Microsoft sets one on every notice, but for scheduled prompts it's 1 March 2027, which isn't the retirement date.
- **Show every date in the text.** Nothing is missed, but the reader has to work out which matters. Of the 24 later dates in the 19 notices, 6 are release or rollout dates.

## What it doesn't cover

- **Dates not written in full:** "mid-January", "early 2027", "January 2027", or day first.
- **Wording outside the lists.** If that's a notice's only date, it looks as it does today. If it's one stage of several, a later stage shows as the next date.
- **Text past the first 20,000 characters** of a notice, formatting included. Change Radar doesn't keep it.
- **Lists.** The first bullet is often joined to the line that opens the list, so an ending word there counts for that bullet but not for the ones below it.
- **"No longer needed"** is skipped along with "no longer need", and the whole sentence with it, even if it also has a "before" date.
- **Abbreviations such as "e.g."** end a sentence early, so the stored sentence can start part way through.
- **A wrong pick** is possible. The sentence is shown so that it can be seen.
- **A moved date raises no event of its own.** For a watched notice whose text is all that changed, the card still says only "wording".
- **Roadmap items, feeds and service health** keep the dates they have.

## Consequences

- **Core:**
  - two columns, and the signal's form;
  - the readable-summary flow, which finds the date when a notice is new or changed;
  - the daily horizon flow, which runs the rule again for notices whose stored date has passed. It has to read their text to do that, which it doesn't today;
  - the Radar page.
- **Engine:** a function for the rule, the Radar and Outcomes modules for the placement date, and the checks that compare them with the page: the parity scripts and the browser tests' `oracle.ps1`.
- **Handlers:** one line on the cards and emails in decision 4.
- **Flows have no pattern matching.** The rule is written so that a flow can run it: make the list of dates in the allowed range, as text, and keep those the notice contains. That hasn't been tried in a flow. Its cost and time get measured first, in the development environment.
- **The readable summary needs a small fix too.** It keeps the contents of a notice's style block, which would show up in the sentence for one of the 13.
- **Order of work:** the engine function that passes the cases, then the flows, then the page and the cards. Existing notices are filled in once.
- **Documents:** `spec.md`, `architecture.md`, the user guide and the technical reference.

## Done when

In pp-lab:
- a notice with an action date and a later date in its text shows both, and its form shows the sentence;
- a notice the rule picks, with no action date still to come, sits under the date in its text and not under Landed;
- the flow and the engine agree on every stored Message Center notice;
- no rating, horizon or alert time has changed because of it.

## Built so far (Claude's note, 2026-12-22; it can change)

This note records what the 0.6 build made and the details the build settled. The details are Claude's proposals, not Simon's decisions.

- **Built:** the rule (`Get-TextDate` in `engine/ChangeRadar.Text.psm1`), the placement date in the Radar and Outcomes modules, the line that shows both dates, the two columns (`crdr_textdate`, `crdr_textdatesource`), the rule in the Readable summary flow and again in the daily horizon flow for stored dates that have passed, the line on rating, deadline and watch list cards and emails, the two fields on the signal's form, the style block fix, and the Radar page.
- **Tested in memory:** both flows give the expected date and sentence on every case (`engine/Invoke-DateFlowTests.ps1`), and the page's placement matches the engine's (`Test-RadarPageParity.mjs`).
- **In pp-lab, 22 December 2026:**
  - `setup/dev/Test-TextDates.ps1` compares each stored date and sentence with the engine's, and with `-Fill` starts the Readable summary flow for the notices that differ, by writing each one's key date again unchanged. That is the one-off fill.
  - Of 294 Message Center notices, the engine finds a date in the text of 32. After the fill, all 294 match.
  - One notice failed first. A line one character long (a bullet with nothing after it) stopped the flow: the real flow engine refuses `substring()` that starts at the end of a text, and the repo's flow emulator allowed it. The flow no longer asks for that, the emulator is now as strict, and case `date-34` covers it.
  - A Readable summary run took 0.3 to 0.5 seconds and 16 actions for a notice. The daily horizon flow, run by hand with stored dates to look at again, took 6.4 seconds; its nightly runs before took 0.7 to 1.2 seconds.
  - The fills raised no events. Ratings and alert times weren't compared before and after.
- **Not built yet:** `Test-RadarParity.ps1` for the placement date and most of the documents. Stage 3 of 0.6.0 (23 December 2026) uploaded the page to pp-lab and changed the browser tests' `oracle.ps1` to place notices by the placement date; the browser check of the Overview numbers then passed (12 months: 127 changes on the synthetic estate). The oracle also uses the placement date for past regulatory items, as decision 6 says, where the page still uses the key date (the second gap below); the two agree today only because regulatory items have no date in the text. Two gaps against decision 6: the older item list is still ordered by the key date, then title; and on Obligations the regulatory "past" filter and its order use the key date (regulatory items have no date in the text, so nothing shows differently today). A fill for an installed environment wasn't written then: `Test-TextDates.ps1` is a development script. Stage 3 of 0.6.0 (23 December 2026) added `setup/Update-TextDates.ps1`, which does the same fill for an installer (plan by default, `-Apply` to start the flow); its plan was run in pp-lab, where nothing was left to fill, and its `-Apply` is first used in the upgrade trial.
- **Proposed details:**
  - A notice with no key date isn't read. A key date that carries a time is read as its UTC day.
  - A bullet with no space after it is dropped too. A style block that never closes keeps its text.
  - The Readable summary flow also runs when the key date is written, because the rule depends on it.
  - The flow reads at most 100,000 pairs of date and sentence for one notice.
  - The sentence column holds 4,000 characters.
  - On the page, the item card shows the placement date with the both-dates line under the title. The table view shows the placement date without the line. On an alert's Teams card, the both-dates line is a text block under "why".
  - The daily horizon flow looks again, every night, at every Message Center notice whose stored date has passed. By decision 2 a passed date stays, so that set only grows; in pp-lab it took 6.4 seconds.
  - The Readable summary flow writes the two columns on every summary it writes, for every source, empty where the rule doesn't apply.
  - A style block is found by `<style` in lower case only, in the engine and the flow alike.
  - Labels on the signal's form: "Date in the text" and "Sentence the date came from".
