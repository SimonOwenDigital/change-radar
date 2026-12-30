---
title: Change Radar
subtitle: Configuration Reference
document: CR-CFG-01
version: "0.7.0"
date: 30 December 2026
status: Released
audience: The platform admin
owner: Simon Owen
release: Change Radar 0.7.0
intro: keep
breaks: none
---
# Configure

> **For:** the platform admin. **Kind:** reference.
> Every setting below lives in the `crdr_config` table (Change Radar app, **Operations**, **Config**). `setup/Import-Config.ps1` creates any that are missing with the default shown, and never overwrites one you've changed. This table is generated from `seed/config.csv`.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=configure) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=configure)

## Settings

| Key | Default | What it does |
|---|---|---|
| `fingerprint_confidence_threshold` | `0.7` | Signal facets below this confidence go to the review queue instead of matching |
| `abandoned_flow_days` | `180` | A flow with no run in this many days counts as abandoned |
| `estate_impact_max` | `4` | Clamp for the additive estate impact score (1 Low to 4 Critical) |
| `estate_max_changes_per_run` | `1000` | From 0.6. Most new and changed apps, flows and agents the estate flow saves in one night, and most it marks as gone (ADR 0040). Each one saved costs about 25 Power Automate actions, so this stops a first load or an upgrade using the day's allowance. What's over waits for the next night. 0 = no limit |
| `estate_gone_limit_percent` | `20` | From 0.6. If more than this percentage of the stored apps, flows and agents, and more than 20 of them, look gone in one night, none are marked and the run is `INCOMPLETE` (ADR 0040). It usually means the connection's account lost access to part of the tenant. Raise it for one night if they really went |
| `poll_minutes_service_health` | `15` | Graph service health poll interval |
| `poll_minutes_message_center` | `60` | Graph Message Center poll interval |
| `digest_day` | `Monday` | Weekly digest day |
| `poll_hours_roadmap` | `24` | Roadmap poll interval (the roadmap flow runs daily at 05:00 UTC) |
| `horizon_now_days` | `14` | Message Center posts with an action-required date within this many days (or past) are Now (ADR 0007) |
| `horizon_imminent_days` | `90` | Message Center posts with an action-required date within this many days are Imminent (ADR 0007) |
| `source_stopped_hours` | `48` | From 0.6. A source that runs once a day (a feed, the roadmap, the estate inventory, horizons, fingerprint, match, assess, Dataverse detail) counts as stopped after this many hours without a good run (ADR 0039) |
| `source_stopped_hours_polled` | `6` | From 0.6. Service health and Message Center, which run many times a day, count as stopped after this many hours without a good run (ADR 0039) |
| `feed_user_agent` | *(not set)* | The User-Agent the feed collectors send. legislation.gov.uk's fair use policy requires one that names you and gives contact details, for example `ExampleOrg-ChangeRadar (it-team@example.org)`. Without this row the collectors send `change-radar-collector/0.4 (+https://github.com/SimonOwenDigital/change-radar)`. Set it before switching on the UK feed (ADR 0028), with `setup/Import-Config.ps1 -FeedUserAgent '<value>' -Apply` (from 0.4.1) or in the app. The script refuses a value that is blank, longer than 200 characters, on more than one line, or without a web address or an email address. Don't leave the row empty: an empty value is sent as it is |
| `graph_services` | `Power Apps;Power Apps in Microsoft 365;Microsoft Power Automate;Microsoft Power Automate in Microsoft 365;Microsoft Copilot (Power Platform);Microsoft Dataverse;Power Platform;Power Pages;Microsoft Copilot (Microsoft 365);Dynamics 365 Apps` | Graph service names (exact, semicolon-separated) whose service health issues and Message Center posts are collected. Copilot Studio appears as Microsoft Copilot (Power Platform) |
| `horizon_recent_days` | `30` | Message Center "plan for change" posts published within this many days are Imminent (ADR 0007, amended) |
| `horizon_roadmap_days` | `45` | Roadmap items still in development whose GA month starts within this many days are Imminent (ADR 0007, amended) |
| `detail_environments` | `` | Dataverse environment URLs (semicolon-separated) where the reader app user exists and the Dataverse detail flow reads component detail (ADR 0008). Empty: no detail is collected |
| `fixture_solutions` | `ChangeRadarFixtures` | Solution unique names (semicolon-separated) whose apps and flows are fixtures: the detail flow labels them source = fixture (spec §15.2, ADR 0008) |
| `fingerprint_signal_ids` | `` | Signal external ids (semicolon-separated) the fingerprint flow is limited to; empty means every in-scope signal. Use to cap Copilot credit use while testing (ADR 0009) |
| `alert_destinations` | `` | Where Change Radar alerts go (ADR 0011 addendum): entries separated by ';', each chat:<user principal name> (Teams chat with the Flow bot), channel:<team id>/<channel id> (Teams channel, as the Flow bot) or email:<address> (sent by Notify-Email and Digest-Email, which ship off). Set at install, never in the repo. Bad entries are reported on the handler run and the others are still sent |
| `alert_recipient` | `` | Older setting, still read: one user principal name, treated as one more chat: entry in alert_destinations. Set at install, never in the repo (ADR 0011). With neither setting, handlers record the run as failed and post nothing |
| `app_url` | `` | Change Radar app URL (environment URL + main.aspx?appid=...), used for card links. Set at install (ADR 0011) |
| `deadline_days` | `14;3` | Days before an action-required key date when a deadline card is sent, for signals with live exposure (spec §7) |
| `rating_scope` | `window` | Which signals the assess flow rates: window (Now, Imminent, key date within 183 days, or exposed; ADR 0012) or all (every active signal except service health, once; ADR 0012 addendum 2026-11-22, within the 500-credit cap) |
| `rating_max_per_run` | `25` | Most signals the assess flow rates in one run (0 = no cap). A credit safeguard: new installs start at 25 so the first night can't run up a large bill; raise it once the cost is known |
| `assessment_max_per_run` | `25` | Most estate assessments the assess flow sends to the prompt in one run (0 = no cap). Separate from `rating_max_per_run`. An exposed signal over the cap is deferred, not skipped: it is assessed on a later run. Usually only a few a night; a large estate change or switching demo data on can need many |
| `catchup_max_per_run` | `100` | Higher per-run cap for the first weeks of an install, while the backlog of Microsoft's existing changes is fingerprinted and rated. Used by fingerprint, rating and estate assessment until `catchup_until`; it never lowers a cap. 0 = no catch-up |
| `catchup_until` | set at install | Date (yyyy-MM-dd) the catch-up ends; from that date the normal caps apply. `Import-Config.ps1` sets it to the install date + 14 days (`-CatchupDays`) when it first creates the setting on a fresh install, and never changes it after. Clear it to end catch-up early. Ignored unless it's a yyyy-MM-dd date within the next 120 days. Each fingerprint and assess run's summary shows the caps it used |
| `fingerprint_max_per_run` | `25` | Most signals the fingerprint flow sends to the prompt in one run (0 = no cap). A credit safeguard: new installs start at 25 so the first night can't run up a large bill; raise it once the cost is known |
| `triage_target_days` | `2` | Working days a new exposure should wait for review at most (ADR 0030). The Radar page's Keep running view shows the oldest waiting against it; nothing is sent when it's missed. A whole number, 0 or more |
| `triage_target_days_critical` | `1` | The same, for an exposure on a change rated Critical for your estate |
| `demo_data` | `off` | Synthetic demo data (ADR 0022): on or off. Off: the match and assess flows skip it (no credits spent on it) and the Radar page hides it; nothing is deleted. Load it with setup/Import-DemoData.ps1 and remove it with setup/Remove-DemoData.ps1. Never load it in production. |

