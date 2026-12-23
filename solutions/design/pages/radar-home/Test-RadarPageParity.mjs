// Runs the radar page's pure functions (between ENGINE:BEGIN and ENGINE:END in radar-home.tsx) against
// tests/radar/radar.json, the same cases engine/ChangeRadar.Radar.psm1 passes. Node 22.6+ (type stripping).
// Usage: node Test-RadarPageParity.mjs
import { readFileSync, writeFileSync, mkdtempSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const page = readFileSync(join(here, 'radar-home.tsx'), 'utf8');
const m = /\/\/ ENGINE:BEGIN\r?\n([\s\S]*?)\/\/ ENGINE:END/.exec(page);
if (!m) { console.error('ENGINE markers not found in radar-home.tsx'); process.exit(2); }
const dir = mkdtempSync(join(tmpdir(), 'radar-parity-'));
const mod = join(dir, 'engine.mts');
writeFileSync(mod, m[1] + '\nexport { estateShown, demoDataValue, getTimeBucket, getItemImpact, getTimelineRow, formatRadarHeadline, getRadarSummary, getTimelineBin, getTimelineWindow, getTimelineBins, inPatternWindow, getSolutionGroups, getSolutionSummary, getRelatedSignals, isDemoDataOn, getRegulatoryItems, sectorLabel, getSignalOutcomes, getOverviewSector, getSignalForce, getCapabilityNeeds, getRiskArea, getAudienceGroup, inOutcomeWindow, getWorkingDays, getTriageStatus, getKeepRunningItems, getPersonaDefaults, outcomeConfigFromRows, getTriageTargets, getAgendaBins, getAgendaItemBin, getSameDocument, getEstateLoading, formatAssetPresence, getPlacementDate, getSignalPlacementDate, textDateLine, getStoppedLine, joinSourceNames, formatSourceDay, toUtcMs, SOURCE_IN_TEXT, decisionKindLabel, decisionReasonLabel, getDecisionReasons, getRatingChoices, testReviewInput, getReviewPlan, getAssignmentView, formatWaitingLine, getDecisionMismatches, selectRecentDecisions, formatWhoActs, testWhoActs, getReviewState, getFixedTextView, getPlannerLine };\n');
const e = await import(pathToFileURL(mod).href);

const spec = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'radar', 'radar.json'), 'utf8'));
const [y, mo, d] = spec.today.split('-').map(Number);
const today = Date.UTC(y, mo - 1, d);
const fails = [];
let n = 0;
const check = (id, actual, expected) => {
  n++;
  const a = JSON.stringify(actual), x = JSON.stringify(expected);
  if (a !== x) fails.push(`${id}: expected ${x}, got ${a}`);
};
for (const c of spec.buckets) check(c.id, e.getTimeBucket(c.keyDate, today), c.expected);
for (const c of spec.impact) check(c.id, e.getItemImpact(c.signal, c.live), c.expected);
for (const c of spec.timeline) check(c.id, e.getTimelineRow(c.signal, today), c.expected);
const s = e.getRadarSummary(spec.summary.signals, today);
for (const k of Object.keys(spec.summary.expected)) check(`summary.${k}`, s[k], spec.summary.expected[k]);
for (const c of spec.regulatory.cases) check(c.id, e.getRegulatoryItems(spec.regulatory.signals, today, c.showOlder, c.jurisdiction, c.timeFrame || '', c.sector || '').map((s) => s.id), c.expected);
for (const c of spec.sectorLabels || []) check(c.id, e.sectorLabel(c.code), c.expected);
for (const c of (spec.sameDocument || { cases: [] }).cases) check(c.id, e.getSameDocument(c.signals), c.expected);
// The estate at scale, as people see it (ADR 0040). The sections must have cases.
if (!spec.estateLoading?.cases?.length || !spec.assetPresence?.cases?.length) { console.error("No cases in 'estateLoading' or 'assetPresence'."); process.exit(2); }
for (const c of spec.estateLoading.cases) check(c.id, e.getEstateLoading(c.runs), c.expected);
for (const c of spec.assetPresence.cases) check(c.id, e.formatAssetPresence(c.asset), c.expected);
for (const c of spec.headlines) check(c.id, e.formatRadarHeadline(c.counts.actionRequired, c.counts.highImpact, c.next), c.expected);
const iso = (ms) => new Date(ms).toISOString().slice(0, 10);
const dayOf = (s) => { const [a, b, c] = s.split('-').map(Number); return Date.UTC(a, b - 1, c); };
for (const c of spec.bins || []) check(c.id, iso(e.getTimelineBin(dayOf(c.day), c.granularity)), c.expected);
for (const c of spec.patternWindow || []) check(c.id, e.inPatternWindow(c.keyDate, today, c.showOlder), c.expected);
for (const c of spec.windows || []) {
  const w = e.getTimelineWindow(c.preset, today);
  const bins = e.getTimelineBins(w);
  check(c.id, { from: iso(w.from), to: iso(w.to), granularity: w.granularity, bins: bins.length, firstBin: iso(bins[0]), lastBin: iso(bins[bins.length - 1]) }, c.expected);
}
// Solution view (ADR 0020): the page's grouping and per-solution summary against tests/solutions/solutions.json, the
// cases engine/ChangeRadar.Solutions.psm1 passes. Membership itself is decided by the detail flow, not the page.
const sol = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'solutions', 'solutions.json'), 'utf8'));
for (const c of sol.groups) check(c.id, e.getSolutionGroups(c.assets, c.membership, c.detailEnvironments), c.expected);
for (const c of sol.related || []) check(c.id, e.getRelatedSignals(c.solutionAssets, c.assetFingerprints, c.signalFingerprints, c.affects, sol.relatedFacets), c.expected);
const solToday = dayOf(sol.today);
for (const c of sol.summary) {
  const rows = e.getSolutionSummary(c.solutions, c.membership, c.exposures, solToday)
    .map((r) => ({ uniquename: r.uniquename, assets: r.assets, items: r.items, highest: r.highest, nextDeadline: r.nextDeadline, action: r.action }));
  check(c.id, rows, c.expected);
}
// demo_data switch (ADR 0022): the same cases engine/ChangeRadar.Config.psm1 passes.
const cfg = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'config', 'config.json'), 'utf8'));
for (const c of cfg.demoData) check(c.id, e.isDemoDataOn(c.value), c.expected);
// The header's demo data switch: what it writes reads back the same way (Simon 2026-11-24).
for (const c of cfg.estateShown) check(c.id, e.estateShown(c.value, c.loaded), c.expected);
for (const c of cfg.demoToggle) check(c.id, [e.demoDataValue(c.on), e.isDemoDataOn(e.demoDataValue(c.on))], [c.writes, c.on]);
// Outcome views (ADR 0031, release plan 0.5.0): the cases engine/ChangeRadar.Outcomes.psm1 passes. The rules come from the
// seed files here; on the page they come back from crdr_config, which configRows.fromRows covers.
const out = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'outcomes', 'outcomes.json'), 'utf8'));
const csv = (name) => {
  const text = readFileSync(join(here, '..', '..', '..', '..', 'seed', name), 'utf8').replace(/^﻿/, '');
  const rows = []; let row = [], cell = '', q = false;
  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (q) { if (ch === '"' && text[i + 1] === '"') { cell += '"'; i++; } else if (ch === '"') q = false; else cell += ch; }
    else if (ch === '"') q = true; else if (ch === ',') { row.push(cell); cell = ''; }
    else if (ch === '\n' || ch === '\r') { if (ch === '\r' && text[i + 1] === '\n') i++; row.push(cell); cell = ''; if (row.some((x) => x)) rows.push(row); row = []; }
    else cell += ch;
  }
  if (cell || row.length) { row.push(cell); rows.push(row); }
  const [head, ...body] = rows;
  return body.map((r) => Object.fromEntries(head.map((h, i) => [h, r[i] ?? ''])));
};
const rules = csv('outcome-rules.csv'), map = csv('capability-map.csv');
const outToday = dayOf(out.today);
for (const c of out.membership) check(c.id, e.getSignalOutcomes(c.signal, rules, map), c.expected);
for (const c of out.placement) check(c.id, e.getOverviewSector(c.signal, rules), c.expected);
for (const c of out.force) check(c.id, e.getSignalForce(c.signal), c.expected);
for (const c of out.capabilities) check(c.id, e.getCapabilityNeeds(c.signal, map), c.expected);
for (const c of out.capabilityKinds) check(c.id, (map.find((m) => m.capability === c.capability) || {}).kind, c.expected);
for (const c of out.riskArea) check(c.id, e.getRiskArea(c.signal), c.expected);
for (const c of out.audienceGroup) check(c.id, e.getAudienceGroup(c.signal), c.expected);
for (const c of out.windows) check(c.id, e.inOutcomeWindow(c.signal, c.range, outToday), c.expected);
for (const c of out.workingDays) check(c.id, e.getWorkingDays(dayOf(c.from), outToday), c.expected);
for (const c of out.triage) check(c.id, e.getTriageStatus(c.exposures, c.targets, outToday), c.expected);
for (const c of out.keepRunning) { const g = e.getKeepRunningItems(c.signals, outToday); check(c.id, { actionDue: g.actionDue.map((s) => s.id), incidents: g.incidents.map((s) => s.id) }, c.expected); }
// "Needs you" (outcomeNeeds) sits outside the ENGINE block and has no engine twin. It is run here from the page's own text,
// so that it stays on the key date (ADR 0041, decision 6).
const needsText = /const RATING_RANK[\s\S]*?\r?\nfunction outcomeNeeds[\s\S]*?\r?\n}\r?\n/.exec(page);
if (!needsText) { console.error('outcomeNeeds not found in radar-home.tsx'); process.exit(2); }
const needsMod = join(dir, 'needs.mts');
writeFileSync(needsMod, m[1] + '\n' + needsText[0] + '\nexport { outcomeNeeds };\n');
const needs = await import(pathToFileURL(needsMod).href);
if (!(out.needs || []).length) { console.error('no "needs" cases in outcomes.json'); process.exit(2); }
for (const c of out.needs) check(c.id, needs.outcomeNeeds({ items: c.items }, c.range, outToday).map((s) => s.id), c.expected);
for (const c of out.personas) check(c.id, e.getPersonaDefaults(c.persona), c.expected);
for (const c of out.configRows.fromRows) {
  const g = e.outcomeConfigFromRows(c.rows);
  check(c.id, { rules: g.rules.map((r) => r.id), map: g.map.map((r) => r.id), problems: g.problems.map((p) => p.key) }, c.expected);
}
// The seed files as config rows (the shape Import-Config.ps1 writes) and back: the same rows and fields.
const toRows = (set, prefix, fields) => set.map((r) => ({ key: prefix + r.id, value: JSON.stringify(Object.fromEntries(fields.map((f) => [f, r[f] ?? '']))), description: r.description }));
const back = e.outcomeConfigFromRows([...toRows(rules, 'outcome_rule.', ['outcome', 'use', 'theme', 'nature', 'impacttype', 'audience', 'flag']), ...toRows(map, 'capability_map.', ['capability', 'kind', 'theme', 'nature', 'audience', 'module'])]);
const byId = (a, b) => (a.id < b.id ? -1 : 1);
check(out.configRows.roundTrip.id, { rules: back.rules, map: back.map, problems: back.problems }, { rules: rules.slice().sort(byId), map: map.slice().sort(byId), problems: [] });
for (const c of out.triageTargets) check(c.id, e.getTriageTargets(c.config), c.expected);
for (const c of out.agenda.bins) { const g = e.getAgendaBins(c.range, outToday); check(c.id, { granularity: g.granularity, count: g.bins.length, first: iso(g.bins[0]), last: iso(g.bins[g.bins.length - 1]) }, c.expected); }
for (const c of out.agenda.itemBin) check(c.id, iso(e.getAgendaItemBin(dayOf(c.keyDate), c.range, outToday)), c.expected);
// The date a notice gives in its text (ADR 0041): where a notice is placed and the line that shows both dates, against
// tests/dates/text-dates.json and the 'placement' cases of tests/radar/radar.json, which engine/ChangeRadar.Radar.psm1 and
// engine/ChangeRadar.Text.psm1 pass. The rule that finds the date runs in the flows, not on the page.
const td = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'dates', 'text-dates.json'), 'utf8'));
for (const c of td.placement) {
  const t = dayOf(c.today || td.today); const p = e.getPlacementDate(c.keyDate, c.actionRequired, c.textDate, t);
  check(c.id, { placementDate: p, bucket: e.getTimeBucket(p, t) }, { placementDate: c.placementDate, bucket: c.bucket });
}
for (const c of td.lines.cases) check(c.id, e.textDateLine(c.keyDate, c.actionRequired, c.textDate), c.expected);
for (const c of (spec.placement || { cases: [] }).cases) {
  const p = e.getSignalPlacementDate(c.signal, today); const sum = e.getRadarSummary([c.signal], today);
  check(c.id, { placementDate: p, bucket: e.getTimeBucket(p, today), retiring: sum.retiring, nextDeadline: sum.nextDeadline ? sum.nextDeadline.keyDate : null },
    { placementDate: c.expected.placementDate, bucket: c.expected.bucket, retiring: c.expected.retiring, nextDeadline: c.expected.nextDeadline });
}
// Say when a source stops (ADR 0039): the line above "Needs you" and its table, against tests/sources/sources.json, the cases
// engine/ChangeRadar.Sources.psm1 passes. The names inside a sentence must be the engine's (the 'expected' case lists every fixed source).
const src = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'sources', 'sources.json'), 'utf8'));
for (const c of src.lines.cases) {
  const g = e.getStoppedLine(c.rows.map((r) => ({ ...r, stopped: r.state === 'stopped' })), Date.parse(c.now));
  const got = { kind: g.kind, lead: g.lead, text: g.text }; const want = { kind: c.expected.kind, lead: c.expected.lead, text: c.expected.text };
  if (c.expected.table) { got.table = g.sources.map((s) => [s.name, s.lastGood, s.latestError]); want.table = c.expected.table; }
  check('sources.' + c.id, got, want);
}
for (const c of src.names.cases) check('sources.' + c.id, e.joinSourceNames(c.names), c.expected);
for (const c of src.inText || []) check('sources.' + c.id, e.SOURCE_IN_TEXT[c.source] || c.name, c.expected);
// The decision log and the review dialog (ADR 0033, ADR 0042 item 1): the cases engine/ChangeRadar.Decisions.psm1 passes.
const dec = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'decisions', 'decisions.json'), 'utf8'));
const decToday = dayOf(dec.today);
for (const c of dec.reasons.cases) check(c.id, e.getDecisionReasons(c.kind).map((r) => e.decisionReasonLabel(r)), c.expected);
for (const c of dec.ratingChoices.cases) check(c.id, e.getRatingChoices(c.current), c.expected);
for (const c of dec.validate.cases) check(c.id, e.testReviewInput(c.review, c.context), c.expected);
for (const c of dec.plan.cases) {
  const signal = c.signal ? { id: c.signal.id, title: c.signal.titleRepeat ? c.signal.titleRepeat.text.repeat(c.signal.titleRepeat.times) : c.signal.title } : dec.plan.signal;
  const g = e.getReviewPlan(signal, c.exposures || dec.plan.exposures, 'assessment' in c ? c.assessment : dec.plan.assessment, c.source, c.review, c.assignment || null);
  if (c.expected.nameLength) { check(c.id, { decisionCount: g.decisions.length, nameLength: g.decisions[0].name.length }, { decisionCount: c.expected.decisionCount, nameLength: c.expected.nameLength }); continue; }
  // Each expected decision lists what it checks; an assignment's three fields are checked only where the case gives them.
  const want = c.expected.decisions || [];
  const shaped = g.decisions.map((d, i) => (want[i] ? Object.fromEntries(Object.keys(want[i]).map((k) => [k, d[k] === undefined ? null : d[k]])) : d));
  check(c.id, { error: g.error, decisions: shaped, updates: g.updates }, { error: c.expected.error || '', decisions: want, updates: c.expected.updates || [] });
}
for (const c of dec.assignment.cases) {
  const g = e.getAssignmentView(c.decisions, c.source, decToday, c.me || '');
  check(c.id, Object.fromEntries(Object.keys(c.expected).map((k) => [k, g[k]])), c.expected);
}
for (const c of dec.waiting.cases) check(c.id, e.formatWaitingLine(c.mine, c.late), c.expected);
for (const c of dec.mismatches.cases) check(c.id, e.getDecisionMismatches(c.exposures, c.decisions), c.expected);
for (const c of dec.recent.cases) check(c.id, e.selectRecentDecisions(dec.recent.decisions, c.source, c.kind, c.days, decToday).map((d) => d.id), c.expected);
for (const k of Object.keys(dec.labels.kinds)) check('kind-' + k, e.decisionKindLabel(k), dec.labels.kinds[k]);
for (const k of Object.keys(dec.labels.reasons)) check('reason-' + k, e.decisionReasonLabel(k), dec.labels.reasons[k]);
// Who acts, 'Reviewed by' and nothing affected any more (ADR 0042 items 2 and 3, ADR 0043): the cases the engine passes.
const who = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'assessment', 'who-acts.json'), 'utf8'));
for (const c of who.labels.cases) check(c.id, e.formatWhoActs(c.code), c.expected);
for (const c of who.filter.cases) check(c.id, e.testWhoActs(c.code, c.filter), c.expected);
const rev = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'decisions', 'review.json'), 'utf8'));
for (const c of rev.cases) {
  const g = e.getReviewState(c.decisions, c.source, !!c.fixedText);
  check(c.id, { state: g.state, text: g.text, short: g.short, earlier: g.earlier }, { state: c.expected.state, text: c.expected.text, short: c.expected.short, earlier: c.expected.earlier || '' });
}
const none = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'assessment', 'nothing-affected.json'), 'utf8'));
for (const c of none.page.cases) check(c.id, e.getFixedTextView(c.model, c.overrideImpact), c.expected);
// The Planner line (ADR 0042 item 1): the cases engine/ChangeRadar.Handlers.psm1 passes.
const plannerCases = JSON.parse(readFileSync(join(here, '..', '..', '..', '..', 'tests', 'handlers', 'planner.json'), 'utf8'));
for (const c of plannerCases.line.cases) check('planner-' + c.id, e.getPlannerLine(c.handlerOn, c.taskId, c.assigned), c.expected);
for (const f of fails) console.log('FAIL ' + f);
console.log(`${n - fails.length} of ${n} passed.`);
process.exit(fails.length ? 1 : 0);
