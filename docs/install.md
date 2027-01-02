---
title: Change Radar
subtitle: Installation Guide
document: CR-INS-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: The platform admin installing Change Radar
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---
# Install

> **For:** the platform admin installing Change Radar. **Kind:** how-to.
> **Status:** proven by two clean installs on 24 November 2026 (`install-test-log.md`): run 1 installed the core, and run 2 added the alert handlers' own solution (ADR 0023), an upgrade in place and a fresh install with alerts on. Each release since is proven by an upgrade of the same environment (run 3 onwards).
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=install) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=install)

Before you start, clear the checklist in [`prerequisites.md`](prerequisites.md): the people, licences, capacity and decisions you need. [`requirements.md`](requirements.md) gives the reasons and evidence. Plan for about half a day, most of it waiting for consent and the first runs.

![Figure 1. The install in order: who does each step (rows) and in which phase (columns). Step 8 is optional.](diagrams/11-install.svg)

## 1. Choose the environment

- A **dedicated** Power Platform environment **with Dataverse** (Production or Sandbox type for real use; Developer for evaluation). Never the default environment. To create one from the command line, `pac admin create` takes a **macro-region** (`europe-uk`, `eu-efta`, `north-america`, ...), not a region name:
  ```powershell
  pac admin create --name 'Change Radar' --type Sandbox --macro-region europe-uk --currency GBP --language English
  ```
