# 0043: Say when nothing is affected any more

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0043-nothing-affected-any-more) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0043-nothing-affected-any-more)

Date: 2026-12-22. Status: **Agreed, for the choices its merge request named:** Simon merged #116 on 22 December 2026 ("merged 116 and 434, start the 0.6 build"). The request, recorded on that pull request, named this record's fixed wording for each way an item closes, with the earlier texts kept folded, and no "Not yet reviewed" label on fixed text, which is the second option in the third open question below. The message that carried the request also said that this record's open questions stay open, so all three stayed open, and whether the third was closed was Simon's to say. He has since said: on 24 December 2026 he was shown the recommendation "**ADR 0043's third open question (your 10):** I recommend closing it as built and as the mock-up you agreed draws it. The fixed "nothing affected" text shows "Fixed text from Change Radar, not AI" and no "Not yet reviewed". The earlier "Reviewed by" stays under "Earlier assessment".", with three others, and answered "yes to all four recommendations" (recorded on #139). So the third question is closed; the first two are still open. The other choices below are Claude's. (Until then this read "Proposed; agreed if Simon merges #116".) Written as a design, and built for 0.6.0: see "Built so far" at the end. When it was written the roadmap planned this for 0.6, "not yet designed", and the 0.6.0 release plan (#115) put this record with the 0.6 mock-ups. Mock-up: [0.6-mockups.html](mockups/0.6-mockups.html), section 1, the third item ("Nothing is affected now").

## Context

The rating is worked out by rules. In the assess flow, the engine writes the estate summary (`Get-ExposureSummary`, saved as `crdr_exposuresummary`), and the AI writes the rationale and the recommended action (ADR 0010). Only exposures with status New or Confirmed count; Dismissed and No longer matches don't (ADR 0010). An exposure becomes No longer matches when the matching flow stops matching it, which includes an item that has gone from the tenant (ADRs 0009 and 0040).

When a signal's last counted exposure closes, the rating drops to None with 0 affected, but the rationale and the recommended action still describe the problem as it was. So a problem that has been dealt with can still read as open.

## Decision

1. **When a signal has no counted exposures left, and had some at its last assessment, the assess flow writes the three texts itself, without calling the AI:**
   - **Estate summary:** one sentence on what is left, and one on how the last ones closed, with the date:
     - all No longer matches (changed, or gone from the tenant): "Nothing in your estate is affected now. The last affected item stopped matching on 18 December 2026.";
     - all Dismissed: "Nothing in your estate counts as affected now. The last affected item was dismissed on 18 December 2026.";
     - some of each: "Nothing in your estate counts as affected now. The last affected items were dismissed or stopped matching; the last on 18 December 2026."
   - **Rationale:** "Rated None because nothing in your estate is affected now." When any exposure was dismissed: "Rated None because nothing in your estate counts as affected now."
   - **Recommended action:** "No action needed now."
2. **A dismissal doesn't mean the problem was fixed.** So when any exposure was dismissed, the words say only that nothing counts as affected now; the dismissal's reason (for example "Owner accepts the risk") stays in the decision log and on the item, as it does today.
3. **The earlier texts are kept,** with their date, and shown folded under "Earlier assessment" on the page. Cards and the digest show only the new texts.
4. **An override still wins.** If someone has overridden the rating (ADR 0033), the overridden rating stays, and the page says the rules now give None. The fixed texts are still written, so the override can be reviewed.
5. **If an exposure counts again later** (a new match, or one set back to New), the signal is rated again in the usual way, and the AI writes new texts.
6. **No new alert.** A signal that reaches "nothing affected" leaves Needs you and stays findable, as other items rated None do. A watched signal raises no card for it either: ADR 0015 says a new rating on a watched signal is not yet a watch card.

## Open questions (for the build, or for Simon with the mock-up)