**Install values** (tenant data, never in the repo) are set with `Import-Config.ps1`: `alert_recipient`, `alert_destinations`, `detail_environments`; `app_url` is worked out from the environment.

**Credit safeguards:** `rating_scope`, `rating_max_per_run`, `assessment_max_per_run`, `fingerprint_max_per_run`, the catch-up pair (`catchup_max_per_run`, `catchup_until`) and `demo_data` control how many AI Builder prompt calls run. See [`requirements.md`](requirements.md#3-credits-what-the-ai-costs).

## Environment variables

Set at import, in the deployment settings file (`deploymentSettings.template.json`):

| Variable | What to put in it |
|---|---|
| `crdr_tenantid` | Your Microsoft Entra tenant id |
| `crdr_readerclientid` | The reader app registration's application (client) id |
| `crdr_readercertificate` | The Key Vault secret holding the reader certificate: `/subscriptions/<id>/resourceGroups/<rg>/providers/Microsoft.KeyVault/vaults/<vault>/secrets/<name>` |
| `crdr_plannerplan` (ChangeRadarHandlers, `deploymentSettings.handlers.template.json`; optional) | Only for the Create-Planner-Task handler: where it makes tasks, as `<group id>/<plan id>`, or `<group id>/<plan id>/<bucket id>` to put them in one bucket. It ships with the default `not set`, which names no plan: leave it as it is unless you switch that handler on |

## Connection references

| Reference | Connector | Whose connection |
|---|---|---|
| `crdr_dataverse` | Microsoft Dataverse | The connection owner (System Administrator in the Change Radar environment, as the Prerequisites say) |
| `crdr_powerplatformadmin` | Power Platform for Admins V2 | An account that is a Global Reader (least privilege) or Power Platform administrator |
| `crdr_teams` | Microsoft Teams | The account cards are posted as (ChangeRadarHandlers, `deploymentSettings.handlers.template.json`) |
| `crdr_outlook` | Office 365 Outlook | The mailbox email alerts are sent from (ChangeRadarHandlers; optional) |
| `crdr_planner` | Planner | The account Planner tasks are made as (ChangeRadarHandlers; optional). It must be a member of the group that owns the plan in `crdr_plannerplan` |

**Create a Planner task.** This handler makes one Planner task for each change that someone assigns in the review dialog, and updates it when the change is assigned again: the new person is added, but in the one trial so far the person before stayed on the task, so take them off in Planner by hand ([release notes](releases.md), 0.7.0, "Known limits"). It writes outside Change Radar, so it ships off. To switch it on: set `crdr_plannerplan`, bind a connection to `crdr_planner`, then run `setup/Set-Handlers.ps1 -On Create-Planner-Task -Apply`, which turns on its flow and its subscription together; without `-Apply` it shows the plan. It warns, with or without `-Apply`, if the connection or the plan is missing, but doesn't stop. `setup/Test-Install.ps1` checks both while it is on. It is new in 0.6.0. A task was first made with it in 0.7.0's upgrade trial, in a test environment, for a person who isn't a member of the plan's group (install test, run 9, step 28); try it in a test environment first. What it writes, where and as whom is in [Permissions and data](governance/permissions-and-data.md), section 6. If someone deletes a task in Planner, the handler's next update of it fails and says so: clear **Planner task** on the signal's form, and the next assignment makes a new one.

## Data you can change in the app

| What | Where | Seeded from | Guide |
|---|---|---|---|
| Sources (feeds) | Operations, Feeds | `seed/feeds.csv`, `seed/feed-profiles/` | [`add-a-signal-source.md`](add-a-signal-source.md) |
| Regulatory register | Signals (external ids starting `REG-`); not edited in the app | `seed/regulatory-register.json`, the cross-sector edition of the EYW regulatory register, loaded by `setup/Import-Register.ps1`; a full edition with the sector rows loads with `-SnapshotPath` | ADR 0028 |
| Vocabulary | Operations, Vocabulary | `seed/vocabulary.csv` | [`extend.md`](extend.md) |
| Matching rules | Operations, Rules | `seed/rules.csv` | ADR 0009 |
| Tenant settings Change Radar checks | Operations, Tenant settings | manual row | ADR 0009 |
| Watch topics | Radar, Watch list | `seed/watches.csv` | ADR 0015 |
| Outcome rules: which changes belong to which outcome on the Radar page | Operations, Config: one setting per rule, `outcome_rule.<id>` | `seed/outcome-rules.csv`, loaded by `setup/Import-Config.ps1` | Below |
| Capability map: the capabilities the coming changes point at | Operations, Config: one setting per row, `capability_map.<id>` | `seed/capability-map.csv`, loaded by `setup/Import-Config.ps1` (`-CapabilityMapPath` loads another map) | Below |
| Subscriptions (which events go to which handler) | Operations, Subscriptions; switch a handler's together with its flow using `setup/Set-Handlers.ps1` | `seed/subscriptions.csv` (all disabled) | ADR 0011, ADR 0023 |

**Subscriptions new in 0.6.0,** all disabled like the rest:

| Subscription | Event | Handler | What it does |
|---|---|---|---|
| Stopped sources to Teams | `collection.stopped` | Notify-Teams | A card when a source stops (a feed, service health, Message Center or another collector has gone too long without a good run), and every 7 days while any is still stopped (ADR 0039) |
| Stopped sources by email | `collection.stopped` | Notify-Email | The same as email |
| Assigned change to Planner | `decision.assigned` | Create-Planner-Task | A Planner task for each assigned change (above). It writes outside Change Radar |

`setup/Set-Handlers.ps1 -On <handler> -Apply` enables every subscription of that handler, these included. A stopped-source card was sent to Teams in the upgrade trial of 0.6.1 (install test, run 8); no stopped-source email has yet been sent for real: in the upgrade trial of 0.7.0 no source was seen to stop while the email handler was on (run 9, step 36).

**From 0.6.1, two subscriptions switch the digests' Needs you block.** **Ratings in the digest** (Digest-Weekly) and **Ratings in the email digest** (Digest-Email) keep their names, ship disabled, and now decide whether that digest starts with **Needs you**: what in the live estate still needs someone, which can name who reviewed a change and who it is assigned to. Each digest has its own, so the block can be on in Teams and off by email. `setup/Set-Handlers.ps1 -On` enables it with the digest's other subscriptions; to have the digest without names, disable it here afterwards. The digest looks for any enabled row with its handler and the event `assessment.rated`, not for this name, so a renamed row, or one of your own that sends ratings to the same digest, also switches the block on: disable those too. An enabled row whose handler was typed in another case (`digest-weekly`) still switched the block on in the development environment on 28 December 2026; whether ratings are still queued for the digest through such a row hasn't been tried.

## Outcome rules and the capability map

The Radar page sorts changes into six outcomes (Keep running, Obligations, Value, Capability, Adoption, Estate) by rules, so admins can tune them without a new release. Each rule is one setting whose value is a short JSON object; `setup/Import-Config.ps1` loads them from the seed files, creates a rule a release adds, and keeps any rule you've changed.

- **A row matches** when every condition it sets holds: `theme` and `nature` match exactly, `impacttype` is a rating's impact type, `audience` matches as a case-insensitive part of the change's audience, and `flag` is `incident`, `action` or `exposure`. A cell can list alternatives separated by `|`, and a leading `!` means none of them.
- **Outcome rules** (`outcome_rule.<id>`): `outcome` is `run`, `obl`, `val`, `cap`, `ado` or `est`; `use` is `both` (which outcomes a change belongs to, and where it sits on the Overview) or `place` (the Overview only). A change sits in one Overview sector: the first outcome that matches, in the order Estate, Keep running, Obligations, Capability, Adoption, Value.
- **The capability map** (`capability_map.<id>`): a `capability` and its `kind` (`benefit` or `cope`). A capability can have several rows; any one matching counts. Membership of the Capability outcome comes from this map. The `module` column is empty in the shipped map; a delivery partner can load its own map with `-CapabilityMapPath`.
- **A rule the page can't read** (not JSON, or missing its outcome or capability) is skipped, and the page says which one, so the rest still work.
- **Tests:** `tests/outcomes/outcomes.json` describes every rule's behaviour, with a case for each and a near miss. Run `engine/Invoke-OutcomeTests.ps1` after changing a seed file.
