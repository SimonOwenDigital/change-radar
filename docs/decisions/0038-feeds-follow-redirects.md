# 0038: Feeds follow redirects

> **From:** [Empower Your World](https://www.empoweryour.world/?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0038-feeds-follow-redirects) · [The story behind Change Radar](https://www.empoweryour.world/blog/change-radar?utm_source=github&utm_medium=docs&utm_campaign=change-radar&utm_content=0038-feeds-follow-redirects)

Date: 2026-12-15. Status: **Accepted** (Simon, 15 December 2026: "96 merged", after a merge request that named these choices; recorded on the pull request). Simon asked for the redirect change on 15 December 2026 ("yes, start on 0.5.1 with the redirect change").

## Context

Microsoft moved the Microsoft 365 Copilot release notes. The old address redirects twice (HTTP 301, then 301 again), on the same site. The cloud flow HTTP action doesn't follow redirects (`verified-facts.md`, spike T12), so feed `M365RN` failed every day from 9 December 2026 until its address was changed on 15 December. A browser shows nothing wrong, and `Test-Install.ps1` passed the feed, because it only looked for a run, not for a failed one.

Microsoft will move pages again. Each move would stop a feed in every installation until someone changed an address.

## Decision

1. **Look before reading.** A collector requests the feed's address and reads `Location`, up to 3 redirects (301, 302, 303, 307 or 308). If that request fails for any other reason, the address is used as it is, and reading the page decides whether the feed failed. The request is a `GET`, not a `HEAD`: for a moved page that isn't in its cache, Learn answers `HEAD` with an empty 200 and only `GET` with the 301 (`verified-facts.md`, 15 December 2026).
2. **Same site and `https` only.** A redirect to another host isn't followed. The outbound hosts in `requirements.md` stay true, and a feed can't be sent to a site nobody chose.
3. **Follow only where the reader recognises its page:** `learnpage_tables` (tables matched by their headers) and `learnpage_sections` (dated sections). A page of another kind gives a gap or a failure, not false signals.
4. **Don't follow for `webpage_sections`** (licensing pages, the deprecations page, Book of News) **or `rss`.** These read any heading or any item, so a wrong page or feed would look full of changes. A wrong feed's newest date would also become the marker, and items from the right feed could then be skipped. The run still fails, and now names the new address.
5. **Always say so.** A redirected run records the gap `address redirects to <address>`. The address in `crdr_feed` is never changed by a flow: a person checks it and changes it.
6. **A Learn page without its expected tables or dated sections is a gap that repeats.** The gap is `page shape changed: …`. The page isn't recorded as read, so the gap comes back every day until someone fixes the address or the profile. Before, a release notes page gave no gap, and a tables page gave it only once.
7. **`Test-Install.ps1` reads the gaps:** a collector whose last run failed is now FAIL, and a feed that was redirected or whose page changed shape is WARN, with the fix.

The PDF and JSON collectors are unchanged. The PDF collector already reads its fwlink's `Location` (ADR 0019).

## Alternatives

- **Only correct the address.** Done for `M365RN`, but it leaves the next move to fail in the same way.
- **Follow for every kind.** Simpler, but it risks false signals from web pages and RSS (point 4). Following RSS after checking the feed's title was considered too. It needs a new profile key, and no RSS feed has moved since we added it.
- **Follow to any site.** Rejected: it would break the list of outbound hosts.
- **Look with `HEAD`.** Lighter, and the first version did this. It worked in one live test and failed in the next, because the answer depends on Learn's cache.

## Consequences

- **Cost:** one extra request per run for each Learn, web page and RSS feed, and one more for each redirect followed.
- **In run history,** a redirect shows as a failed `Look_1` inside a run that succeeded. That's how the HTTP action reports a 301.
- **No repeats:** a signal's id doesn't include the page's address, so following a redirect raises nothing again.
- **Tests:** `tests/feeds/redirects.json` (14 cases) and `feed-47` to `feed-49`, written before the code. An independent review found that RSS feeds can't recognise a wrong feed, and that the page shape gap lasted only one run. Points 4 and 6 are the corrections. A second live test found that `HEAD` can't be relied on (point 1).
- **pp-lab, 15 December 2026,** with the feed's address changed for each test, then restored:

| Test | Result |
|---|---|
| `M365RN` at its old address, then 6 times at old addresses with a unique query, so that Learn's cache couldn't hold them | Succeeded all 7 times: 40 in scope, 0 new or changed, gap names the new address |
| `M365RN` at a page with no dated sections, and `ML-PR` at a page without its tables, twice each | No signals; the gap appeared both times, and the stored marker didn't change |
| `M365RN` at an address that redirects to another site | Failed: "not followed (not an https address on the same site)" |
| `PPBLOG` (RSS) and `PP-CHANGES` (web page) at addresses that moved | Failed (HTTP 301), gap names the new address, no signals written |
| All four flows at the normal addresses | Succeeded, no gaps on the feeds checked |