- **Assignment:** if the item was assigned (ADR 0042), does reaching "nothing affected" close the assignment, or leave it for the assignee to close? The mock-up leaves it open and shows it.
- **Planner task:** if the handler made a task, is it left alone (ADR 0042 says the handler never deletes one), or marked complete?
- **Reviewed by:** the earlier "Reviewed by" belongs to the earlier assessment. Should the new texts show "Not yet reviewed", as AI texts do before a decision (ADR 0042), or nothing, since they are fixed text, not AI? The mock-up proposes the second: it shows the earlier "Reviewed by" under "Earlier assessment", and labels the new texts as fixed text. **Closed, 24 December 2026:** the second. Simon answered "yes to all four recommendations". The third, as first shown to him, was to close this question "as built and as the mock-up you agreed draws it" (in full in the status line above); the message he answered restated it as "ADR 0043's third question closed as built, with no "Not yet reviewed" on fixed text". Both are recorded on #139. The fixed texts show "Fixed text from Change Radar, not AI" and no "Not yet reviewed"; the earlier "Reviewed by" stays under "Earlier assessment".

## Alternatives

- **Ask the AI to rate it again with 0 affected:** left out. It costs AI credits for every closed signal, and the AI can still describe an impact that no longer exists.
- **Clear the texts:** left out. It loses the history, and an empty summary looks like a fault.
- **Leave the texts as they are, with a badge:** left out. The old text still reads as open in cards and the digest, where a badge is easy to miss.

## Consequences

- **Engine:** `Get-ExposureSummary` gains the "nothing affected" case and its three wordings, and `Test-AssessmentParity.ps1` gains matching cases, so the flow and the engine still agree.
- **Assess flow:** one more branch before the AI call, for signals that had counted exposures at their last assessment and have none now. The earlier texts need somewhere to live: either columns on the assessment, or the assessment kept and a new one written. This is chosen in the build, whichever keeps the history simpler.
- No AI credits are spent on signals that reach "nothing affected".
- The words are fixed text, so they need translating like the rest of the page, not like AI output.

## Done when

- The mock-up's wording is agreed with Simon: done (Simon, 22 December 2026: "mock-up agreed"). Of the open questions above, the third was closed on 24 December 2026; the first two are still to be answered.
- In pp-lab: closing a signal's last counted exposure, each way, gives the texts above, with the earlier ones kept; an override stays; an exposure that counts again gives a fresh rating. Positive and negative cases are in `tests/` before the rule is written.

## Built so far (Claude's note)

Added with release 0.6.0, stage 2, part 2.3. This section records what was built and the choices made in building it. It changes nothing above: the decision, its status and its open questions are as they were. (Since then the third open question has been closed, on 24 December 2026: see the status line. The notes below that call it open were written before that.)

**Built.**

- **Cases first:** `tests/assessment/nothing-affected.json` (when the texts are written, the three wordings and their date, and what the page says).
- **Engine:** `Test-NothingAffected`, `Get-NothingAffectedTexts` and `Get-FixedTextView` in `engine/ChangeRadar.Assessment.psm1`.
- **Assess flow:** where a signal has an assessment and nothing counts now, one more branch (`Was_affected`). If the assessment still counts affected items, the flow reads the earlier texts, finds the newest Dismissed and the newest No longer matches exposure, writes the three texts and keeps the earlier ones. It calls no prompt. Otherwise it clears the counts as before and writes no text.
- **Page:** a change with fixed text shows the three texts, the label "Fixed text from Change Radar, not AI", the note when a person's rating still stands, and "Earlier assessment" folded under it, with the earlier rating, texts, review and assignment.
- **Cards:** a rating card for such a change says "Fixed text from Change Radar, not AI".
- **Checks:** `engine/Invoke-AssessFlowTests.ps1` runs the flow's own expressions on the cases. `setup/dev/Test-AssessmentParity.ps1` gained the matching check for an environment. Run in the dev environment on 22 December 2026, it agreed on all 31 assessments there, none of which has fixed text yet.

**Not built here, and not proven:**

