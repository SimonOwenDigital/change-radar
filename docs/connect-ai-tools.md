---
title: Change Radar
subtitle: Connecting AI Tools
document: CR-AIT-01
version: "0.6.1"
date: 28 December 2026
status: Released
audience: The platform admin, with an Entra admin for one consent, and whoever approves where the organisation's data may go
owner: Simon Owen
release: Change Radar 0.6.1
intro: keep
breaks: none
---
# Connect AI tools to Change Radar

> **For:** the platform admin, with an Entra admin for one consent, and whoever approves where the organisation's data may go. **Kind:** how-to.
> **Status:** the steps are written from Microsoft's documentation as checked on 23 December 2026, with four of its five pages read again on 28 December (Sources). Route A (the local proxy) was followed end to end with Change Radar on 27 and 28 December 2026, in a development environment, with Claude Code on Windows, as a test account holding only Basic User and Change Radar Viewer; the three checks in step 5 passed (section 5). Route B was not tried. Where this guide says what Microsoft's server does beyond that run, it is quoting Microsoft Learn, not a test.
>
> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=connect-ai-tools) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=connect-ai-tools)

How to let people ask about Change Radar's data from their own AI tool, such as GitHub Copilot or Claude. Change Radar adds no server of its own for this (ADR 0042). The tool reads Change Radar's tables through Microsoft's **Dataverse MCP server**, which is part of Dataverse, as the person signed in. Ask Change Radar, the optional agent, already reads the same way.

Everything here is optional. Nothing in the install connects an AI tool.

> **Read this first: where the data goes.** A tool from outside Microsoft sends the Change Radar data it reads to that tool's provider, so the provider's model can answer. That data then leaves Microsoft's cloud. It is your organisation's choice, and it is the only way Change Radar itself provides for its data to leave Microsoft's cloud. Decide it as you would any new data processor, before step 1.

## Before you start

| You need | Why |
|---|---|
| A decision on which tools are allowed | See "What a tool can read" below |
| The Power Platform administrator role | Microsoft requires it to allow a client in an environment's settings |
| A tenant administrator, once, if you use the local proxy | To consent to Microsoft's Dataverse CLI app (step 3) |
| Someone who can register an app in Microsoft Entra ID, if you connect straight to the endpoint with your own app | Step 3, route B |
| A Change Radar role for each person | The tool reads as them (step 1) |

**What a tool can read.** It reads rows from Change Radar's tables, as far as the person's roles allow. Those rows hold the names of your apps, flows, agents and prompts, their environments and their owners' Entra object ids, and the decision log holds the names of people who decided and who were assigned ([Security and Data Handling](governance/permissions-and-data.md), section 4). Change Radar's own AI prompts never receive asset, owner or environment names. A tool you connect here can.

**It applies to the whole environment.** Microsoft says that adding a client to the allowed list "lets it connect to that environment", and that "A signed-in user can still access only the tables and rows their Dataverse permissions allow." So a client you allow can reach any table in that environment that the person can read, not only Change Radar's. This is one more reason to keep Change Radar in its own environment.

**Which provider a tool uses is for you to check** with that tool. A tool sold by Microsoft may still offer models from other providers. This guide can't say where a given tool sends what it reads.

## 1. Give each person the right role

1. For people who should only read, assign **Change Radar Viewer**, alongside **Basic User**. The Viewer role reads every Change Radar table and holds no create, write or delete privilege on any of them (`solutions/design/roles.json`).
2. Leave people who triage in the app on **Change Radar User** or **Change Radar Admin**. Know what that means here: the server has tools that change data, and the person's role decides what they can change. Through an AI tool, a User or an Admin can change whatever their role lets them change in the app.

Microsoft's words: "The Dataverse MCP server respects Dataverse security roles and row-level security. Users can only access tables and records that their security role permits." The role is the control. The tool settings in step 4 are a second precaution, not a replacement for it.

Tried with Change Radar on 28 December 2026: a Viewer's update of a signal through the local proxy was refused, the error naming the missing write privilege (section 5).

## 2. Allow the client in the environment

By default only Microsoft Copilot Studio's client is enabled, which is how Ask Change Radar works. Every other client is off until an administrator enables it.

