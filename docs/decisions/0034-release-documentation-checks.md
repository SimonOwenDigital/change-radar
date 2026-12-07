# 0034: Release documentation checks: what ships must describe what's released

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0034-release-documentation-checks) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0034-release-documentation-checks)

Date: 2026-12-07. Status: **Accepted** (Simon, 7 December 2026: "let's make sure this doesn't happen again for any packages like this in the future").

## Context

Release 0.5.0 rebuilt the Radar page and added a Change Radar Viewer role. The release passed every engine suite, page parity, an install test and browser checks against an independent record. It still shipped with documents describing the 0.4 page:

- **Six architecture diagrams** still said "priority matrix", "matrix, timeline", "3 roles", and "19 cloud flows" (wrong since 0.4.0).
- **The acceptance pack** still asked to "compare a tile with the matching view", though the tiles were gone.
- **The technical reference** carried a typed description of the page from 0.4.
- **The security diagram's PNG** kept the 0.4 roles after its SVG changed. Word uses the PNG as its fallback.

**Why:**

1. The documents were reviewed by searching their text for old terms. The diagram source, `tools/diagrams/figures.py`, wasn't searched.
2. Counts were typed by hand in the diagrams.
3. The docs pack's "every document stamped for this release" rule didn't cover the diagrams, so stamping could pass without them being read.
4. The renderer counted an existing PNG as done.

## Decision

Four checks. Each fails the build, not a reviewer's attention.

1. **Counts aren't typed.** The diagrams read the number of tables, flows and roles, and the role names, from the unpacked solutions, as the technical reference already did. `engine/ChangeRadar.DocChecks.psm1` `Get-SolutionFacts` reads the same facts. A count of security roles, roles or tables in a shipped document that disagrees with the solutions fails the check (`Test-DocCount`). The release notes are history and keep each release's own counts, so they're left out.
2. **Retired terms.** `tests/docs/retired-terms.csv` lists the words and phrases a release retires, with the release, the reason, and where they may stay (decision records and the release notes, as history). Any of them in a shipped document, the README or the diagram source fails the check (`Find-RetiredTerm`). **When a release changes or removes something people see, its terms go on the list in the same PR.**
3. **Diagrams carry the review stamp.** `figures.py` has `REVIEWED_FOR`, and `setup/dev/New-DocsPack.ps1` refuses a release pack while it names another release, as it does for each document's front matter. The pack also refuses while the documentation checks fail.
4. **Every PNG is rendered from its current SVG.** `tools/diagrams/render.ps1` deletes each PNG before rendering, waits for the new one, and records both files' SHA-256 in `docs/diagrams/rendered.json`. A diagram whose SVG or PNG doesn't match that record fails the check (`Test-RenderedDiagram`).

`engine/Invoke-DocTests.ps1` runs them against `tests/docs/cases.json` (cases first, with a failing example of each) and against the real shipped files. `setup/dev/New-Release.ps1` runs it with every other suite, so a release can't be built while any fails.

## Consequences

- **The 0.5.0 documents are corrected** and republished as documents only: the public repository and the documentation pack on the existing v0.5.0 release. The solutions don't change. `Publish-Public.ps1 -DocsCorrection` commits corrected documents on top of a tagged release and leaves the tag on the release's own commit; without it, a tagged version is refused.
- **A release that changes the page needs its retired terms listed.** That's one CSV line per term, reviewed in the PR.
- **The checks catch drift, not meaning.** A document that's wrong in new words still needs a reader. Stamping a document or the figures for a release still means reading it.
- **The same pattern fits other packages EYW ships.** Counts are read, not typed; retired terms are listed; rendered images carry a record. Proposed to eyw-system for its standards.
