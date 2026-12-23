# 0042: From alert to action: tasks, who acts, reviewed, AI tools and Azure updates

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0042-from-alert-to-action) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0042-from-alert-to-action)

Date: 2026-12-22. Status: **Agreed:** Simon merged #115 on 22 December 2026 ("merged 115"). Item 1 was updated by his two answers of the same day, recorded on #116. Design only when agreed: nothing was built. Items 1, 2, 3 and 5 have since been built for 0.6.0, and item 4, the guide to connecting AI tools, is not in 0.6.0: see "Built so far". Simon was asked: "Shall I draft items 1 to 3 as a short decision record for 0.6, and check item 4 on Microsoft Learn? I recommend yes." He answered "yes to items 1-5, draft the decision record and check MCP on Learn" (22 December 2026). The five items are his choice. How each one is designed below is Claude's, and Simon agreed it by merging this record.

## Context

A comparison with another Microsoft change service (EYW research, 22 December 2026) found that Change Radar answers a question the other service doesn't: which of my apps, flows, agents and prompts a change touches, worked out in my own tenant. It also found where the other service is ahead: it turns a change into assigned work, says separately who a change affects, has people review its summaries, and lets AI tools read its data. Change Radar shouldn't copy that service's breadth, such as curated Microsoft 365 news or connectors to service-desk tools. Where a decision that Change Radar already records needs one of these things, it should have it.

0.6 already brings the decision log (ADR 0033): confirm, dismiss and override, with who, when and why, recorded from the review dialog. Items 1 and 3 build on that log.

## Decision

### 1. A confirmed change can become a task

- When someone confirms an item, the review dialog (ADR 0033) offers two optional fields: **assigned to**, a person in the tenant, and **due by**, a date. The person can be anyone in the tenant, including someone with no Change Radar role, who can't open the item (Simon, 22 December 2026: "yes allow anyone in the tenant"). They are recorded as a decision of a new kind, **assigned**. The log stays append-only: assigning someone else, or changing the date, records another "assigned" decision. The page and Ask Change Radar show each item's current assignee, and what is overdue.
- A new handler, **Create a Planner task**, makes one Planner task for each item that is assigned, in a plan named in an environment variable. The task carries the title, the change's summary, the due date, the assignee and a link back to the item, so someone with no Change Radar role can act on it (Simon, 22 December 2026: "yes add the summary to the task"). Which text is the summary, for example the estate summary or the recommended action, is proposed in the build. When a later "assigned" decision changes the assignee or the date, the handler updates the task it made. It never makes a second task for the same item, and never deletes one.
- The handler ships **disabled**, as every handler that writes outside Change Radar does. Its documents say what it writes (one task for each assigned item, with the change's summary, kept in step with later assignments), where (the plan named in its environment variable), and as whom (the account behind its Planner connection).

### 2. Each rating says who has to act

- The rating prompt also returns **who acts**: one or more of admins, makers and end users. The rationale already explains the rating; this field makes the answer short enough to show on a card.
- It is shown on the Teams card, on the page and in the weekly digest, and people can filter by it. An item where nobody needs to act shows "No action".
- The expected cases go into `tests/` before the prompt changes, as for every rule (spec section 15).

### 3. A card says when a person has reviewed it

- When someone confirms or overrides an item, its card, its row on the page and its line in the digest say "Reviewed by", with the person's name and the date, taken from the decision log. Until then, the item is marked "Not yet reviewed", so nobody takes the AI's summary for a person's view. Proposed (not Simon's): the Planner task names who confirmed the item, as its "Reviewed by", since a task is made only when someone confirms.

### 4. AI tools read Change Radar through the Dataverse MCP server: a guide, not a build

Change Radar already uses the Dataverse MCP server: Ask Change Radar reaches it with only its two read tools, `read_query` and `describe`, as each user (ADR 0016; `docs/governance/permissions-and-data.md`).

Checked on Microsoft Learn on 22 December 2026 ([Connect to Dataverse with Model Context Protocol](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp), [Configure the Dataverse MCP server](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp-disable), [Connect non-Microsoft clients](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp-other-clients), [FAQ](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp-faq)):

