# 0030: User journeys and the shape of the Radar page

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0030-user-journeys) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0030-user-journeys)

Date: 2026-11-30. Status: **Accepted** (Simon, 2026-12-07), with the shape replaced by ADR 0031's outcome navigation; see "Simon's decisions (2026-12-07)". Draft by Claude for Simon to react to; clickable mock-ups reviewed outside the repo. Builds on ADR 0029 (visual patterns) and touches ADR 0021 (delegating to solution owners, proposed).

## Context

Simon, 2026-11-30: "I'm conscious that the Radar page is already quite long … I think I need to also think about the holistic user experience, user journey, and ways of working, and not just UI." And: "I expect the main user to initially be the Platform Admin."

**Eight sections in one scroll.** The Radar page has a summary, priority matrix, What lands when, By solution, Patterns across the items, Imminent, the estate, and Regulatory change. They serve four roles and two time frames, so every visit means scrolling past what isn't for you.

**The routines already exist.** User guide section 2 defines them: the platform owner's 10 minutes each day and 20 minutes each Monday, the solution owner "when told", and leadership weekly. Most of them **start in Teams** (a card or the Monday digest), not on the page.

**Three sections overlap.** The priority matrix, What lands when and Imminent all answer one question: what's coming, and how much does it matter? ADR 0029's Chart + agenda answers it in one place.

## Two roles: Platform Admin and CoE Lead

In a small organisation they're the same person on different days. In a larger one they're two people who need different things from Change Radar.

| | **Platform Admin** (main user at first) | **CoE Lead** | **Governance and compliance** (security, privacy, compliance, risk) | **Architect** (enterprise or solution) |
|---|---|---|---|---|
| **Job** | Keeps the platform running and safe: environments, connectors, DLP, capacity, licences, incidents | Shapes how the organisation uses the platform: standards, makers, adoption, roadmap, value | Gives assurance that the platform stays within the organisation's controls and obligations | Sets technical direction: reference architecture, patterns, integration, data, ALM and environment strategy |
| **Horizon** | Today to the next few weeks | The next quarter and beyond | Review cycles and audits, and anything that shifts risk | 6 to 18 months: the roadmap |
| **Question to Change Radar** | "What needs me now, and what breaks if I do nothing?" | "What's coming, what does it mean for our makers and plans, and who needs telling?" | "What changes our security, data protection or AI risk, or our obligations, and can we show we responded?" | "Which changes affect our patterns and standards, what should we adopt, trial or move away from, and where is our technical debt?" |
| **Acts by** | Triage: confirm, dismiss, override; changing settings; telling a solution's owner | Planning and telling: guidance to makers, standards updates, briefing leadership, budget (credits, licensing) | Assessing risk, asking for a setting to be changed (for example, opting out of an on-by-default feature), gathering evidence for audits | Updating standards and reference architecture, planning migrations, placing capabilities on the technology radar |
| **Rhythm** | Daily, triggered by cards | Weekly or monthly, triggered by the digest | Periodic reviews, audit requests, or an alert in their area | Design reviews, roadmap planning, standards updates |
| **Lives in** | **Now**, cards, the review queue | **Coming**, **Bigger picture**, the digest | **Bigger picture** (risk posture, regulatory change, evidence of response), **Coming** stacked by risk area | **Coming** over 12 months by architecture area, with lifecycle (preview, GA, retiring); **Bigger picture**: technical debt, technology radar |
| **Regulatory change** | Rarely | Yes: it feeds standards and briefings (always for awareness, never "applies to you") | Yes, and closely. Change Radar informs them; it never says something is compliant or that a law applies | Where it shapes design (for example, AI rules affecting agent patterns) |

**The consequence:** design **Now** for the Platform Admin first. Serve the CoE Lead with **Coming** and **Bigger picture**. Don't build separate apps.

**The third persona, Governance and compliance** (Simon, 2026-11-30), needs three things the others don't:
- **Changes grouped by risk area:** security, data and privacy, AI, and governance controls.
- **Changes that switch on by default** unless an admin opts out before the date.
- **Evidence of response:** the record of confirm, dismiss and override decisions (who, when, why), exportable for an audit pack. That record is the evidence; Change Radar never judges compliance.