- Your account needs **System Administrator** in it.
- Check the environment's **data policy**: Dataverse, HTTP with Microsoft Entra ID, HTTP, Power Platform for Admins V2 and AI Builder must be in the same data group. For alerts (step 6), add Microsoft Teams, and Office 365 Outlook for email; for Planner tasks, add Planner.
- Allocate **AI Builder credits or Copilot Credits** to the environment (Power Platform admin centre, Licensing, Capacity add-ons): see [`requirements.md`](requirements.md#3-credits-what-the-ai-costs).

Tools on the installing machine: PowerShell 7, the `Az.Accounts` module (`Connect-AzAccount`), and the Power Platform CLI (`pac`).

## 2. Create the reader app (Azure and Entra)

The reader is an app registration that reads service health and Message Center (Microsoft Graph application permissions), and later reads solution detail in Dataverse with a read-only role. Its certificate is generated and kept in an Azure Key Vault; the flows and the setup scripts read it, with its private key, to sign in. One reader serves every environment in a tenant: for a second environment, skip to step 3 and reuse its values.

- Needs: an Azure subscription (Key Vault and role assignments), and a **Privileged Role Administrator** or Global Administrator for the Graph admin consent.
- Run `setup/New-ReaderIdentity.ps1` with `-SkipDataverse`: it does the Azure and Entra part only, because the Dataverse part (step 4) needs the Reader role that arrives with the solution. Without `-Apply` it only prints its plan.
  ```powershell
  Connect-AzAccount -Tenant <tenant id>
  ./setup/New-ReaderIdentity.ps1 -SubscriptionId <subscription id> -SkipDataverse            # plan
  ./setup/New-ReaderIdentity.ps1 -SubscriptionId <subscription id> -SkipDataverse -Apply     # create
  ```
- Note the **application (client) id** and the Key Vault **secret identifier**: step 3 needs them.
- Pass production names with `-ResourceGroup` and `-VaultName`; the defaults (`rg-crdr-dev`, `kv-crdr-dev-…`) are dev names.

## 3. Import the core solution

Change Radar ships as three managed solutions (ADR 0023): **ChangeRadarCore** (the tables, collectors, matching, rating, the app and the roles), **ChangeRadarHandlers** (the alerts, step 6) and **ChangeRadarAsk** (optional, step 8). Install them in that order.

1. **Create the connections first**, as the **connection owner** (a named admin or service account with Power Automate Premium), in the new environment (Power Automate, Connections, New connection). If you import before connecting, the flows still come in switched on and fail at every run until you connect them (seen in the install test).
   - Microsoft Dataverse
   - Power Platform for Admins V2: the account must be a **Global Reader** (least privilege) or a Power Platform administrator
2. Copy `deploymentSettings.template.json` (repo root) to `deploymentSettings.json` and fill in the three environment variables (tenant id, reader client id, and the Key Vault secret reference for the certificate, in the form shown in its description) and both connections' ids. Keep the filled-in copy out of source control: it holds tenant data.
3. Import `ChangeRadarCore` as a **managed** solution. Whoever imports it should hold **Key Vault Secrets User** on the reader's vault, because the settings file points at the certificate and Microsoft asks it of anyone who sets such a variable: `New-ReaderIdentity.ps1` gives it to the person who ran step 2. Grant it first if someone else is importing, or if it was removed after an earlier install (step 4). Use `--async`: a long synchronous import can drop its connection.
   ```powershell
   pac solution import --environment https://<org>.crm.dynamics.com --path ChangeRadarCore_managed.zip --settings-file deploymentSettings.json --async
   ```
   Use a release from [`releases.md`](releases.md) (`ChangeRadarCore_<version>_managed.zip`) and check its SHA-256 first: `(Get-FileHash ChangeRadarCore_<version>_managed.zip).Hash` must match. To build from source instead: `pac solution pack --zipfile ChangeRadarCore_managed.zip --folder solutions/ChangeRadarCore/src --packagetype Managed`.
4. Check the flows are on (Power Automate, Solutions, ChangeRadarCore).

## 4. Give the reader access to the environment

```powershell
Connect-AzAccount -Tenant <tenant id>
./setup/New-ReaderIdentity.ps1 -SubscriptionId <subscription id> -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>'          # plan: prints every permission
./setup/New-ReaderIdentity.ps1 -SubscriptionId <subscription id> -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>' -Apply   # create
./setup/Test-ReaderIdentity.ps1 ...   # proves it reads and can't write
```

It reuses whatever already exists (vault, certificate, app registration, consent) and creates the application user in this environment with only the Change Radar Reader role.

**Then remove your own two roles on the Key Vault.** `New-ReaderIdentity.ps1` gives whoever runs it **Key Vault Certificates Officer** and **Key Vault Secrets User** on the reader's vault, and doesn't take them away. With the second, you can read the certificate's private key and so sign in as the reader. Once `Test-ReaderIdentity.ps1` has passed in the last environment you're setting up, open the vault in the Azure portal, **Access control (IAM)**, **Role assignments**, and remove both from each person who ran the script, and Key Vault Secrets User from anyone you gave it to for the import. Leave the Dataverse service principal's Key Vault Secrets User role: the flows need it. Removing a role needs the same Azure role as granting it ([`requirements.md`](requirements.md)).

**Then check the flows still sign in:** in Power Automate, open **Change Radar: collect service health**, which runs every 15 minutes, and see that a run started at least 15 minutes after the removal succeeds (a removed role can take some minutes to stop working). This matters most if you are also the connection owner: the flows read the certificate through that person's Dataverse connection, and whether that person needs a vault role of their own hasn't been tested. If the run fails where it fetches the certificate, grant Key Vault Secrets User back to the connection owner, and keep it.

Grant the two roles to yourself again when you need them, sign in again (`Connect-AzAccount`), and remove them afterwards:

| Before you | You need |
|---|---|
| Run `New-ReaderIdentity.ps1` again, for another environment | Both. Without them it can't read the certificate, its plan reports a conflict on the app registration's certificate, and `-Apply` refuses |
| Run `Test-ReaderIdentity.ps1`, or the scripts in `queries/` that sign in as the reader | Key Vault Secrets User |
| Renew the certificate ([Operations Runbook](operate/runbook.md), 5.6) | Both |
| Import ChangeRadarCore with its settings file, or change the certificate's environment variable | Key Vault Secrets User: Microsoft asks it of anyone who creates or uses a secret environment variable ([Learn](https://learn.microsoft.com/power-apps/maker/data-platform/environmentvariables-azure-key-vault-secrets), checked 2 January 2027). An import without it hasn't been tried |

This step was added on 2 January 2027, after 0.7.0's install test, so it hasn't been through one.

## 5. Load the starting data

Each script takes `-EnvironmentUrl` and `-ExpectedEnvironmentName` (it refuses any other environment), plans by default, and writes only with `-Apply`. Run them in this order; each can be re-run safely.

| Data | Script | What it loads |
|---|---|---|
| Settings | `setup/Import-Config.ps1` (with `-AlertRecipient`, `-AlertDestinations`, `-DetailEnvironments` and, from 0.4.1, `-FeedUserAgent`) | `seed/config.csv`, `seed/outcome-rules.csv` and `seed/capability-map.csv` (from 0.5.0: the triage targets, and the rules behind the Radar page's outcome views): polling, horizons, thresholds, from 0.6.0 the estate limits and the hours before a source counts as stopped, credit caps (25 prompts per run, raised to 100 for the first 14 nights so the backlog of Microsoft's existing changes clears in about a week; `-CatchupDays 0` to turn that off), `demo_data` off; never overwrites a setting you've changed |
| Vocabulary, rules, subscriptions | `setup/Import-MatchingData.ps1` | `seed/vocabulary.csv`, `seed/rules.csv`, `seed/subscriptions.csv` (subscriptions arrive disabled: step 6 turns on the ones for the handlers you choose) |
| Tenant settings | `setup/Import-MatchingData.ps1 -TenantSetting @{ key = 'copilot_spending_policy'; state = 'enabled'; scope = 'M365 Copilot'; evidence = '...' }` | Settings Change Radar can't read for itself, entered by you (ADR 0009) |
| Sources (feeds) | `setup/Import-Feeds.ps1` | `seed/feeds.csv` and `seed/feed-profiles/`. **New feeds start switched off**, so nothing is collected or spent until you choose: switch on the ones you want in the app (Operations, Feeds, Active), or add `-UseSeedActive` to start with the ones the project recommends. From 0.6.0 there is also `AZ-AI`, Microsoft's Azure updates on AI services: it is rated and not among those, so add `-Activate AZ-AI` if you want it. **Before switching on a regulatory feed** (keys starting `EU-`, `UK-`, `US-`; ADR 0028), set `feed_user_agent` to a name and contact address for your organisation, for example `ExampleOrg-ChangeRadar (it-team@example.org)`. It isn't in the starting settings: from 0.4.1 set it with `setup/Import-Config.ps1 -FeedUserAgent 'ExampleOrg-ChangeRadar (it-team@example.org)' -Apply`, which refuses a value without a web address or an email address, or add it in the app (Operations, Config, New, key `feed_user_agent`). Then switch the feeds on with `-Activate`, for example `-Activate EU-AIA,UK-DUAA`. legislation.gov.uk's fair use policy requires one ([`configure.md`](configure.md)) |
| Example watch topics | `setup/Import-Watches.ps1` | `seed/watches.csv`, switched off |
| Regulatory register (from 0.4.0) | `setup/Import-Register.ps1` | `seed/regulatory-register.json`: a reviewed, tagged snapshot of the EYW regulatory register's cross-sector rows, the ones that apply to every sector, such as the EU AI Act dates. Sector-specific rows (life sciences, financial services, energy) aren't in the release: they come with EYW's live register subscription, as a full edition you load with `-SnapshotPath`. These are the dates when provisions start to apply, and published guidance. They show in the Radar page's Regulatory change section and, if you switch their subscriptions on, in the digest and in cards 14 and 3 days before a provision applies. They're never rated, so they cost no credits. For awareness, not legal advice (ADR 0028). Leave it out if you don't want regulatory change |

**After the first night's collection**, run `setup/Import-MatchingData.ps1` again: the manual fingerprints in `seed/manual-fingerprints.csv` attach to signals, which don't exist until the first collection. Do it the same day: the AI prompt fingerprints new signals at 05:30 UTC each morning, and its rows stay beside the manual ones. Re-running it is safe: it only adds what's missing, and keeps vocabulary, rules and subscriptions you've changed in the app.

## 6. Configure and turn on alerts

Set these settings (Change Radar app, Operations, Config, or `Import-Config.ps1`): see [`configure.md`](configure.md).

- `alert_recipient` and `alert_destinations`: who gets alerts (`chat:`, `channel:` or `email:` entries).
- `detail_environments`: the environments whose solutions and prompts the reader may read (each needs the reader's application user, step 4).
- `app_url`: the Change Radar app's address, used in cards.

The alerts are **handlers** in their own solution, **ChangeRadarHandlers**, and every handler arrives **switched off**: nothing is posted until you turn it on.

1. Create a **Microsoft Teams** connection as the connection owner (and **Office 365 Outlook** if you'll use email alerts, and **Planner** if you'll use the Create-Planner-Task handler).
2. Copy `deploymentSettings.handlers.template.json` to `deploymentSettings.handlers.json` and fill in those connections' ids (keep it out of source control). Leave the id empty for a connection you don't use, and leave `crdr_plannerplan` as `not set` unless you'll use Create-Planner-Task ([`configure.md`](configure.md)). The upgrades to 0.6.0 and 0.6.1 imported with the Outlook and Planner ids empty (install test, runs 7 and 8); the upgrade to 0.7.0 imported with both filled in and the plan set, and the import bound both references (run 9, steps 1 and 3).
3. Import it (the handlers use the core solution's Dataverse connection):
   ```powershell
   pac solution import --environment https://<org>.crm.dynamics.com --path ChangeRadarHandlers_<version>_managed.zip --settings-file deploymentSettings.handlers.json --async
   ```
4. Turn on the handlers you want. Each handler's flow and its subscriptions switch together; without `-Apply` it shows the plan and warns about a missing connection or destination:
   ```powershell
   ./setup/Set-Handlers.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>'                                              # what's installed and on
   ./setup/Set-Handlers.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>' -On Notify-Teams,Digest-Weekly -Apply   # Teams cards and the Monday digest
   ```

| Handler | Does | Needs |
|---|---|---|
| Notify-Teams | A card for each service incident, High or Critical rating, approaching deadline, model change and watch list match and, from 0.6.0, when a source stops being collected | Teams connection; a `chat:` or `channel:` destination |
| Digest-Weekly | One Monday card with what still needs someone in the live estate (Needs you, from 0.6.1, while the **Ratings in the digest** subscription is enabled, which `-On Digest-Weekly` does with the rest) and the week's new and changed signals and exposures | As Notify-Teams |
| Notify-Email, Digest-Email | The same as email | Office 365 Outlook connection; an `email:` destination |
| Create-Planner-Task | A Planner task for each change assigned in the review dialog, updated when it is assigned again; in the one trial so far the person before stayed on the task, to take off in Planner by hand ([`releases.md`](releases.md), 0.7.0, "Known limits"). **It writes outside Change Radar:** see [`governance/permissions-and-data.md`](governance/permissions-and-data.md), section 6. New in 0.6.0; a task was first made with it in 0.7.0's upgrade trial, in a test environment (install test, run 9): try it in a test environment first | Planner connection; a plan in `crdr_plannerplan` ([`configure.md`](configure.md)) |
| Handler template | Nothing: a starting point for your own handler ([`extend.md`](extend.md)) | — |

To turn one off: `-Off <name> -Apply`. A handler you write yourself that changes anything outside Change Radar must ship off and say what it writes, where and as whom.

## 7. Give people access

- Share the **Change Radar** app with the people who'll use it. They need a licence with premium Power Apps use rights.
- Assign them the **Change Radar User** role (or **Change Radar Admin** for those who configure it, or **Change Radar Viewer** for those who only read: the CoE Lead, governance and compliance, architects, sponsors, FinOps), alongside **Basic User**. The roles ship in the solution and are linked to the app (`solutions/design/roles.json`). What a User can and can't do was tested at the clean install with a non-admin account (`setup/dev/Test-UserRole.ps1`, 32 of 32): reads everything and sees the app; changes an exposure's status, an assessment's override, a signal's Watched flag and a fingerprint's review status; can't change settings, feeds or rules, or create rules, subscriptions, vocabulary or signals. From 0.6.0 a User also adds rows to the decision log, and no Change Radar role can change or delete one; status and override are changed on the Radar page, which logs each decision, and the forms show them read-only. That test wasn't run on 0.6.0 or 0.6.1. In 0.7.0's upgrade trial, with the decision log holding rows, it passed all 35 of its checks, a refused change to a decision among them (install test, run 9, step 26). Recording a decision through the Radar page as an account holding only Change Radar User hasn't been tried ([`releases.md`](releases.md), 0.7.0, "Known limits").
- **Recommended: turn on auditing for the environment** (Power Platform admin centre, **Manage**, **Environments**, the environment, **Settings**, **Audit and logs**, **Audit settings**: turn on **Start Auditing**), and check how long the log is kept: set it to at least as long as your organisation keeps audit evidence. Change Radar works without it: the decision log is the evidence of who decided what, when and why. Auditing adds a second line: it records a change made outside the Radar page, and the deletion of a decision by a System Administrator. The solution sets the decision log and an exposure's status to be audited, but nothing is recorded until the environment's own auditing is on, which only a System Administrator or System Customizer can do. Audit logs use the environment's log storage capacity. `setup/Test-Install.ps1` reports whether auditing is on and how long it keeps its log, for information.
- When you change **your own** roles in the admin centre, add the new role and save **before** removing System Administrator: without it, the save fails silently. To get System Administrator back, use the environment's **Membership**, **Add me**.

## 8. Optional extras

- **Ask Change Radar:** import `ChangeRadarAsk`, then in Copilot Studio open the agent, **Channels**, **Teams and Microsoft 365 Copilot**, **Add channel**, and share it with the people who'll use it. They need a Change Radar role: the agent reads Dataverse as them. Its own connection reference can be left without a connection at import, and `setup/Test-Install.ps1` reports it as information. That it then answers isn't yet shown: the install test imported it with 0.6.0 and upgraded it to 0.6.1 and then 0.7.0, but put no question to it (runs 7 to 9), so ask it a question to check.
- **Email alerts:** connect Office 365 Outlook (step 6), add `email:` entries to `alert_destinations`, then `./setup/Set-Handlers.ps1 ... -On Notify-Email,Digest-Email -Apply`.
- **Demo data** (evaluation and training environments only, never production). Once loaded, a Change Radar admin can switch it on or off with the **Demo data** switch in the Radar page header (or the `demo_data` setting):
  ```powershell
  ./setup/Import-DemoData.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>' -Apply
  ./setup/Remove-DemoData.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>' -Apply   # to remove it again
  ```

## 9. Check the install

After the first night's runs (collectors from 04:00 UTC, matching at 06:00, rating at 06:30):

- **Operations, Collection runs:** one successful run for each collector, and the access tier you expect.
- **Radar page:** the Overview shows changes in its radar and table, and Keep running shows the review queue; the header shows your access tier. If the page warns that no outcome rules are loaded, run `setup/Import-Config.ps1 -Apply`.
- **Teams:** a card arrives for the first High or Critical rating, and the digest arrives on Monday.
- **Or run the check script**, which confirms all of this and more in one read-only run (solution, flows, connections, variables, settings, seed data, each collector's last run, stopped sources, signals, the reader and its role, the people roles, the decision log, auditing, alert failures), with what to do about anything that isn't right. A collector whose last run failed is a FAIL, and so is a source that has stopped. A Learn feed that followed a redirect, or whose page changed shape, is a WARN:
  ```powershell
  ./setup/Test-Install.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<environment name>'
  ```

## Upgrade

Import each new release's solutions over the installed ones, then load its new starting data. Settings, data and the state of your handlers are kept. Run the scripts from the new release's files: an older `seed/` folder holds older data. Run each one without `-Apply` first and read its plan. If a step doesn't apply to you, skip it.

**Before you upgrade to 0.6.1: the weekly digest gains a block that names people.** From 0.6.1 each weekly digest, the Monday card in Teams and the weekly email, starts with **Needs you**: the changes in your live estate that still need someone. A line can name the person who reviewed or dismissed the change, with the date, and the person it is assigned to, and everyone the digest goes to sees those names. No earlier release put names in the digest. A digest shows the block only while a subscription that sends ratings to it is enabled, normally its own: **Ratings in the digest** for Teams, **Ratings in the email digest** for email. `setup/Set-Handlers.ps1 -On` enables that subscription with the handler's others, so if you switched a digest on that way, it has the block after the upgrade. To have the digest without the block, disable that subscription in the app, under Operations, Subscriptions, along with any subscription of your own that sends ratings to the same digest. Do it before you upgrade, or after it and before the next Monday digest (08:00 UTC): a digest sent in between carries the names. The upgrade leaves each subscription as you set it.

1. **Import the solutions** in this order: ChangeRadarCore, then ChangeRadarHandlers and ChangeRadarAsk if you use them. (Coming from 0.2.0, the order is different: see below.)

   ```powershell
   pac solution import --environment https://<org>.crm.dynamics.com --path ChangeRadarCore_<version>_managed.zip --settings-file deploymentSettings.json --stage-and-upgrade --async
   pac solution import --environment https://<org>.crm.dynamics.com --path ChangeRadarHandlers_<version>_managed.zip --settings-file deploymentSettings.handlers.json --async
   ```

   If you removed your Key Vault Secrets User role after the install (step 4), grant it to yourself again before importing Core, and remove it afterwards.

   Use `--stage-and-upgrade` for Core. A plain import of a higher version updates what's in the new release but never removes what it no longer contains; an upgrade does. **For 0.6.0,** ChangeRadarHandlers has a new connection reference, `crdr_planner`, and a new environment variable, `crdr_plannerplan`: add both to your `deploymentSettings.handlers.json` from the release's `deploymentSettings.handlers.template.json` before you import it. Leave the Planner connection's id empty and the plan as `not set` unless you mean to use the Create-Planner-Task handler, which arrives switched off ([`configure.md`](configure.md)). **For 0.6.1,** there is nothing to add to either settings file: it has no new connection reference or environment variable (install test, run 8). Core gains one column, on the feed table, and the Radar page arrives changed with Core. **For 0.7,** there is nothing to add to either settings file either, and no table, column, role or setting is added. Core brings a changed Radar page and a changed **Change Radar: collect Learn page tables (feeds)** flow; ChangeRadarHandlers and ChangeRadarAsk change only in their version number.
2. **Check that any flow the release adds is on.** A flow that's new in an upgrade can arrive switched off. Existing flows keep their state. In 0.4.0 that's **Change Radar: collect JSON feeds**: switch it on in the solution before you switch on a regulatory feed. `setup/Test-Install.ps1` lists any core flow that's off (install test, run 3). 0.5.1 adds none. 0.6.0 adds two to Core, **Change Radar: check sources** and **Change Radar: raise decision events**. In the trial upgrade both arrived switched on (install test, run 7); check that they are, and switch on either that isn't. Without the first, nobody is told when a source stops being collected; without the second, assigning a change raises no event. Its new handler flow, **Change Radar handler: Create-Planner-Task**, stays off unless you set it up ([`configure.md`](configure.md)). 0.6.1 adds none, and none changed state in its trial upgrade (install test, run 8). 0.7 adds none, and none changed state in its trial upgrade (install test, run 9).
3. **Vocabulary, rules and subscriptions:** `setup/Import-MatchingData.ps1 -Apply`. The plan lists rows that differ from the release's as `keep`. To take the release's version, run it with `-UpdateToSeed`: that undoes your own changes to those rows and deactivates vocabulary values the release doesn't have, so read that plan first. **For 0.6.0,** it adds three subscriptions, all disabled: a stopped source to Teams and by email, and assigned changes to Planner. Switch the Planner one on only with its handler, as [`configure.md`](configure.md) sets out (`setup/Set-Handlers.ps1 -On Create-Planner-Task`): a subscription that's on for a handler that's off leaves its runs queued. If Notify-Teams or Notify-Email is already on, enable its stopped-source subscription in the app, under Operations, Subscriptions. **For 0.6.1,** it adds no subscription and changes none of yours: the two ratings subscriptions keep their names and their on or off state, and from this release each one switches its digest's Needs you block (see the note above step 1). **For 0.7,** it adds no subscription and changes none.
4. **Sources:** `setup/Import-Feeds.ps1 -Apply`. It corrects the address and profile of the feeds you have, and adds the release's new ones **switched off**; add `-Activate <key>` to switch one on. It keeps each feed's Active choice, but resets its name, address, products and profile to the release's, so check the plan if you've changed one. **For 0.5.1,** add `-Activate PP-CHANGES` to collect Microsoft's Power Platform deprecations page. It's a rated source: about 12 more signals to fingerprint and rate. **For 0.6.0,** it adds `AZ-AI`, Microsoft's Azure updates on AI services, switched off; add `-Activate AZ-AI` if you want it. It's a rated source too: each item it brings is fingerprinted and rated. It also corrects the profile of `ML-CSM`, the model retirements for Copilot Studio's Microsoft Copilot harness: Microsoft's page has had one retirements table per provider since December 2026, and the feed found nothing on it under 0.5.1 (install test, run 7). The script has that page read again on the feed's next run (05:15 UTC), so the rows it missed are collected then. **For 0.6.1, once,** after step 1, run it again with `-ClearTableMarkers`: first without `-Apply` to see the plan, then with it. From 0.6.1 each Learn table feed (`ML-CS`, `ML-CSM`, `ML-PR`, and any of your own) remembers how many rows were in scope when it last read its page, and a later run that reads none is reported as a changed page (ADR 0044). The count starts empty, and a feed stores it only when it reads its page, which it otherwise does only when the page changes. The switch clears each Learn table feed's marker, and nothing else, so the next run (05:15 UTC) reads every page and stores its count. Run it once: that next run writes each marker again, so the switch run on a later day would have every page read once more. Three things follow from that first run:
   - A page that is already empty, or unreadable in a way the collector can't see, stores 0. That feed isn't flagged until it has read at least one row.
   - The rows you already hold are compared with the page as 0.6.1 reads it. A signal whose date 0.6.0 took from the wrong row or the wrong heading is updated then; a signal whose date is the same is left alone, and no row you hold is created a second time. That run's name says `in scope N, new or changed M` where an unchanged page would have said `unchanged`.
   - A feed whose profile names a model or date column that its page no longer has records `page shape changed: no column …` at once, and one whose table takes its date from a heading that holds none records `page shape changed: no date in the heading before the table`. Each is reported as stopped once 48 hours have passed since its last good run, at the next of Check sources' 10:00, 14:00, 18:00 and 22:00 UTC checks. So **stopped-source cards for Learn table feeds can arrive in the first days after the upgrade,** if those subscriptions are on. Each is a fault that was there before, now said: fix the feed's profile ([`troubleshooting.md`](troubleshooting.md), section 3).

   If a page really has nothing due and its feed is later reported with `nothing in scope (N when last read)`, accept it with `setup/Import-Feeds.ps1 -EnvironmentUrl <url> -ExpectedEnvironmentName '<name>' -AcceptEmptyPage <key>`, first without `-Apply` to see the plan, then with it. `ML-CS` may be an early case: on the page as saved for the tests on 20 November 2026 its latest retirement is 12 November 2026, so from about 11 February 2027 every row is more than 90 days retired, unless Microsoft has added rows since (the live page wasn't rechecked for this).

   The install test's upgrade to 0.6.1 ran this step as described (run 8). `-ClearTableMarkers` cleared the markers of `ML-CS`, `ML-CSM` and `ML-PR`, and nothing else. The collector, run by hand, stored counts of 12 and 10 for the first two and created or changed no signal; a second run found both unchanged. `ML-PR`, whose page's heading then gave a month with no day, recorded `page shape changed: no date in the heading before the table` on each run, kept its signals, and was reported as stopped at the 10:00 UTC check after its 48 hours had passed; with that environment's **Stopped sources to Teams** subscription enabled for the test, a card went to Teams saying its latest run read nothing. Not yet run in a live environment, only tested in memory: the `no column …` and `nothing in scope (N when last read)` gaps, and accepting an empty page with `-AcceptEmptyPage`.

   **For 0.7,** coming from 0.6.1, there is nothing extra to run; coming from 0.6.0 or earlier, run 0.6.1's `-ClearTableMarkers` step above once, after step 1. From 0.7 a Learn table's heading that gives a month with no day, such as "Upcoming model updates (December 2026)", is read as the first of that month, and its rows aren't taken as passed until the month ends (ADR 0044, item 5, addendum of 28 December 2026). Under 0.6.1 such a heading recorded `page shape changed: no date in the heading before the table`, as `ML-PR`'s did in the 0.6.1 upgrade trial (install test, run 8), and the feed was reported as stopped. A run that records that gap leaves the feed's marker as it was, so the first run after the upgrade (05:15 UTC) reads the page again. If the heading still gives a month with no day, that run reads the table's rows and stores the feed's count, and the next check clears the stopped source. Nothing is sent when a source recovers (ADR 0039). If the heading still says "December 2026" from 1 January 2027, its rows read as retired. The install test's upgrade to 0.7.0 (run 9), with the collector run by hand, had `ML-PR` read its page again with no gap and store a count of 9, and Check sources, run by hand after the other collectors, no longer reported its source as stopped. The nine signals it already held weren't updated: they keep what they held before the upgrade ([`releases.md`](releases.md), 0.7.0, "Known limits").
5. **The regulatory register,** if you use it: `setup/Import-Register.ps1 -Apply`. It loads the release's snapshot and updates the register's signals by id. A provision that's new in the snapshot goes into the next digest's Regulatory change block, if that subscription is on. It never deletes: a provision that's no longer in the snapshot is listed in the plan and left as it is.
6. **Settings:** `setup/Import-Config.ps1 -Apply`. It adds any new settings and never changes yours. 0.6.0 adds four. `source_stopped_hours` and `source_stopped_hours_polled` say how long a source may go uncollected before it counts as stopped. `estate_max_changes_per_run` is the most apps, flows and agents the estate flow saves in one night, and `estate_gone_limit_percent` is the share that may look gone in one night before none is marked ([`configure.md`](configure.md)). 0.6.1 and 0.7 add none.
7. **Attach the new manual fingerprints** (for 0.5.1, if you switched `PP-CHANGES` on): run `setup/Import-MatchingData.ps1 -Apply` again **after that feed has run once** (daily at 05:35 UTC) **and before 05:30 UTC the next day**. This links two of the deprecations to your unmanaged developer environments and Dataverse for Teams environments. If you run it later, the AI prompt has already fingerprinted those signals: check them in Fingerprint review and reject any that are wrong. The exposures appear after the next match run (06:00 UTC), once the estate inventory (04:00 UTC) and, for AI prompts, the Dataverse detail flow (04:30 UTC) have run since the upgrade.
8. **Dates in the text of the notices you already hold** (for 0.6.0, once): `setup/Update-TextDates.ps1 -Apply`, after step 1 and with the **Change Radar: readable summary** flow on. From 0.6.0 a Message Center notice is placed by the date its text gives when Microsoft's own action date has passed. The flow works that date out as a notice arrives or changes, so the notices you held before the upgrade have none until this script starts the flow for them. It writes each notice's key date again, unchanged, and nothing else. The flow it starts stores the date, and writes a notice's readable text again where that differs from what it now works out (3 of 32 notices in the install test, run 7). Run it again without `-Apply` a few minutes later: it should list no notice marked `FILL`. A notice marked `LEFT` has no key date to write again, and is filled when Microsoft next changes it.
9. **Check, after the next morning's runs** (the last starts at 06:30 UTC): `setup/Test-Install.ps1`. It judges each collector by its last run, so a feed that failed before the upgrade still shows FAIL until it has run again.

**A rating that was already None before 0.6.0 keeps its old texts.** From 0.6.0, when the last affected item of a rated change stops matching or is dismissed, the rating's summary, rationale and action are written to say that nothing is affected now, or that nothing counts as affected (ADR 0043; this has passed its tests but hasn't yet happened in a live environment). The upgrade doesn't rewrite a rating that had already dropped to None under an earlier release: its rating and its count of affected items are right, but its texts may still describe items as affected (install test, run 7).

**From 0.2.0 to 0.3.0 or later** (the alerts moved to their own solution, ADR 0023): in step 1, import **ChangeRadarHandlers first**, then upgrade Core. The handler flows are then held by Handlers, so Core's upgrade can drop them without deleting them; they keep their ids, their on or off state and their history (proved in the install test, run 2).

## Uninstall

1. Turn off the flows, then delete the `ChangeRadarAsk`, `ChangeRadarHandlers` and `ChangeRadarCore` solutions, in that order (deleting a managed solution removes its components; deleting Core removes its tables and data).
2. Remove the reader's application user from each detail environment.
3. Delete the reader app registration in Entra ID, and the Key Vault (or just its certificate).
4. Delete the connections you made for it.