- **The new branch has not run in an environment.** The assess flow was deployed to the dev environment (22 December 2026) but had not run there when this was written, so "Done when" is not met: closing a signal's last counted exposure each way, an override staying, and a fresh rating when an exposure counts again are still to be shown in the development environment.
- **The first two open questions above are not decided.** What was built for each is listed below as a proposal. The third ("Reviewed by") was not decided when this was built; Simon closed it on 24 December 2026, as built (status line).
- **Assessments already at None with 0 affected before 0.6 keep their old texts.** The flow writes the fixed texts only when the assessment still counts affected items (decision 1: "had some at its last assessment"). Simon, 23 December 2026, asked to choose between "Leave their old texts in 0.6.0 and say so in the upgrade notes" and "Add a one-off upgrade step that rewrites them with the fixed "nothing is affected now" texts": "leave the old texts" (the question in full is on #129). `install.md`'s Upgrade section says so.
- **The digest** was not changed in 0.6.0. A rating that drops to None still raises the "assessment rated" event it raised before 0.6. The High or Critical cards are not sent for it. Whether the weekly digest should list it (decision 6: "No new alert") is not decided or tested. From 0.6.1, when the digest does list such a rating, its line reads "Fixed text from Change Radar, not AI" and says nothing about who acts or an assignment (ADR 0042's note, "Items 1 to 3 in the weekly digest", proposals 4 and 6); showing no "Not yet reviewed" there follows the third question's answer; saying nothing about who acts or an assignment is still a proposal, and answers neither of the first two questions. **Since replaced (Claude's note, 24 December 2026):** a later build, in #149, takes the "New or changed ratings" block out of the digest, so a rating that drops to None adds no line there; the digest's "Needs you" block lists a change with fixed text only if something of it is still open, which should not happen (ADR 0042, "Addendum, 24 December 2026: the digest laid out as the mock-up draws it", proposal 16). Whether the digest should list such a rating is still not decided.
- **Translation** of the fixed texts is not built: the flow writes them in English.

**Proposed (not Simon's).** Each is proposed; agreed if Simon merges #122.

1. **The earlier texts live in columns on the assessment** (`earlierimpact`, `earliersummary`, `earlierrationale`, `earlieraction`, `earlierassessedon`), not in a second assessment. One assessment per signal and estate stays true, which the page, the cards and the checks rely on.
2. **Fixed text is marked by the assessment's `model` column,** which holds "Change Radar: nothing affected" in place of the prompt's name.
3. **The date is when the newest closed exposure was last changed** (`modifiedon`), in UTC. Any later edit to that row would move the date; this is unproven in an environment.
4. **If no closed exposure can be found,** the summary is the first sentence alone: "Nothing in your estate is affected now."
5. **The wording lives in its own engine function,** `Get-NothingAffectedTexts`, not in `Get-ExposureSummary` as "Consequences" says. `Get-ExposureSummary` describes what counts and is sent to the prompt; these texts describe what has closed and are never sent.
6. **The override note** reads: "A person changed this rating to Medium, and that still stands. The rules now give None, because nothing in your estate is affected now."
7. **"Earlier assessment" shows** the earlier rating, rationale and recommended action, with its date. The earlier estate summary is kept in the table and not shown, as on other changes.
8. **When the change is rated again** (decision 5), the earlier columns are left as they are and no longer shown.
9. **Open question, assignment:** left open and shown under "Earlier assessment", as the mock-up does. The change no longer counts in "Waiting for you" (ADR 0042's note, item 1, proposal 2).
10. **Open question, Planner task:** nothing is done to a task. See ADR 0042's note on part 2.5.
11. **Open question, "Reviewed by":** the fixed texts show "Fixed text from Change Radar, not AI" and no "Not yet reviewed"; the review that was showing moves under "Earlier assessment". This is the mock-up's proposal. No longer only a proposal: Simon closed the question this way on 24 December 2026 (status line).
12. **"Who acts" is cleared** when the fixed texts are written, as the mock-up's fixed-text item shows none. The earlier value is not kept.
13. **"Assessed on" becomes the time the fixed texts were written;** the earlier date is kept in `earlierassessedon`.
