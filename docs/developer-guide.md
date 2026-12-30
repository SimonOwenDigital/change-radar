---
title: Change Radar
subtitle: Developer Guide
document: CR-DEV-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: People who build, test, change or release Change Radar from source
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---

# Developer guide

> **For:** people who build, test, change or release Change Radar from source. **Kind:** explanation and how-to.
> **Status:** describes the repository at release 0.7.0. Adopters who only install Change Radar don't need this guide.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=developer-guide) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=developer-guide)

**In your organisation.** Change Radar was built test first: the expected cases came before the rules, and a reference engine was proved against them before any flow ran. For why that order matters with AI in the loop, see [Test before you Trust](https://www.empoweryour.world/modellibrary/13-test-before-you-trust?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=developer-guide) on Empower Your World.

## 1. The rules

1. **Cases before rules.** The expected cases, including near misses, are written before the rule, vocabulary value or flow that should satisfy them.
2. **The engine is the specification.** Matching, ratings, horizons, events, watches and credits are defined in PowerShell modules under `engine/` with test cases; the flows implement them, and parity checks prove the two agree.
3. **Generate, don't hand-edit.** Flow definitions come from a script. If someone saves in the designer, export and compare before changing anything.
4. **Read-only against the tenant.** Nothing is created beyond read permissions, and nothing outside the development environment, without agreement.
5. **No tenant identifiers or secrets in the repository:** no tenant ids, environment URLs, real names, user emails or client data, including in `samples/`.
6. **Nothing tenant-specific in solutions:** every value goes through environment variables, connection references or seed data.
7. **Decisions are ADRs** in `docs/decisions/` (context, decision, consequences). Platform facts are checked on Microsoft Learn and recorded with the date in `docs/decisions/verified-facts.md`.
8. **British English** in documents and user interface text.

## 2. Repository layout

| Folder | Holds |
|---|---|
| `docs/` | Documentation, `decisions/` (ADRs), `diagrams/`. Word and PDF are generated in `word/`, which is not tracked |
| `solutions/` | Unpacked solutions: `ChangeRadarCore`, `ChangeRadarHandlers`, `ChangeRadarAsk`, and `design/` (schema, flows, pages, roles, prompts the solutions are built from) |
| `engine/` | The reference engine and its test runners |
| `tests/` | Cases for every suite, and fixtures |
| `seed/` | Vocabulary, rules, config, subscriptions, feeds, watches and manual fingerprints, as CSV |
| `queries/` | Graph, inventory and Dataverse queries, one file each |
| `samples/` | Redacted sample responses; the synthetic demo estate |
| `setup/` | Install and operation scripts (used by adopters); `setup/dev/` is for the maintainer only |
| `spikes/` | Throwaway tests |
| `tools/` | The document and diagram builders |

## 3. Tools

| Tool | Needed for |
|---|---|
| PowerShell 7 | Every script and test runner |
| Power Platform CLI (`pac`) | Exporting, packing, checking and importing solutions |
| Az.Accounts module | Scripts that call Dataverse or Azure |
| Node.js | Only the generative pages' parity checks and the Word document builder (`tools/docbuild`, `npm install` first) |
| uv (Python 3.13) and Microsoft Edge | Only the diagrams (`tools/diagrams/render.ps1`) |
| Microsoft Word | Only finishing Word documents (`tools/docbuild/finish-docx.ps1`) |

Installers never need Node, Python or Word.

## 4. The engine and its tests

Each module in `engine/` has cases in `tests/` and a runner. All run locally, on files, with no tenant access:

| Runner | Proves | Cases |
|---|---|---|
| `Invoke-MatchingTests.ps1` | Vocabulary, rules, groups, near misses | `tests/cases/*.json`, `tests/base-estate.json` |
| `Invoke-AssessmentTests.ps1` | Ratings and overrides; who acts; the fixed texts when nothing is affected any more (ADR 0042, ADR 0043) | `tests/assessment/` |
| `Invoke-AssessFlowTests.ps1` | The same who-acts, nothing-affected and "Reviewed by" cases, run on the expressions of the generated assess flow and the Teams and email rating cards | `tests/assessment/who-acts.json`, `tests/assessment/nothing-affected.json`, `tests/decisions/review.json` |
| `Invoke-EventTests.ps1` | Which events are raised; and the weekly digest's Needs you block in the engine: which changes are listed, their order, each line in Teams and in email, and the switch (ADR 0042) | `tests/events/` |
| `Invoke-HandlerTests.ps1` | Handler plans and naming; the Create a Planner task handler: its plan, what a run does, what the task carries, and the page's Planner line (ADR 0042) | `tests/handlers/` |
| `Invoke-PlannerFlowTests.ps1` | The same Planner cases run on the generated handler's own expressions, and the design's shape: one task, never a second, never a delete, shipped disabled; and what a failed run says once it has an error text, for each way it can fail | `tests/handlers/planner.json` |
| `Invoke-DecisionTests.ps1` | The decision log and the review dialog: what a review writes, assignments, overdue, and exposures whose status disagrees with the log (ADR 0033, ADR 0042) | `tests/decisions/` |
| `Invoke-SourceTests.ps1` | When a source counts as stopped, the event raised for it, and the page's line (ADR 0039); and whether a stopped source's latest run read nothing (ADR 0044) | `tests/sources/` |
| `Invoke-SourceFlowTests.ps1` | The same cases run on the generated Check sources flow, in memory: its source status rows and its events, and its own expression for a latest run that read nothing | `tests/sources/sources.json` |
| `Invoke-DateTests.ps1` | The date a notice gives in its text, the line that shows both dates, and where a notice is placed (ADR 0041) | `tests/dates/` |
| `Invoke-DateFlowTests.ps1` | The same date cases, and the readable text cases, run on the generated Readable summary and Recompute horizons flows, in memory | `tests/dates/text-dates.json`, `tests/text/readable.json` |
| `Invoke-CardFlowTests.ps1` | The Teams card and the email the generated Notify-Teams and Notify-Email flows would make for a stopped source (one that failed, one whose latest run read nothing, and a mix) and for a date in the text | `tests/events/card.json`, `tests/events/destinations.json` |
| `Invoke-DigestFlowTests.ps1` | The weekly digest the generated Digest-Weekly and Digest-Email flows would make, run end to end in memory: each line of Needs you (the mark and rating, the title, who acts, the reviewer with the date of the review, and the assignee, and none of the assignment on fixed text), which changes are listed and in what order, the switch (no block and no reads while the digest's "Ratings" subscription is off), the first ten lines of a block, the digest that still goes when Needs you can't be read, and what each included handler run's detail then says | `tests/events/digest-lines.json`, `tests/events/labels.json` |
| `Invoke-ConfigTests.ps1` | Caps, catch-up, demo data, setup key lists, the feed contact, and what `Import-Feeds.ps1 -AcceptEmptyPage` and `-ClearTableMarkers` would change (ADR 0044) | `tests/config/` |
| `Invoke-RegisterTests.ps1` | Regulatory register rows and snapshots: titles, labels, horizons (ADR 0028) | `tests/register/` |
| `Invoke-CreditTests.ps1` | The credit forecast | `tests/credits/` |
| `Invoke-FeedTests.ps1`, `Invoke-ModelTests.ps1` | Source profiles, moved addresses (redirects) and model lifecycles | `tests/feeds/`, `tests/models/` |
| `Invoke-FeedFlowTests.ps1` | The generated Learn tables flow itself, run in memory by `FlowRunner.cs` on every Learn tables case: its signals, gaps, marker, stored in-scope count and run name, compared with the case and with the engine (ADR 0044). `-FlowPath` runs another copy, such as one broken on purpose to show that a case can fail | `tests/feeds/cases.json` |
| `Invoke-WatchTests.ps1` | Watch topics | `tests/watch/` |
| `Invoke-SolutionTests.ps1` | Grouping by solution | `tests/solutions/` |
| `Invoke-EstateTests.ps1` | What one night of the estate flow should save and mark as gone, and when a run is incomplete (ADR 0040) | `tests/estate/` |
| `Invoke-EstateFlowTests.ps1` | The generated estate flow itself, run in memory by `FlowRunner.cs` against made-up tables and a made-up inventory: the same nights, and failures of a connector, a save or a look-up. `-FlowPath` runs another copy, such as one broken on purpose to show that a case can fail | `tests/estate/` |
| `Invoke-LoadTestFlowTests.ps1` | The load test's copy of the estate flow, run in memory beside the real one on the same made-up items: the same rows and counts, and no other row touched | `setup/dev/load-test/` |
| `Invoke-FlowTests.ps1` | The generated flows: start times of the nightly chain, the inventory types left out, the environment capabilities given to prompts, no inner loop set to run side by side, and no step that reads a step which doesn't run before it | `tests/flows/` |
| `Invoke-RadarTests.ps1`, `Invoke-TextTests.ps1`, `Invoke-ThemeTests.ps1` | Radar page figures and the Regulatory change section, readable text, themes | `tests/radar/`, `tests/text/`, `tests/themes/` |
| `Invoke-OutcomeTests.ps1` | The outcome rules and the capability map; which changes each time range holds; the triage targets and Keep running's tiles (from 0.7.0: a service health incident counts only while it isn't resolved, and the Critical waiting tile's count and line; ADR 0007, ADR 0029) | `tests/outcomes/` |
| `Invoke-DocTests.ps1` | Retired terms, counts and rendered diagrams in what ships (ADR 0034) | `tests/docs/` |

Run one with `pwsh -File engine/Invoke-MatchingTests.ps1`. Every runner reports pass or fail per case and exits with 1 on any failure. The release script refuses to build unless every suite passes.

**Parse check.** `pwsh -File setup/dev/Test-ScriptsParse.ps1` parses every PowerShell file in the repository and lists any that don't parse; `-Since origin/main` reads only the files that differ from it. Run it before the first deploy from a branch and before asking for a review: a script that doesn't parse otherwise fails only when it is run.

**Parity checks** (`setup/dev/Test-*Parity.ps1`) compare what the flows wrote in the development environment (or a test environment, with `-ExpectedEnvironmentName`) with what the engine says: exposures, assessments, events, destinations, feeds, estate, solutions and the Radar. From 0.6.1, `Test-FeedParity.ps1` also prints, for each Learn tables feed, the in-scope count the feed stored beside the one the engine would store today (printed, not compared; ADR 0044). **Page parity** (`solutions/design/pages/<page>/Test-*Parity.mjs`, Node) runs a page's own functions against the same cases. From 0.6.1 the Radar page's also runs the page's Needs you rule on the weekly digest's cases (`tests/events/digest-lines.json`), so the digest and the page can't drift apart unseen.

## 5. Flows: generate, don't hand-edit

`solutions/design/flows/New-CollectorFlows.ps1` generates every flow's definition (JSON in the same folder); each change is made in the script. `setup/dev/Deploy-CollectorsToDev.ps1` deploys them to the development environment, into the solution each belongs to. `setup/dev/Export-CoreSolution.ps1` exports the solutions back to `solutions/`, with checks: every flow matches the generator, Core holds no Teams, Outlook or Planner reference, handler flows are off.

The schema (`schema.json`, with `schema.md` generated from it), roles (`roles.json`) and prompts (`prompts.json`) are data in `solutions/design/`, deployed by `Deploy-SchemaToDev.ps1` and `Deploy-RolesToDev.ps1`. Prompts can't be created through an API: a person makes or changes them in the AI hub, from the text in `spikes/T7` (fingerprint) and `spikes/T8` (rating; each has a `prompt.md` and a `json-format.json`, generated by its `New-FingerprintPrompt.ps1` or `New-AssessmentPrompt.ps1`, and a `README.md` with the steps), and they are then exported with Core. `prompts.json` holds their ids and names. An install gets a changed prompt with the import, with no step by hand (install test, run 7).

**Prompt tests cost Copilot Credits.** The prompt scorers in `spikes/T7` and `spikes/T8` call a prompt through the Dataverse `Predict` message. That bills Copilot Credits straight away, about 0.4 a call, even when the environment still has AI Builder credits; only the nightly cloud flows use AI Builder credits first (ADR 0027). A full run of the three scorers is 24 calls, about 10 Copilot Credits.

## 6. The pages

The Radar page and the Fingerprint review page are Power Apps generative pages in `solutions/design/pages/` (one `.tsx` each). Logic shared with the engine sits between `// ENGINE:BEGIN` and `// ENGINE:END`, so the parity check can run it. Pages write only Change Radar's own tables: the review page writes a fingerprint's status; the Radar page writes the `demo_data` setting (admins only) and, from 0.6.0, what its review dialog records: a row in the decision log, then the exposure's status or the assessment's override (ADR 0033). The 0.6.0 parts of the Radar page pass page parity; they hadn't been checked in a browser when 0.6.0 was released. In 0.6.1's upgrade trial, the parts 0.6.1 changes that were on screen (the two captions and the stopped-sources line, with its colour) were seen in a browser; the review dialog was not (install test log, run 8, step 20). In 0.7.0's upgrade trial the review dialog was used in a browser to record decisions and assignments (run 9, steps 25, 29, 30, 33 and 35). It found that recording an assignment with a due date had failed since 0.6.0, fixed in 0.7.0 (finding 1), and that the dialog's Planner line didn't show for an account without System Administrator, a known issue in 0.7.0 (finding 3).

**Putting a changed page into the development environment.** A page reaches an environment by an upload, not by the app deploy or a flow deploy, so a change to a `.tsx` file is not in pp-lab until this is done. Each page's `workflow-log.md`, beside its `.tsx`, records every upload so far; read its last entries first.

1. Run the page's parity check (`solutions/design/pages/<page>/Test-*Parity.mjs`, section 4) and get it to pass.
2. If the page reads a table or column it didn't before, regenerate its `RuntimeTypes.ts` with `pac model genpage generate-types`.
3. Find the app's id in that environment with `pac model list --environment <url>`, then the page's id with `pac model genpage list --environment <url> --app-id <app id>`. The page's id is the environment's own, and neither id is written in the repository: the logs use placeholders.
4. Confirm that the environment is the development one (`pac org who --environment <url>` shows its friendly name; section 1's rule on writing only to the development environment), then upload: `pac model genpage upload --environment <url> --app-id <app id> --page-id <page id> --code-file <the .tsx> --data-sources <every table the page reads, comma-separated> --prompt-file <the page's prompt.txt> --agent-message-file <the page's agent-message.txt> --model <the model the page records>`. With `--page-id` it updates the page and publishes it; without it, it creates a new page. On the last three options, from the upload of 24 December 2026 (the Radar page's `workflow-log.md`, pac 2.16.1):
   - `--prompt-file` (or `--prompt`) is needed: without one, the upload refuses. Each page keeps its prompt in `prompt.txt` beside its `.tsx`.
   - `--agent-message-file` is the page's `agent-message.txt`. That upload sent it with the prompt; the log doesn't show what happens without it.
   - `--model` is needed: give the model the page already records, which is the `model` value in the page's `config.json` in the unpacked solution (under `solutions/ChangeRadarCore/src/uxagentprojects/`; the folders are named by id, so pick the file whose `dataSources` match the page's). Left out, the upload emptied the recorded model, and the page had to be uploaded again with it.
5. Add an entry to the page's `workflow-log.md`: the date, what changed, the parity count, and what was and wasn't checked in a browser. Export the solution in the same piece of work (section 7), so the repository's unpacked page doesn't fall behind the one uploaded (install test log, 0.5.0 build).

The Radar page's log calls the upload attended (its entry of 22 December 2026), and the upload of 23 December followed Simon's yes. No script in the repository runs one.

## 7. The maintainer's development scripts

`setup/dev/` is specific to the maintainer's development environment and isn't needed to install Change Radar. The main ones:

| Script | Does |
|---|---|
| `Deploy-SchemaToDev.ps1`, `Deploy-CollectorsToDev.ps1`, `Deploy-AppToDev.ps1`, `Deploy-RolesToDev.ps1` | Deploy the schema, flows, app and roles |
| `Export-CoreSolution.ps1` | Export the solutions and check them |
| `New-TestSignals.ps1`, `Remove-TestSignals.ps1` | Create and remove labelled test signals (choose rows by exact name, never with a `startswith` on `[TEST]`: Dataverse treats `[TEST]` as a wildcard) |
| `Test-UserRole.ps1` | Prove the User role with a real non-admin account. It refuses to run for anyone who holds an admin or customizer role, so it needs someone who holds Change Radar User and none of those |
| `Test-TextDates.ps1` | Compare each stored date from a notice's text, and its sentence, with the engine's (ADR 0041) |
| `Invoke-FlowRun.ps1`, `Measure-FlowActions.ps1` | Run a flow and measure its actions |
| `load-test/` | Try the estate flow with 10,000 and 50,000 made-up items (ADR 0040). Its `README.md` says how |
| `New-Release.ps1` | Build a release |

## 8. Releases

**Try the upgrade before the documents' full review.** Work in this order:

1. **Get ready to build.** Every change to the solutions, scripts and seed data is tested in the development environment, exported to `solutions/` and committed. `docs/install.md` has this release's upgrade steps. The documentation checks pass (`Invoke-DocTests.ps1`: counts, retired terms, diagrams), because the build refuses without them.
2. **Build** with `New-Release.ps1`, then commit the version change and the release entry it adds to `docs/releases.md`. The packages go to `out/release/<version>` in the checkout the script is in, which git ignores. If that checkout is a git worktree, copy the version's folder to the main checkout's `out/release` before removing the worktree, because `git worktree remove` deletes ignored files too. If the main checkout already has a folder for that version from an earlier build, rename the earlier one first (for example `<version>-first-build`), so that `out/release/<version>` always holds the current build. Check each package against `SHA256SUMS` after copying.
3. **Trial upgrade.** Write the expected results in `docs/install-test-log.md`, then upgrade a test environment that holds the previous release, following `docs/install.md`. Run the collection, matching and rating flows, the parity checks (`Test-FeedParity.ps1`, `Test-EstateParity.ps1`, `Test-ExposureParity.ps1`, `Test-AssessmentParity.ps1` and `Test-ReadableSummaries.ps1`, with the test environment's name in `-ExpectedEnvironmentName`) and `Test-Install.ps1`.
4. **If the trial finds a fault,** fix it and export the solutions. Remove the version's entry from `docs/releases.md`, because the build refuses a version that has one. Commit, build again, and repeat the checks the fix affects. 0.7.0 was rebuilt this way after its trial found that an assignment with a due date couldn't be recorded (install test log, run 9, finding 1).
5. **Documents.** Read and stamp every document and figure for the release, write "What's new", and commit. If that changes a script or seed file, repeat the checks that use it. Before the documents' pull request is offered for merge, run the publish plan on its last commit: `setup/dev/Publish-Public.ps1 -Version <x.y.z>` with no `-Apply`, `-Target` or `-Assets`. It copies and writes nothing; it checks every public file for identifiers and for links to files that aren't public, and every public Markdown file for the Empower Your World link. Run the copy in the checkout that holds the commit, with a clean working tree, and again if the head changes. Fix whatever it names in that pull request, or in one before it. To look for the tenant's ids it reads them from the signed-in Azure CLI and `pac`; if no one is signed in it refuses, which is not a fault in the files. For 0.6.0 the plan was first run after the documents had merged, and it refused over one file, which took a second pull request.
6. **Documentation pack** with `New-DocsPack.ps1`, then publish. `Publish-Public.ps1` checks the public files and prepares the public copy: with `-Target` and `-Apply` it commits and tags in a checkout of the public repository, and never pushes. A Claude session can't push the public repository's `main`, so it publishes through a branch:
   1. In the public checkout, make a branch `publish-<x.y.z>` from `origin/main`, and run `Publish-Public.ps1 -Version <x.y.z> -Target <the checkout> -Apply` there. Its last line suggests pushing `main`: push the branch and the tag `v<x.y.z>` instead.
   2. Open a pull request from that branch to the public repository's `main`. Simon merges it as a merge commit, not squashed, so the tag stays on a commit in `main`'s history.
   3. Once Simon has merged it, create the release from the tag with the `gh release create` command that `New-Release.ps1` printed (it names the solutions, `SHA256SUMS`, `LICENSE`, `NOTICE` and the documentation pack). Its notes are the version's entry in `docs/releases.md`, with relative links made into full links to the public repository's `docs/`.

   So publishing needs two things from Simon: his yes to publish, and the merge of the public pull request. Name both when you list the approvals a release needs. 0.6.0 (public pull request 1) and 0.6.1 (public pull request 2) were published this way.

In 0.5.1 the full review came first. The trial then found three faults, and documents that had already been reviewed had to be corrected again. A fault still means a second build, but the full review is done once, after the trial.

`setup/dev/New-Release.ps1 -Version <x.y.z>` plans by default and builds with `-Apply`. It refuses unless the working tree is clean, every engine suite passes, and the version is higher than every solution's, or the same while `docs/releases.md` has no entry for it (step 4). It sets the version, packs each solution as managed, runs the solution checker, writes `SHA256SUMS`, copies `LICENSE` and `NOTICE`, and prints the publish command. It adds the release's entry to `docs/releases.md`: commit that with the version change, write "What's new" at step 5, and publish with `gh release create`. Releases build three solutions: Core, Handlers and Ask, installed in that order. After writing "What's new", `setup/dev/New-DocsPack.ps1 -Version <x.y.z> -Apply` rebuilds every document, checks each file for identifiers, and adds `Change-Radar-Docs-<x.y.z>.zip` to the release. It refuses while the notes hold a placeholder.

## 9. Documents and diagrams

Documents are Markdown with front matter; the Word and PDF versions are generated, never edited by hand:

```powershell
pwsh -File tools/docbuild/build-all.ps1                 # diagrams, then every document
pwsh -File tools/docbuild/build-all.ps1 -Only install   # one document
```

Diagrams are drawn from code in `tools/diagrams/figures.py` and rendered to SVG and PNG. A new document is added to `build-all.ps1`'s list once it is written. Architecture facts come from the repository's generated artefacts, not from memory.

## 10. Contributing

Open an issue before a large change. A pull request includes its cases, the change, and an ADR if it makes a design decision. Contributions are accepted under the Apache License 2.0 (`CONTRIBUTING.md`).
