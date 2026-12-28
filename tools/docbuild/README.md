# Document build

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=tools-docbuild-readme) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=tools-docbuild-readme)

Builds the client-facing Word documents from the Markdown in `docs/` (Simon, 2026-11-24: the Markdown is the single source; the Word document is generated from it, never edited by hand).

| Step | Command | Does |
|---|---|---|
| 1. Diagrams | `pwsh -File tools/diagrams/render.ps1` | Draws every figure (`tools/diagrams/figures.py`, one visual language in `crdiagram.py`) to SVG, and renders a 2x PNG fallback with Microsoft Edge |
| 2. Word | `node tools/docbuild/build-docx.mjs docs/architecture.md docs/word/Change-Radar-Architecture.docx` | Cover and document control from the front matter, contents, styled headings and tables, callouts, and each figure on a landscape page |
| 3. Finish | `pwsh -File tools/docbuild/finish-docx.ps1 -Docx docs/word/Change-Radar-Architecture.docx [-PagesDir <folder>]` | Uses Word to fill the contents and page numbers, saves, exports a PDF beside it, and optionally renders every page to PNG for checking |

**The whole set in one go:** `pwsh -File tools/docbuild/build-all.ps1 [-PagesDir <folder>] [-Only install,configure]` draws the diagrams once, then builds and finishes each document it lists (`documents.csv`: source, file name, and stage in the docs pack). Add a document to its list once it is written, not while it is a skeleton.

**Sensitivity labels.** Word adds the signed-in tenant's default sensitivity label, with the tenant id, to every file it saves or exports. `clean-output.py` (run by step 3) removes it from the Word file and the PDF and fails the build if any is left. Never save these documents from Word by hand into the repository: rebuild them.

First time only: `npm install` in `tools/docbuild` (the `docx` and `marked` libraries). Step 1 needs `uv` and Microsoft Edge; step 3 needs Microsoft Word.

**Front matter** (top of the Markdown): `title`, `subtitle`, `document`, `version`, `date`, `status`, `audience`, `owner`, `release`, and optionally `history` (the version history line), `intro: keep` (keep the notes under the Markdown's title as a callout, less the "For:" line the cover already shows) and `breaks: none` (sections don't start a new page: for short how-to and reference documents). Two more let another repository build with these tools: `repository` (named on the control page in place of "Change Radar repository", or of the `product` name's repository) and `licence` (replaces the Apache 2.0 paragraph; the private delivery kit uses it).

**Branding** (another product's documents). Each key is optional and defaults to Change Radar's, so a document that sets none builds with Change Radar's branding, the banner included. The banner is the one exception: it is left out whenever `product` is set, even to "Change Radar", and `banner` is read from the source's own repository, so a document that sets `product` and wants a banner must have its own file there. A document that sets no other branding keys and shouldn't carry the banner (a contract, for example) sets `banner: none`. For the five items marked "`none`" below, `none` or an empty value leaves the item out; for the other keys, an empty value means the default.

| Key | What it sets | Default |
|---|---|---|
| `product` | The product's name: the cover title when `title` isn't set, the logo's alt text, the file's author when `owner` isn't set, and the control page's "Change Radar repository", with this name in its place, when `repository` isn't set | Change Radar |
| `tagline` | The line under the subtitle on the cover (`none`: no line) | Change intelligence for Power Platform and Copilot |
| `logo` | The cover logo: a square SVG, with a PNG of the same name beside it, as a path from the top of the source's repository (`none`: no logo). The build stops if either file is missing | The Change Radar logo in this repository's `docs/brand` |
| `logo_alt` | The logo's alt text | "The (product) logo" when `logo` is set; otherwise the Change Radar logo's description |
| `banner` | A wide strip across the top of the cover, the text width wide, with the logo below it: an SVG, with a PNG of the same name beside it, as a path from the top of the source's repository (`none`: no banner). The build stops if either file is missing | The Change Radar banner in this repository's `docs/brand`, but only when `product` isn't set; with `product` set, no banner |
| `banner_alt` | The banner's alt text | "The (product) banner" when `banner` is set; otherwise the Change Radar banner's description |
| `campaign` | `utm_campaign` on the cover's links | change-radar |
| `story_page`, `story_label` | The cover's second link, after www.empoweryour.world: its page on that site and its text (`story_page: none`: no second link) | blog/change-radar, "The story behind Change Radar" |
| `diagrams` | The control page's sentence on where the diagrams come from (`none`: no sentence) | The diagrams are drawn from code in tools/diagrams. |

Every cover keeps "From Empower Your World" and its link to www.empoweryour.world (Simon, 2026-11-25). The keys don't follow from `product`: a document that sets only `product` still gets Change Radar's tagline, logo, campaign, second link, diagrams line and licence (but not its banner). So another product's document sets `tagline`, `logo`, `campaign`, `story_page` (and `story_label`), `diagrams` and `licence` too, each to its own value or `none` (`campaign` and `licence` have no `none`: give a value), and `banner` if it has one.

**Conventions in the Markdown:** `##` sections start a new page (unless `breaks: none`); `###` and `####` are sub-headings; an image on its own line becomes a numbered figure whose caption is its alt text; a blockquote becomes a callout box; a short introduction before the first figure, with no heading, goes onto the figure's page; links to other repository documents read as plain text in Word.