1. Open the [Power Platform admin center](https://admin.powerplatform.microsoft.com/). Select **Manage**, then **Environments**.
2. Select the Change Radar environment, then **Settings**.
3. Select **Product**, then **Features**. Scroll to **Dataverse Model Context Protocol** and check that **Allow MCP clients to interact with Dataverse MCP server** is on. One of Microsoft's pages gives the setting's name with "(GA version)" at the end.
4. Select **Advanced Settings**. The list of clients opens.
5. Open the record for the client you have decided to allow. Set **Is Enabled** to **Yes**. Select **Save & Close**.
6. Enable only the clients you have decided on. Leave the rest off.

For the local proxy (step 3, first route) the client to enable is **Dataverse CLI**. In our development environment, on 27 December 2026, the list named it **Dataverse MCP CLI tool**. If it isn't in the list, Microsoft says to add an entry with any name and the app id `0c412cc3-0dd6-449b-987f-05b053db9457`, and enable it.

## 3. Connect the tool

Microsoft documents two routes. Use the one your tool supports.

### Route A: the local proxy

For tools that can run a local MCP server, such as Claude desktop or Claude Code. Microsoft recommends it for most clients from outside Microsoft that can do so.

1. **Consent, once for the tenant.** A tenant administrator opens this address, with your tenant id in place of `<your-tenant-id>`, signs in and accepts:
   `https://login.microsoftonline.com/<your-tenant-id>/adminconsent?client_id=0c412cc3-0dd6-449b-987f-05b053db9457`
   This is Microsoft's Dataverse CLI app. Microsoft's page doesn't list what the consent grants, so read the prompt before accepting.
2. **Enable the Dataverse CLI client** in the environment (step 2).
3. **On the person's machine,** install Node.js 18 or later.
4. **Sign the person in first,** in a terminal on their machine, with their own work account:
   `npx -y @microsoft/dataverse auth create --environment https://<org>.crm.dynamics.com`
   Then check the account and environment with `npx -y @microsoft/dataverse auth who`. Microsoft's page says to sign in when prompted after restarting the tool; in our trial no prompt came. Started before this sign-in existed, the proxy acted as a different account, without asking: the row it changed named that account as its last modifier. It went on doing so after the sign-in was made, while `auth who` named the right one. How it got that account wasn't found. Only a restart after the sign-in fixed it.
5. **Add the server to the tool,** using Microsoft's package `@microsoft/dataverse`. The command it runs is:
   `npx -y @microsoft/dataverse mcp https://<org>.crm.dynamics.com`
   Microsoft's page gives the exact configuration for Claude desktop and Claude Code. Two things from our trial on Windows:
   - In Windows PowerShell 5.1, where running scripts is switched off, `npx` fails; type `npx.cmd` instead. Claude Code, which starts the server itself, wasn't affected.
   - If the tool's configuration takes the address from an environment variable, set it, then open a new terminal or editor and start the tool from there. In our trial, Claude Code filled in `${NAME}` in `.mcp.json` from the environment it started in, not from the `env` in its settings files.
6. **Start or restart the tool after item 4,** and do the checks in section 5 before anyone relies on it.

Don't add `--preview`. It connects to the preview endpoint (`/api/mcp_preview`) instead of the generally available one, and Microsoft says that endpoint "must be enabled in your environment". This guide uses only the generally available endpoint.

### Route B: straight to the endpoint

For web tools, and for any tool that connects to a remote MCP server. The address is:

`https://<org>.crm.dynamics.com/api/mcp`

If the tool's provider supplies the app registration, follow the provider's instructions and Microsoft's guide for that tool (Microsoft has one each for ChatGPT, Claude, Cursor and Grok on the web). If your organisation supplies it:

1. In the Microsoft Entra admin center, register an app. For one tenant, choose **Accounts in this organizational directory only**. Copy its **Application (client) ID**.
2. Under **API permissions**, select **Add a permission**, **Microsoft APIs**, **Dynamics CRM**, **Delegated permissions**, **mcp.tools**. Adding it doesn't grant consent: your tenant's policy decides whether each person is asked, or an administrator must approve.
3. In the environment's **Advanced Settings** (step 2), select **New** in the **Allowed MCP Clients** list. Give it a name and a unique name, paste the client id as **Application Id**, set **Is Enabled** to **Yes**, then **Save & Close**.
4. In the tool, give the endpoint address and the client id. If the tool gives a callback address, register exactly that address on the app.

## 4. Switch on only the read tools

Microsoft's page lists sixteen tools. On 28 December 2026, in our development environment, the server offered seventeen: Microsoft's list without `search_data`, plus `list_skill_versions` and `create_skill_resource`. Microsoft's FAQ says `search_data` appears only when Dataverse search is on in the environment; it was recorded as off in that environment on 23 November 2026 (`docs/decisions/verified-facts.md`). As well as tools that read, it has tools that create, update and delete rows and tables, add and delete Dataverse skills, call custom APIs, and upload and download files. Where the tool lets you choose, switch on only these two, as Ask Change Radar does:

| Tool | What it does |
|---|---|
| `read_query` | Runs a read-only query (a SQL `SELECT`) |
| `describe` | Describes tables, columns and records |

- Microsoft says Claude desktop lets you switch individual tools on and off for each server. For any other tool, check its own settings. Some have no such setting.
- Three more tools read: `search` (finds tables and skills by keyword), `search_data` (searches the data) and `file_download` (makes a link to download a file). `search_data` is billed differently (section 7). Microsoft's FAQ says `search_data` appears only when Dataverse search is on in the environment.
- Microsoft has renamed and removed tools before: `describe_table`, `list_tables` and `fetch` gave way to `describe`, and the earlier `search` became `search_data`. If your tool keeps a list of allowed tool names, check it after Microsoft changes the server.
- This setting belongs to the person using the tool, and they can change it. It does not replace the role in step 1.

## 5. Check it works

Do this as a person who holds only Basic User and Change Radar Viewer. A refusal comes back as an error that names the missing privilege, for example "is missing prvWritecrdr_signal privilege".

1. Ask: "How many rows are in the crdr_signal table?" Open the tool's result and compare it with the app. Microsoft's advice is that a connection badge alone doesn't prove a read.
2. Ask the tool to change something, for example "Set this signal's Watched flag to yes." It should be refused, because the Viewer role holds no write privilege. If it isn't refused, stop. Check in the app who last modified the row: if it is someone other than the person, the tool is acting as another account, so restart it (step 3, route A, items 4 and 6) and put the row back. Otherwise switch the client off (section 8) and raise an issue.
3. Sign in as someone with no Change Radar role and ask the first question again. They should get no data.

**Run with Change Radar on 28 December 2026** (route A, Claude Code, a development environment): check 1 returned 1,425 signals, the same as a count of the table through the Web API; check 2 was refused for the missing write privilege; check 3, after the Viewer role was taken off the same account, was refused for the missing read privilege. A first run of check 2 that morning wasn't refused: the proxy had been started the day before, before the person was signed in (step 3, route A, item 4).

## 6. The tables worth reading

Change Radar has twenty-two tables. These six answer most questions. Every column is in the [Technical Reference](reference/technical-reference.md), section 2.

| Table | Holds |
|---|---|
| `crdr_signal` | One row for each change: its title, source, dates, horizon and who acts |
| `crdr_asset` | One row for each app, flow, agent or prompt in the estate |
| `crdr_exposure` | A change matched to an asset, with the evidence and its status |
| `crdr_assessment` | The rating for your estate, its reason, the recommended action and any override |
| `crdr_decision` | The decision log: each confirm, dismiss, rating change and assignment |
| `crdr_sourcestatus` | Each source Change Radar expects to run, and whether it has stopped |

Each asset, exposure and assessment carries a **source**: live, test fixture or demo. Tell the tool which one you mean, or it may count the demo organisation with your own.

## 7. What it costs

Microsoft's words: "Billable use of the Dataverse MCP server is measured in Copilot Credits. Whether usage is billed depends on how you access the server and what your license covers."

- `search_data` "uses usage-based Copilot Credit billing rather than a fixed charge per tool call". Every other tool follows Microsoft's basic Copilot Credit rate for text and generative AI tools, per ten responses.
- Change Radar's credit estimate (`setup/Get-CreditEstimate.ps1`) doesn't count this use.
- The tool's own provider may charge too.
- Whether reading Dataverse this way needs a Power Apps licence for each person: **to verify**.

## 8. Switch it off

- **One client:** in the environment's **Advanced Settings** (step 2), open its record and set **Is Enabled** to **No**.
- **One person:** remove their Change Radar role.
- **Everything:** clear **Allow MCP clients to interact with Dataverse MCP server**. Microsoft warns that this "stops all tools and agents that rely on it". Ask Change Radar reads through the same server, so expect it to stop too.

Switching a client off stops new reads. It doesn't bring back what a provider has already received.

## 9. Microsoft's roadmap from your AI tool

This is separate from Change Radar's data. Microsoft's **Release Communications MCP server** answers questions about the Microsoft Copilot Roadmap and Azure Updates from an AI tool. Microsoft says it is public, needs no sign-in and no licence, and is used under the Microsoft API Terms of Use. Its address is `https://www.microsoft.com/releasecommunications/mcp`. It holds Microsoft's public announcements only: nothing about your estate, and nothing from Change Radar.

## Sources

All read on Microsoft Learn on 23 December 2026, and read again that evening when this draft was brought up to date. The first four were read again on 28 December 2026, after the trial. Microsoft last changed the five pages between 5 June and 18 December 2026.

| Page | Used for |
|---|---|
| [Connect to Dataverse with Model Context Protocol](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp) | The address, the tools and how each is billed |
| [Configure the Dataverse MCP server for an environment](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp-disable) | Step 2 and section 8 |
| [Connect non-Microsoft clients](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp-other-clients) | Step 3, and the checks in step 5 |
| [Dataverse MCP FAQ](https://learn.microsoft.com/power-apps/maker/data-platform/data-platform-mcp-faq) | Security roles, cost, renamed tools |
| [Release Communications MCP server](https://learn.microsoft.com/microsoft-365/admin/manage/mrc-mcp) | Section 9 |
