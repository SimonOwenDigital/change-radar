# 0024: Apache License 2.0

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0024-apache-licence) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0024-apache-licence)

Date: 2026-11-24. Status: **Accepted** (Simon, 2026-11-24). Reconsidered on 2026-12-28 and kept (Simon; see the addendum). Supersedes the MIT choice in spec §10 item 5, ADR 0001 and ADR 0022 decision 2.

## Context

The repository has carried the MIT licence since the first commit, chosen as the Power Platform community norm. Before the repository goes public, Simon asked for MIT and the Apache License 2.0 to be compared. Both let anyone use, change, share and sell Change Radar, and both disclaim warranty. Apache 2.0 adds:

- a NOTICE file that every copy and derivative must carry, so attribution survives a fork or a rebrand;
- no trademark rights (section 6), so the name "Change Radar" and the Empower Your World name stay with the author;
- an explicit patent grant from every contributor, which some enterprise legal teams look for;
- contributions arrive under the same licence by default (section 5), with no separate contributor agreement.

## Decision

Change Radar is open source under the **Apache License 2.0**. `LICENSE` holds the licence text unchanged (from apache.org, 11,358 bytes); `NOTICE` credits Change Radar and Empower Your World, with one link to empoweryour.world (ADR 0022: link, never reproduce), and says the names aren't licensed.

## Consequences

- Distributions, including the managed solution zips attached to a release, ship with `LICENSE` and `NOTICE`.
- Contributions are accepted under Apache 2.0 (CONTRIBUTING.md).
- The Word documents' control page states the licence; the generated documents are rebuilt.
- Files that someone else changes must say so (section 4b); nothing is needed for Change Radar's own files, and per-file licence headers are optional and not used.
- The licence change is made before the repository goes public, so no MIT release exists to reconcile.

## Addendum, 2026-12-28: a source-available licence weighed, and Apache kept

**Context.** On 28 December 2026 Simon asked: "Should Change Radar be Apache 2.0 or also Source-available using Polyform? Feels like the latter might be more appropriate?" PolyForm Shield 1.0.0 was weighed. Its text was read that day from the PolyForm Project's repository on GitHub (`PolyForm-Shield-1.0.0.md`). Shield's Noncompete clause permits any purpose "except for providing any product that competes with the software or any product the licensor or any of its affiliates provides using the software", and its Competition clause says "Goods and services compete even when provided free of charge". Compared with Apache 2.0, Shield would (this comparison is Claude's reading of the two texts, not a legal opinion):

- stop others providing a product that competes with Change Radar, such as Change Radar itself under another name, whether they charge for it or not;
- also stop anyone else providing a service with it, such as installing, running or supporting it for a client, that competes with one the licensor or an affiliate provides using it;
- keep attribution, through "Required Notice:" lines rather than a NOTICE file; Shield says nothing about the names, and says its terms "do not imply any other licenses";
- have no equivalent of Apache's section 5 for contributions, so a contributor agreement would probably be needed;
- mean Change Radar was no longer open source, so the documents, posts and pages that call it open source would have to change.

Apache's grant is perpetual and irrevocable (its section 2), so the releases already published (0.3.0 to 0.6.0) stay under Apache 2.0 whatever is chosen for later releases.

**Decision.** Change Radar stays under the Apache License 2.0. Simon, 28 December 2026: "So it sounds like Apache is probably best, and certainly at this stage where I'm positioning this as a community tool …"; then, asked to choose between "(keep) stay on Apache 2.0, with a short addendum to ADR 0024 giving only the community-tool reason, as one documents PR for you to merge" and "(shield) go ahead with PolyForm Shield from 0.7.0": "keep Apache, …". Both quotes are cut where they turn to other matters.

**Consequences.** Nothing changes in `LICENSE`, `NOTICE` or the documents. The protections this ADR chose, attribution that survives a fork or a rebrand and no rights to the names, stay the answer to anyone passing Change Radar off as their own. If the licence is reopened, the points above are the starting point. The comparison and these consequences are proposed; agreed if Simon merges #157.