**The fourth persona, the Architect** (Simon, 2026-11-30: "a game changer … ABSOLUTELY a fourth persona"), looks further ahead and at patterns, not single assets. The view needs:
- **Coming over 12 months, by month,** stacked by architecture area (integration, data platform, AI and agents, apps and front end, ALM and environments, identity and security), with each item's **lifecycle**: preview, GA or retiring.
- **Technical debt:** patterns in the estate on a retirement path, with asset and solution counts and the date. This is built from the existing inventory and fingerprints, and it's where retirements become a migration backlog.
- **A technology radar** (Adopt, Trial, Assess, Hold). This is the architects' own record, kept with a ring, a date, a note and who placed it. Change Radar only suggests what to place. It's the first data owned by the organisation's architecture practice, not by Change Radar's reading of Microsoft.

These need, on a signal, **lifecycle** and **architecture area** (derived from product and theme), plus a store for the radar.

The Governance persona's two fields are needed too. Both are set when the signal is rated:
- **risk area**, which can be derived from the theme and the impact type;
- **on by default**.

## The journeys: five paths of two to four steps

Each path starts from a trigger and ends in a clear "done". **Ask Change Radar** is a side path from any step.

| # | Path | Who and when | Steps | Done when |
|---|---|---|---|---|---|
| **J1** | **Respond to an alert** | Admin, when a card arrives | 1. **Card** in Teams: the date, the rating, and what it touches. 2. **Open the change**: what it is, why it matters here, which assets. 3. **Decide**: Review its exposures (confirm or dismiss), or override the rating. 4. **Hand off**: name who acts, or record that nothing is needed. | Every exposure on the change is decided |
| **J2** | **Clear the queue** | Admin, daily, 10 minutes | 1. **Now**: the counts to review, action due in 14 days, incidents. 2. **Review** the queue, oldest first. 3. **All clear**: an empty state with the next key date. | Nothing is left to review |
| **J3** | **Plan the weeks ahead** | Admin or CoE Lead, Monday | 1. **Digest** in Teams. 2. **Coming**: Chart + agenda for the next 90 days. 3. **Check ownership**: every action item has a decision or a named owner. 4. **Tell makers** (CoE): copy a short summary for the makers' channel. | No action item in the next 30 days without an owner |
| **J4** | **Fix my solution** | Solution owner, when told | 1. **Link** from the admin or a card, opening the Solution lens. 2. **What touches my solution**: the evidence and the recommended action. 3. **Change the asset** in their own solution. Change Radar closes the exposure at the next nightly match. | The exposure closes as "No longer matches" |
| **J5** | **Brief others** | CoE Lead, monthly or before a board | 1. **Bigger picture**: themes building up, licensing and credits, regulatory change. 2. **Share**: copy a summary, or point to the digest. | The briefing has gone out |

## The shape: three views and a lens

**Options:**
- **A (recommended): three views and a lens.**
  - **Now**: needs me.
  - **Coming**: the next 90 days or 12 months.
  - **Bigger picture**: themes and regulatory change.
  - **Solution lens**: a filter that narrows every view to one solution (J4).

  Each role lands on the view it needs, remembered per browser. Cards and digest links open the right view.
- **B: a home page per role** (Admin home, CoE home). Clear, but twice the pages to maintain, and wrong when one person plays both roles.
- **C: one page, reordered and collapsed.** The smallest change, but it doesn't fix the length.

**Where today's sections go under A:**

| Today | Goes to | Why |
|---|---|---|---|
| Summary and headline | **Now**, as three counts: to review, action due in 14 days, incidents | The first question is "what needs me" |
| Your estate (exposures) | **Now**: the review queue (ADR 0029, calmer M5) | Triage is the daily job |
| Imminent | **Now** (action due soon) and **Coming** (the rest) | It mixed both questions |
| What lands when | **Coming**: Chart + agenda | The one timeline |
| Priority matrix | **Coming**, as an optional "Matrix" view | Chart + agenda covers it; keep it for those who like it |
| By solution | **The Solution lens** (a filter), plus a list in Coming | It's a way of looking, not a section |
| Patterns across the items | **Bigger picture** | A CoE and leadership question |
| Regulatory change | **Bigger picture** (ADR 0029, M2) | Awareness, a different audience and pace |
| Tiles and filters | A header shared by all views | One place to filter |

## Ways of working

The product will set these by default unless they're chosen. Each needs a decision:

1. **Who triages, and how fast?**
   - **Proposed:** the Platform Admin, with new exposures reviewed within 2 working days, and Critical within 1.
   - **What it adds:** Now shows "**oldest waiting N days**", so the target is visible without a report.