- The server's endpoint is `https://<environment>/api/mcp`. Copilot Studio can use it by default. Other clients, such as GitHub Copilot, Claude, ChatGPT and Cursor, must each be allowed by an administrator in the environment's settings (Product, Features, "Dataverse Model Context Protocol").
- A client connects through a local proxy (the `@microsoft/dataverse` package, after a tenant administrator consents once to the Dataverse CLI app), or straight to the endpoint with an app registration that has the delegated `mcp.tools` permission.
- The server has tools that create, update and delete records and tables, as well as tools that read. It "respects Dataverse security roles and row-level security", so a person's own roles decide what they can read and change.
- "Billable use of the Dataverse MCP server is measured in Copilot Credits. Whether usage is billed depends on how you access the server and what your license covers."

**Decision:** Change Radar adds no MCP server of its own. It adds a guide, "Connect AI tools to Change Radar", which covers:

- the settings and the consent above;
- which Change Radar tables are worth reading;
- the role to give people who should only read: Change Radar Viewer, which reads every table and changes nothing (`permissions-and-data.md`). The build confirms this by trying a write tool as a Viewer. The guide also says to switch on only the read tools where the client allows it, as Ask Change Radar does;
- that use may be billed in Copilot Credits, depending on the client and the licence;
- **that connecting a client from outside Microsoft sends Change Radar's data to that client's provider.** This is the customer's choice. It is the only way Change Radar itself provides for its data to leave Microsoft's cloud, so the guide says so beside the words the documents use for "nothing is sent outside Microsoft's cloud".

Two other Microsoft MCP servers were checked and aren't sources for Change Radar:

- The [Microsoft MCP Server for IT Admins](https://learn.microsoft.com/graph/mcp-server/overview) covers Microsoft Entra and Intune, not Message Center. Change Radar already reads Message Center and service health directly from Microsoft Graph's service communications API (`queries/graph-message-center.ps1`, `queries/graph-service-health.ps1`).
- The [Microsoft Release Communications MCP server](https://learn.microsoft.com/microsoft-365/admin/manage/mrc-mcp) serves the Microsoft Copilot Roadmap and Azure Updates to people's AI tools, with no sign-in. Change Radar already reads the roadmap from the same data (`docs/decisions/verified-facts.md`, 18 November 2026), and item 5 reads Azure Updates from it. The guide mentions this server for people who want to ask about Microsoft's roadmap from their own AI tool.

### 5. Azure updates on AI, as a source

- A new feed brings in Azure updates about AI services, such as model retirements and changes to Azure AI Foundry. It is a JSON feed in the existing feed collector ([Add a signal source](../add-a-signal-source.md)), and the feed's filter leaves other Azure updates out.
- Its source is Microsoft Release Communications, the data behind Azure Updates and behind the Release Communications MCP server's `get_recent_azure_updates` tool, which can filter by product and by tags such as Retirements. The feed collector reads the data directly, as the roadmap collector already does; it doesn't go through an MCP server. The address, its format and its filters are checked in the build and recorded in `docs/decisions/verified-facts.md`, with the date.
- It ships switched off, like the other optional feeds, because each rated item costs AI credits.
- **Built (22 December 2026):** feed `AZ-AI`, with its address and filters in `verified-facts.md` ("Checked 2026-12-22"). The address is observed, not documented. Switched on in pp-lab as a test, the collector stored 20 items changed in the last 30 days, each matching the engine, and it was then switched off again. Proposed; agreed if Simon merges #120: the key `AZ-AI` and the name "Azure updates: AI services"; Microsoft's "AI + machine learning" category as the filter; items with Databricks in the title left out (the filter reads the title, not Microsoft's product field; in the newest 100 on 22 December the two gave the same 15 items); items changed in the last 30 days, dated by when Microsoft last changed them; the products text "Microsoft Foundry; Azure AI services" (Azure AI Foundry is now Microsoft Foundry); the date label "Azure updates · published"; and using the address although it is observed, not documented. What those choices mean for a retirement: its retirement date isn't read, so it is placed by the day Microsoft last changed the item and its date is only in the title and text (ADR 0041's reading of dates in the text covers Message Center only); no item from this feed is marked as needing action by the collector; and the label says "published" where the date is the last change.

## Alternatives

- **Connectors to service-desk tools** (ServiceNow, Jira, Azure DevOps): left out. Planner covers the common case without a new licence, and a customer can build a flow from the decision log for any other tool.
- **People to review every summary before it is shown:** left out. It would hold items back, and needs an editor. Item 3 shows which items a person has reviewed instead.
- **Change Radar's own MCP server or API:** left out while the Dataverse MCP server does the job, with Dataverse's own security.
- **Collecting through an MCP server:** left out. The collectors are flows, and the data behind each MCP server checked here can be read directly.
- **Curated Microsoft 365 news:** left out. It is an editorial job, not the question Change Radar answers.

## What it doesn't cover

- Who owns a solution, and the alerts that come with it (ADR 0021): still proposed.
- Reminders before a due date: the Planner task carries the date, and Planner sends its own reminders.
- Clouds other than Microsoft's (backlog F28).

## Consequences

- **New fields:** the decision log gains the "assigned" kind, an assignee and a due date, and each rating gains a "who acts" field. These arrive in 0.6, the same release that adds the decision log.
- **Personal data:** the assignee names a person. The Data Protection Screening row that ADR 0033 adds for the decision log covers the assignee too, and the permissions guide says who can read it.
- **Writing outside Change Radar:** ADR 0033 says nothing writes outside Change Radar. The Planner handler is the exception, and it ships disabled. The permissions guide gains its row: what it writes (including the change's summary), where, as whom, and how to stop it. It also says that anyone with access to the plan can read the task and its summary, whether or not they hold a Change Radar role. Proposed (not Simon's): the summary chosen in the build names no people, as the estate summary doesn't.
- **A new handler and a new feed:** both ship disabled or switched off. Neither changes what Change Radar does until someone switches it on.
- **Running costs:** the prompt returns one more short field, so AI credits change very little. The Azure feed adds rated items only when it is switched on. AI tools connected through the guide may use Copilot Credits.
- **The guide changes one of Change Radar's claims:** "nothing is sent outside Microsoft's cloud" gains the exception above, and the customer chooses it. Every document that makes the claim says the same: the README, `docs/architecture.md`, `docs/overview.md`, and `docs/governance/permissions-and-data.md`, `approval-checklist.md` and `ai-use.md`.

## Done when

- Mock-ups of the review dialog with an assignee and a due date, the "who acts" field, and "Reviewed by" and "Not yet reviewed", are agreed with Simon before any of it is built: done (Simon, 22 December 2026: "mock-up agreed", for the mock-up in #116).
- In pp-lab: assigning an item makes one Planner task, only while the handler is switched on; a reassignment updates that task and makes no second one. The task carries the change's summary. Someone with no Change Radar role can be chosen as the assignee, and the task is made for them. "Who acts" passes its expected cases. Cards show "Reviewed by" after a decision, and "Not yet reviewed" before one.
- The guide is followed once, end to end, in pp-lab with one client. A Viewer can read through it and can't change anything.
- The Azure feed's address is verified, and its filter passes positive and negative cases.

## Built so far (Claude's note)

Added with release 0.6.0, stage 2. This section records what was built and the choices made in building it. It changes nothing above: the decision and its status are as Simon agreed them.

### Item 1, first half: the "assigned" decision (part 2.2)

**Built.** The review dialog's two optional fields, "Assign to" and "Due by", when confirming. They are recorded as a decision of kind `assigned` in `crdr_decision`, with three columns of its own: `assigneeid`, `assigneename` and `dueby`. Assigning someone else, or changing the date, records another row. The Radar page shows each item's current assignee and due date, marks what is overdue, and shows a "Waiting for you" line above Needs you. The rules are in `engine/ChangeRadar.Decisions.psm1`, with expected cases in `tests/decisions/decisions.json`.

**Not built here:** Ask Change Radar showing the assignee and what is overdue. The Planner handler is part 2.5, below.

**Proposed (not Simon's).** Each is proposed; agreed if Simon merges #122.

1. **The person is stored as their Microsoft Entra object id and display name,** taken when they are chosen. The dialog searches the tenant's directory through Dataverse's read-only table of Entra users (`aaduser`) by the start of the display name. If that search fails, it searches the users of the environment and says so.
2. **"Waiting for you" counts** the changes whose current assignee is the person signed in and that still have a New or Confirmed exposure in the estate shown. A change assigned to you is listed in Needs you, first, whatever its date. "Show it" or "Show them" narrows Needs you to those changes; "Show everything" brings the rest back. A change with nothing open any more is no longer counted; whether its assignment stays is ADR 0043's open question, and the log keeps the row either way.
3. **Overdue** means the due day is before today (UTC). A due date in the past can be recorded.
4. **A date without a person** can be recorded ("Nobody, due 1 February 2027"). Clearing both records an assignment to nobody, and the item shows "Nobody yet".
5. **"Change assignment"** is offered on a change with nothing left to confirm. Recording it with nothing changed is refused: "Nothing is waiting to be confirmed, and the assignment hasn't changed."
6. **"(no Change Radar role)" in the people list isn't shown,** because it would mean reading every candidate's roles. Once a person is chosen, the dialog reads that one person's own roles and, if none is a Change Radar role, says they may not be able to open the item. Roles held through a team aren't read, so it says "of their own".
7. **The assigned decision points to the change and, when there is one, its assessment;** it has no exposure. For a change with no assessment, neither lookup is filled, which departs from ADR 0033 section 1 ("one of them is filled").

**Not proven yet.** The page hasn't been loaded in an environment: searching `aaduser` from the page (and the permission a person needs for it), and reading the signed-in person's Entra object id, are to be proved in the dev environment.

### Item 2: who acts (part 2.3)

**Built.** The rating prompt's source (`spikes/T8/prompt.md` and `json-format.json`) asks for `whoActs`: one or more of admins, makers and end_users as text separated by semicolons ("makers; end_users"), or "none" when nobody needs to act. Until 23 December 2026 it asked for a list, which the AI hub's JSON output format refused when a person first set it ("Arrays of primitive types are not supported"); the flow and the engine already took either form, so only the prompt's source changed. The assess flow stores it on the estate rating (`crdr_assessment.crdr_whoacts`) and on the signal's own rating (`crdr_signal.crdr_whoacts`). The Radar page shows it as chips on each change and has a "Who acts" filter above Needs you (Everyone, Admins, Makers, End users). Rating cards in Teams and email carry a "Who acts" line. The expected cases are `tests/assessment/who-acts.json`; the engine, the flow's expressions and the page's copy all pass them.

**Not built here, and not proven:**

- **The prompt in the AI hub** was not changed when this part was built: a person changes it in the development environment, from the two source files, and until then the flow stores nothing. At stage 3 (23 December 2026) Simon changed it there ("prompt updated", "Prompt inputs corrected", "prompt saved"). Read back through the API after the last save: four text inputs (Title, Products, Body, Exposure), text equal to `prompt.md` apart from white space, and an output format with `whoActs` as text. The exported Core solution carries it. No rating has been made with it yet.
- **"Who acts" passes its expected cases" (Done when) is met for the code only.** The two expectations for the live prompt (`promptExpected` in the cases file, for MC1550533 and MC1551122) have not been scored: that needs the changed prompt.
- **The digest line** does not carry who acts. The digest builds each line from the event's name alone, so adding it means reading each item's rating in the digest flow. Left for a later part.
- **Ask Change Radar** is not changed.

**Proposed (not Simon's).** Each is proposed; agreed if Simon merges #122.

1. **Stored as codes in one fixed order,** `makers;admins;end_users`, in a text column; `none` when the prompt says nobody needs to act; empty when the prompt didn't say, or named only groups Change Radar doesn't know. Shown as "Makers, Admins", "No action", or nothing.
2. **Read loosely:** case, spaces, hyphens and the singular are accepted; an unknown group beside a known one is dropped.
3. **A rating is still valid without it,** so an install whose prompt hasn't been changed keeps rating.
4. **The filter shows a change only under the groups it names.** A change with "No action", or with nothing known, shows only under Everyone. With nothing for the chosen group, the list says "Nothing in Needs you is for this group. Choose Everyone to see the rest."
5. **The page uses the estate rating's value, and the signal's own when the estate shown has no rating.**
6. **Wording given to the prompt:** "who has to do something about this change … Name only the groups that must act, not everyone who should know".

### Item 3: "Reviewed by" and "Not yet reviewed" (part 2.3)

**Built.** One line under each change rated for the estate shown, on the Radar page (cards and table rows), and on rating cards in Teams and email. It is worked out from the decision log: `Get-ReviewState` in `engine/ChangeRadar.Decisions.psm1`, the page's copy, and the handlers' expressions, all run on `tests/decisions/review.json`.

**Not built here, and not proven:**

- **The digest line** does not say "Reviewed by" or "Not yet reviewed", nor who a change is assigned to and whether it is overdue (the mock-up, section 4). The reason is the same as for who acts.
- **The Planner task's "Reviewed by"** is part 2.5, below.
- **No card was sent from an environment.** The flows were deployed to the dev environment (22 December 2026), but no rating card has gone out since. That a handler can read the decision log with the person's name (`createdby`) is unproven.

**Proposed (not Simon's).** Each is proposed; agreed if Simon merges #122.

1. **The newest decision shows.** Of the latest confirm or dismiss, and the latest rating change, whichever is newer.
2. **A dismissal reads "Dismissed by", with its reason,** not "Reviewed by" (the mock-up's review dialog shows only confirm and rating change).
3. **Reopening puts the change back to "Not yet reviewed".** Taking a changed rating off again cancels that rating change, and an earlier confirm then shows.
4. **An assignment alone is not a review.**
5. **Decisions on demo data never show on the live estate.** Cards read the live estate only.
6. **The line shows only where there is a rating for the estate shown,** and not on regulatory items.
7. **A row whose author can't be read** gives "Reviewed, 18 December 2026: confirmed".
8. **Fixed text** (ADR 0043) shows "Fixed text from Change Radar, not AI" in place of the line, on the page and on cards. This follows the mock-up's proposal; the question is still open in ADR 0043.

### Item 4: the guide to connecting AI tools (stage 5)

**Not in 0.6.0.** Simon was asked, on 23 December 2026, whether to move the guide to 0.6.1, ship it in 0.6.0 marked as not yet followed, or do the trial before publishing (moving it was recommended), and answered: "move the guide to 0.6.1" (the question in full is on stage 5's pull request). A draft, "Connect AI tools to Change Radar", was written from Microsoft Learn as checked on 23 December 2026, with the exception added to the six documents that say nothing is sent outside Microsoft's cloud. It is kept for 0.6.1, and is not in the release. Nothing in it has been followed in an environment, so "Done when" for the guide is not met, and the claim is unchanged in 0.6.0.

**What the draft's author found on Learn that this record doesn't say** (checked 23 December 2026; to check again when the guide is taken up): the server's tools have been renamed and added to since 22 December's reading (`read_query` and `describe`, the two Ask Change Radar uses, are still there); allowing a client applies to the whole environment, not only to Change Radar's tables; and Learn doesn't say what the consent to the Dataverse CLI app grants.

### Item 1, second half: the "Create a Planner task" handler (part 2.5)

**Built.**

- **Cases first:** `tests/handlers/planner.json`.
- **Engine:** `Get-PlannerPlan`, `Get-PlannerStep`, `Get-PlannerTask` and `Get-PlannerLine` in `engine/ChangeRadar.Handlers.psm1`.
- **A new event type,** `decision.assigned`, and a flow that raises it when the review dialog records an "assigned" decision (`RaiseDecisionEvents`). The dispatcher queues the handler for it, for the live estate only, as for every other event.
- **The handler flow,** `CreatePlannerTask` ("Change Radar handler: Create-Planner-Task"). For the change's newest assignment it makes one task, or updates the task it made before. It saves the task's id on the signal (`crdr_signal.crdr_plannertaskid`) straight after making it, runs one at a time, and has no action that deletes.
- **Ships disabled:** its subscription in `seed/subscriptions.csv` is disabled and marked as writing outside Change Radar, and `setup/dev/Deploy-CollectorsToDev.ps1` creates the flow switched off.
- **A new connection reference, `crdr_planner`** (Planner connector), and **a new environment variable, `crdr_plannerplan`**, both in the Handlers solution. The connection reference ships empty; the variable was first shipped empty too, and since stage 3 has the default `not set` (see "Found at stage 3" below). They are defined in the design (the generator, `deploymentSettings.handlers.template.json` and `Deploy-CollectorsToDev.ps1`). No connection was created.
- **Page:** a "Planner" line beside an assigned change and in the review dialog, from the handler's subscription and the saved task id.
- **Documents:** what it writes, where and as whom is in `docs/governance/permissions-and-data.md`, section 6; how to switch it on is in `docs/configure.md`.
- **Checks:** `engine/Invoke-PlannerFlowTests.ps1` runs the handler's own expressions on the cases and checks the design's shape. `setup/Test-Install.ps1` and `setup/Set-Handlers.ps1` check the connection and the plan while the handler is on.

**Not built here, and not proven:**

- **No Planner call has been made.** In the dev environment (22 December 2026) the handler flow was created switched off, with no connection and no plan, and its subscription was loaded disabled. One test row of kind "assigned", labelled as a test and naming a made-up person, was added to the decision log there: `RaiseDecisionEvents` ran once and raised one `decision.assigned` event with the change's reference, the estate, the name and the due date, and the handler did not run. "Done when" for Planner is not met: one task per assigned item, an update on reassignment, and a task for someone with no Change Radar role are still to be shown in the development environment.
- **The Planner actions' parameter names were unproven at stage 2; the names are now settled** ("Found at stage 3" below), and what Planner does with the values is still unproven. As written on 22 December: the operation ids (`CreateTask_V3`, `UpdateTask_V2`, `UpdateTaskDetails_V2`) and their fields are from Microsoft Learn's connector reference (checked 22 December 2026). How the flow's JSON must name them (`body/title` and so on), whether an empty value may be left out, and what the create call returns as the task's id are to be confirmed against the connector in the development environment before the handler is switched on anywhere.
- **A failed run's detail may not carry the error.** The handler reads the scope's first result (`first(result('Handle'))`) for the error text. Microsoft Learn says `result()` returns every top-level action in the scope, not only the failed ones, and nothing from actions nested deeper, such as those inside a condition (checked 22 December 2026). So the first result may be a step that succeeded, and the detail would then read "Failed: see the flow run"; and a failed Planner call sits inside a condition, whose own error is likely a general one. No failed run has been seen. The flow test checks what the detail says once it has an error text, not that `result()` supplies one. The handler template has read the error the same way since ADR 0023. To settle in the development environment with a run that fails, and then fix in the generator.
- **The Handlers solution** was not exported when this was written. Stage 3 (23 December 2026) exported it: the Create-Planner-Task flow, the `crdr_planner` connection reference and the `crdr_plannerplan` variable are in `solutions/`, and the technical reference lists them. It has not been packed or imported anywhere else yet.
- **The dev deploy script can't update the handler's flow while it has no connection.** Dataverse creates a flow whose connection reference is empty, but refuses to update one (seen in the dev environment, 22 December 2026). `setup/dev/Deploy-CollectorsToDev.ps1` now shows a changed Planner flow as WAITING until `-PlannerConnectionId` is given, so until 23 December the copy in the dev environment was the first one deployed, without the later wording of its failure message. It has been updated since ("Found at stage 3" below).
- **Whether the handler's flow is on** can't be read by the page. It reads the subscription, which `Set-Handlers.ps1` switches together with the flow.

**Found at stage 3 (23 December 2026),** when the handler's flow was first updated in the development environment. Simon let its connection reference use the Planner connection already there ("yes use the Planner connection"). The flow is still switched off, no plan is set, and no Planner call has been made.

- **A flow can't be saved while a variable it reads has neither a value nor a default.** The update was refused: "Attribute 'value' was not found for environment variable 'crdr_plannerplan'". Microsoft Learn doesn't say this either way (checked 23 December 2026); whether an import of the Handlers solution is refused in the same way wasn't tried. `crdr_plannerplan` now has the default `not set`, which names no plan, so the handler still makes no task and says what to set (`tests/handlers/planner.json`, plan-07). Simon, 23 December 2026, asked "Planner plan variable: shall I give `crdr_plannerplan` the default `not set` in the design and in pp-lab, so the handler's flow can be saved and exported? I recommend yes.", answered "yes to the default". The template `deploymentSettings.handlers.template.json` gives the same value; that is proposed (not Simon's), so that an import with the template can't leave the variable with no value.
- **`CreateTask_V3` takes the group id in its body.** With `groupId` sent at the top level the update was refused: "The API operation does not contain a definition for parameter 'groupId'". The names the connector defines for the three operations were read from its definition in the development environment, and `engine/Invoke-PlannerFlowTests.ps1` now checks the handler's Planner actions against them; that check failed on the flow as it was. With `body/groupId` the flow saved, and the Handlers export matches the generator (6 of 6 flows).
- **Still unproven:** that Planner accepts the values and what the create call returns, the "Done when" for Planner, and a failed run's detail (above).

**Proposed (not Simon's).** Each is proposed; agreed if Simon merges #122.

1. **Which text is the summary** (the record leaves this to the build): the recommended action first, then "Why:" and the rationale, then one line with the rating, how many are affected and who acts. The estate summary is not used: it is written for the prompt, not for a reader. After it come the "Reviewed by" line, a line saying the AI wrote the action and the reason (left out for fixed text, ADR 0043), the links, and a line saying the handler made the task.
2. **The title** is the change's reference and title, cut to Planner's 255 characters.
3. **The plan is one value,** `<group id>/<plan id>`, with `/<bucket id>` after it for one bucket, in one environment variable. With no bucket, Planner chooses.
4. **The due date** is sent as noon UTC on the due day, so it shows as the same day in any time zone.
5. **One task for each change,** not one for each estate or each assignment. Only assignments in the live estate make or change a task.
6. **The handler reads the newest assignment in the log,** not the one in the event, so each run leaves the task as the log now says.
7. **On reassignment** the new person is added and the person before is taken off. An assignment to nobody takes the person off and leaves the task and its date. A date cleared in Change Radar is not cleared in Planner. Only the person in the assignment just before the newest is taken off: if an earlier update failed, or the handler was off for an assignment in between, someone assigned before that can stay on the task until taken off in Planner.
8. **Nobody assigned and no task yet:** no task is made, and the run succeeds, saying why.
9. **Switched on with no plan set:** nothing is written, and the handler run is marked Failed with what to set.
10. **A failed update never makes a new task.** If someone deletes the task in Planner, the run fails and says so; someone clears "Planner task" on the signal's form, and the next assignment makes a new one. Anyone who can change a signal can clear it, which means Change Radar User as well as Admin (User already changes a signal's Watched flag); clearing it while the task still exists makes a second task. One path to a second task remains: if the task is made but saving its id on the signal fails, the handler run is marked Failed and gives the id to put on the signal; if nobody does, the next assignment makes a second task.
11. **The link back** goes to the change's record in the app. Someone with no Change Radar role can't open it; the task's text and its link to the source are what they act on.
12. **The page's wording:** "Task made", "No task yet", "No task: the handler is off" (the mock-up's), "Task made; the handler is now off, so it is no longer updated", and the dialog's four lines. With demo data shown, the page says nothing about Planner.
13. **"Reviewed by" on the task** follows ADR 0042 item 3's own proposal, using the same line as the cards.
14. **Nothing is done to the task when nothing is affected any more** (ADR 0043's open question): it is neither completed nor changed, until someone assigns the change again.
15. **A new event type, `decision.assigned`** (labelled "Change assigned"), raised by its own flow when an "assigned" decision is recorded. The record names the handler, not the event that starts it.