2. **What does "hand off" mean?**
   - **Today:** Change Radar doesn't assign work (user guide 2.1, step 7).
   - **Proposed:** a light step. On a confirmed exposure, record an **owner** (a person or team, free text at first) and an optional **link** to the ticket. There's no workflow inside Change Radar.
   - **Timing:** this is a write, so it goes with ADR 0029 M5 and overlaps ADR 0021 question 3.
3. **When is something done?** An exposure is done when it's dismissed, or when the nightly match no longer finds the asset. A change is done when all its exposures are. The views should show that progress (ADR 0029's review bar).
4. **Who gets told?** Cards go to the admin today. Solution owners get links from the admin (J4) until ADR 0021 decides per-solution alerts. The CoE Lead gets the digest.
5. **What do makers hear, and from whom?** The CoE Lead tells them (J3, step 4). Change Radar can help by making a short summary to copy, without posting anywhere.

## Proposal

1. **Adopt option A,** designed for the Platform Admin first (Now), with Coming and Bigger picture for the CoE Lead.
2. **0.4.1 (page only, no writes):**
   - the three views and the Solution lens;
   - the ADR 0029 patterns M1, M2, M3 (Chart + agenda) and M6;
   - "oldest waiting N days", which is read-only.

   This moves M3 from 0.5 to 0.4.1, because the restructure depends on it.
3. **0.5 (writes from the page):**
   - Review, from ADR 0029's calmer M5;
   - override in the same frame;
   - the hand-off owner and link (ways of working 2).

   Roles, audit and the install test come with it.
4. **Then:** cards and digest links open the right view and the right item. ADR 0021 (solution owners) builds on the Solution lens.
5. **Before 0.4.1 is scoped:** walk J1 to J3 in pp-lab against these mock-ups, as Simon's own routine for a week, and note where they rub.

## Simon's decisions (2026-11-30)

- **Personas:** design for the **Platform Admin** and the **CoE Lead**, as defined above, and (added later the same day) **Governance and compliance** and the **Architect**. The Platform Admin is the main user at first.
- **Shape:** three views (Now, Coming, Bigger picture) and the Solution lens are right. **Filtering must be part of the design,** covering at least what the page filters today (horizon, source, product, theme, impact type, watch list, solution).
- **Timing:** none of this goes into 0.4. **Define and design first, then build.** Feedback from other installs would be useful before the design is settled. The 0.4.1 and 0.5 split above, and in ADR 0029, is withdrawn; nothing is scheduled.
- **Hand-off:** not needed now. A future hand-off is more likely to go **to the solution owner, who manages the remediation**. That belongs with ADR 0021 (delegating to solution owners), not here.

## Simon's decisions (2026-12-07)

- **Shape:** replaced by ADR 0031's outcome navigation (outcomes, time as a control, Home per persona), accepted the same day. The personas, journeys and ways of working here stand. Now, Coming and Bigger picture become settings of the time control, and Bigger picture's sections move into the outcomes they serve.
- **The week's walk-through in pp-lab (proposal step 5): treated as done.** Simon has been using the Teams cards, which "work really well to stay on top of the news of what's changing". He hasn't been reviewing changes against his tenant, and expects a persona-based view to help with that. So the first build opens on what needs the Platform Admin (Keep running, now).
- **Question 3, the triage target: accepted.** New exposures reviewed within 2 working days, Critical within 1, and both are settings (`triage_target_days`, `triage_target_days_critical`).
- **Question 5, a role for the CoE Lead: yes,** read-only. ADR 0033 proposes it as the Change Radar Viewer role, shared by the other read-only personas.
- **Questions 2 and 4** are overtaken: the release split is in the 0.5.0 release plan, and the hand-off went to ADR 0021.
- **Storing decisions, roles and audit:** Simon asked for a recommendation; it's ADR 0033 (proposed).

## Questions for Simon

1. Is option A right, and should Now be the default landing view?
2. Should M3 move to 0.4.1, as part of the restructure?
3. Is the triage target (2 working days, Critical 1) right as the default, and should it be a setting?
4. Should the hand-off be just an owner and a link, or does it need a due date too?
5. Should the CoE Lead get a role of their own in Change Radar (read-only, Coming and Bigger picture), or share the admin's?

## Consequences

- **0.4.1 changes navigation, not data.** The user guide's routines (section 2), cards and digest links, and the Radar test cases change with it.
- **Fewer sections to keep in step:** the matrix and Imminent fold into Coming.
- **0.5 adds writes from the page.** The roles and audit come with that release, not the restructure.
