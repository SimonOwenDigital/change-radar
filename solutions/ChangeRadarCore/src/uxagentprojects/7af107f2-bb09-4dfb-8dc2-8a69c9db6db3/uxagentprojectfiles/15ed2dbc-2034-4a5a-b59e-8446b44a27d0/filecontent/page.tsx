import * as React from 'react';
import {
  makeStyles,
  tokens,
  Badge,
  Button,
  Card,
  Caption1,
  Dialog,
  DialogActions,
  DialogBody,
  DialogContent,
  DialogSurface,
  DialogTitle,
  Input,
  Label,
  Link,
  MessageBar,
  MessageBarActions,
  MessageBarBody,
  Select,
  Spinner,
  Subtitle2,
  Switch,
  Table,
  TableBody,
  TableCell,
  TableHeader,
  TableHeaderCell,
  TableRow,
  Text,
  Textarea,
  Title2,
  ToggleButton,
} from '@fluentui/react-components';
import { ArrowClockwiseRegular, ChevronDownRegular, ChevronRightRegular, DismissRegular, EyeRegular, ListRegular, OpenRegular, WarningRegular } from '@fluentui/react-icons';
import type {
  DataTable,
  GeneratedComponentProps,
  ReadableTableRow,
  WritableTableRow,
  crdr_asset,
  crdr_assessment,
  crdr_collectionrun,
  crdr_exposure,
  crdr_signal,
  crdr_solution,
  crdr_solutionmember,
  crdr_signalfingerprint,
  crdr_assetfingerprint,
  crdr_config,
  crdr_feed,
} from './RuntimeTypes';

// ENGINE:BEGIN
// Radar logic (ADR 0012). Mirrors engine/ChangeRadar.Radar.psm1 and must reproduce tests/radar/radar.json.
// Pure functions: no React, no Dataverse, no clock. "today" is always passed in as a UTC day (epoch ms).

type EngineLive = { estateImpact?: string | null; overrideImpact?: string | null } | null | undefined;
type EngineSignal = {
  id?: string;
  title?: string;
  source?: string | null;
  horizon?: string | null;
  keyDate?: string | null;
  textDate?: string | null;
  dateLabel?: string | null;
  actionRequired?: boolean | null;
  genericImpact?: string | null;
  nature?: string | null;
  jurisdiction?: string | null;
  sectors?: string | null;
  live?: EngineLive;
};
type ItemImpact = { impact: string; basis: string };
type RadarSummary = {
  regulatory: number;
  incidentsActive: number;
  actionRequired: number;
  highImpact: number;
  retiring: number;
  futureRoadmap: number;
  nextDeadline: { id: string | undefined; keyDate: string; title: string | undefined } | null;
  headline: string;
};

const DAY_MS = 86400000;
const HIGH_IMPACTS = ['high', 'critical'];
const RETIRING_NATURES = ['deprecation', 'breaking'];

// A date-only string (yyyy-MM-dd) or an ISO date-time, read as a UTC calendar day. Never local time.
function toUtcDayMs(value: string | null | undefined): number | null {
  if (!value) return null;
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(value));
  if (!m) return null;
  if (String(value).length > 10) {
    const t = Date.parse(String(value));
    if (isNaN(t)) return null;
    const d = new Date(t);
    return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate());
  }
  return Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
}

function formatUtcDay(ms: number): string {
  const d = new Date(ms);
  const mm = String(d.getUTCMonth() + 1).padStart(2, '0');
  const dd = String(d.getUTCDate()).padStart(2, '0');
  return d.getUTCFullYear() + '-' + mm + '-' + dd;
}

function getDaysToLand(keyDate: string | null | undefined, todayMs: number): number | null {
  const kd = toUtcDayMs(keyDate);
  if (kd === null) return null;
  return Math.round((kd - todayMs) / DAY_MS);
}

// landed (past), next30 (0-30 days), m1to3 (31-91), m3to6 (92-183), later (184 or more), nodate (no key date).
function getTimeBucket(keyDate: string | null | undefined, todayMs: number): string {
  const d = getDaysToLand(keyDate, todayMs);
  if (d === null) return 'nodate';
  if (d < 0) return 'landed';
  if (d <= 30) return 'next30';
  if (d <= 91) return 'm1to3';
  if (d <= 183) return 'm3to6';
  return 'later';
}

// Live override, else live estate rating (when the estate still has exposure), else the signal's generic rating.
function getItemImpact(signal: EngineSignal | null | undefined, live: EngineLive): ItemImpact {
  const ov = live ? live.overrideImpact : null;
  const est = live ? live.estateImpact : null;
  const gen = signal ? signal.genericImpact : null;
  if (ov) return { impact: String(ov), basis: 'override' };
  if (est && est !== 'none') return { impact: String(est), basis: 'estate' };
  if (gen) return { impact: String(gen), basis: 'generic' };
  return { impact: 'unrated', basis: 'none' };
}

// Regulatory change (ADR 0028): unrated, says nothing about the estate, so it has its own section only.
function isRegulatory(signal: EngineSignal): boolean {
  return signal.nature === 'regulatory';
}

// shipped, retiring, imminent, future; 'none' for incidents (they stay in the Now tile) and regulatory signals.
// Where a notice is placed (ADR 0041, decision 5): Microsoft's action date until it passes, then the date in its text if
// there is one, otherwise the key date. 'yyyy-MM-dd', or null with no date at all. Only where an item is shown uses it:
// ratings, deadlines, alerts and "Needs you" stay on the key date (decision 6).
function getPlacementDate(keyDate: string | null | undefined, actionRequired: boolean | null | undefined, textDate: string | null | undefined, todayMs: number): string | null {
  const kd = toUtcDayMs(keyDate), td = toUtcDayMs(textDate);
  const day = td === null || (!!actionRequired && kd !== null && kd >= todayMs) ? kd : td;
  return day === null ? null : formatUtcDay(day);
}
function getSignalPlacementDate(s: { keyDate?: string | null; actionRequired?: boolean | null; textDate?: string | null }, todayMs: number): string | null {
  return getPlacementDate(s.keyDate, s.actionRequired, s.textDate, todayMs);
}
// The line that shows both dates and says where the second came from (ADR 0041, decision 4); '' with no date in the text.
const MONTH_NAMES = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const WEEKDAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
function formatLongDayMs(ms: number): string {
  const d = new Date(ms);
  return d.getUTCDate() + ' ' + MONTH_NAMES[d.getUTCMonth()] + ' ' + d.getUTCFullYear();
}
function textDateLine(keyDate: string | null | undefined, actionRequired: boolean | null | undefined, textDate: string | null | undefined): string {
  const kd = toUtcDayMs(keyDate), td = toUtcDayMs(textDate);
  if (kd === null || td === null) return '';
  return actionRequired ? 'Action required by ' + formatLongDayMs(kd) + '. The text also gives ' + formatLongDayMs(td) + '.' : 'Published ' + formatLongDayMs(kd) + '. The text gives ' + formatLongDayMs(td) + '.';
}

function getTimelineRow(signal: EngineSignal, todayMs: number): string {
  if (signal.source === 'graph_health' || isRegulatory(signal)) return 'none';
  const d = getDaysToLand(getSignalPlacementDate(signal, todayMs), todayMs); // shipped or not is where it's shown (ADR 0041); the horizon stays on the key date
  const launched = signal.source === 'roadmap' && String(signal.dateLabel || '').toLowerCase().indexOf('launched') === 0;
  if (launched || (d !== null && d < 0 && !signal.actionRequired)) return 'shipped';
  if (RETIRING_NATURES.indexOf(String(signal.nature || '')) >= 0) return 'retiring';
  if (signal.horizon === 'now' || signal.horizon === 'imminent') return 'imminent';
  return 'future';
}

function formatRadarHeadline(actionRequired: number, highImpact: number, next: { keyDate: string; title: string | undefined } | null): string {
  const a = actionRequired === 0 ? 'No items need action' : actionRequired === 1 ? '1 item needs action' : actionRequired + ' items need action';
  const h = highImpact === 0 ? 'none are rated high impact' : highImpact === 1 ? '1 is rated high impact' : highImpact + ' are rated high impact';
  const n = next ? 'The next deadline is ' + next.keyDate + ': ' + next.title + '.' : 'No upcoming deadline.';
  return a + ', and ' + h + '. ' + n;
}

function isRetiringItem(signal: EngineSignal, todayMs: number): boolean {
  if (RETIRING_NATURES.indexOf(String(signal.nature || '')) < 0) return false;
  const d = getDaysToLand(getSignalPlacementDate(signal, todayMs), todayMs); // the Retiring count uses the placement date (ADR 0041)
  return !!signal.actionRequired || d === null || d >= 0;
}

function compareTitles(a: string | undefined, b: string | undefined): number {
  return String(a || '').localeCompare(String(b || ''), 'en', { sensitivity: 'base' });
}

// Tile counts and headline over active signals (each may carry a 'live' assessment). Regulatory signals are counted only
// in 'regulatory' (ADR 0028).
function getRadarSummary(signals: EngineSignal[], todayMs: number): RadarSummary {
  const items = signals.filter((s) => s.source !== 'graph_health' && !isRegulatory(s));
  const incidents = signals.filter((s) => s.source === 'graph_health' && s.horizon === 'now').length;
  const action = items.filter((s) => !!s.actionRequired);
  const high = items.filter((s) => HIGH_IMPACTS.indexOf(getItemImpact(s, s.live).impact) >= 0).length;
  const retiring = items.filter((s) => isRetiringItem(s, todayMs)).length;
  const future = items.filter((s) => s.source === 'roadmap' && s.horizon === 'future').length;
  const upcoming = action
    .filter((s) => {
      const d = getDaysToLand(s.keyDate, todayMs);
      return d !== null && d >= 0;
    })
    .sort((a, b) => ((toUtcDayMs(a.keyDate) as number) - (toUtcDayMs(b.keyDate) as number)) || compareTitles(a.title, b.title));
  const next = upcoming.length > 0 ? upcoming[0] : null;
  const nextOut = next ? { id: next.id, keyDate: formatUtcDay(toUtcDayMs(next.keyDate) as number), title: next.title } : null;
  return {
    regulatory: signals.filter(isRegulatory).length,
    incidentsActive: incidents,
    actionRequired: action.length,
    highImpact: high,
    retiring,
    futureRoadmap: future,
    nextDeadline: nextOut,
    headline: formatRadarHeadline(action.length, high, nextOut),
  };
}

// Timeline grouping (display only; cases in tests/radar/radar.json "bins" and "windows"). UTC days; weeks start on Monday.
type TimelineGranularity = 'week' | 'month';
type TimelinePreset = 'next90' | 'next12m' | 'past90';
type TimelineWindow = { from: number; to: number; granularity: TimelineGranularity };

function getTimelineBin(dayMs: number, granularity: TimelineGranularity): number {
  const d = new Date(dayMs);
  if (granularity === 'month') return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), 1);
  const sinceMonday = (d.getUTCDay() + 6) % 7;
  return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() - sinceMonday);
}

function getTimelineWindow(preset: TimelinePreset, todayMs: number): TimelineWindow {
  if (preset === 'next12m') return { from: getTimelineBin(todayMs, 'month'), to: todayMs + 365 * DAY_MS, granularity: 'month' };
  if (preset === 'past90') return { from: todayMs - 90 * DAY_MS, to: todayMs, granularity: 'week' };
  return { from: getTimelineBin(todayMs, 'week'), to: todayMs + 90 * DAY_MS, granularity: 'week' };
}

function getTimelineBins(w: TimelineWindow): number[] {
  const bins: number[] = [];
  let b = getTimelineBin(w.from, w.granularity);
  const last = getTimelineBin(w.to, w.granularity);
  while (b <= last) {
    bins.push(b);
    const d = new Date(b);
    b = w.granularity === 'month' ? Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 1) : b + 7 * DAY_MS;
  }
  return bins;
}

// Patterns (ADR 0012 addendum, 2026-11-22): items landing from 90 days before today onwards; no key date is kept
// (landing unknown, not old); showOlder keeps everything.
const PATTERN_WINDOW_DAYS = 90;
function inPatternWindow(keyDate: string | null | undefined, todayMs: number, showOlder: boolean): boolean {
  if (showOlder) return true;
  const kd = toUtcDayMs(keyDate);
  return kd === null || kd >= todayMs - PATTERN_WINDOW_DAYS * DAY_MS;
}
// Time frame on the Regulatory change section (Simon, 2026-12-01): next30, next90, next365 keep items dated today to
// today plus N UTC days; past keeps items dated before today. Any of them leaves undated items out; '' or unknown filters
// nothing. The date is the item's own (applies from, published or the feed's date), so the labels never say "applies".
const REG_TIME_FRAME_DAYS: { [k: string]: number } = { next30: 30, next90: 90, next365: 365 };
function inRegulatoryTimeFrame(keyDate: string | null | undefined, todayMs: number, timeFrame: string): boolean {
  if (!timeFrame || !(Object.prototype.hasOwnProperty.call(REG_TIME_FRAME_DAYS, timeFrame) || timeFrame === 'past')) return true;
  const kd = toUtcDayMs(keyDate);
  if (kd === null) return false;
  const d = Math.round((kd - todayMs) / DAY_MS);
  if (timeFrame === 'past') return d < 0;
  return d >= 0 && d <= REG_TIME_FRAME_DAYS[timeFrame];
}
// Sector filter on the Regulatory change section (Simon, 2026-12-02): a signal tagged with the sector (register codes,
// comma-separated), or with no sector at all (a horizontal row, or a feed item), which applies to every sector.
// '' filters nothing.
function inRegulatorySector(sectors: string | null | undefined, sector: string): boolean {
  if (!sector) return true;
  const codes = String(sectors || '').split(',').map((c) => c.trim()).filter((c) => !!c);
  return codes.length === 0 || codes.indexOf(sector) >= 0;
}
// A register sector code as a label: 'life-sciences' reads 'Life sciences'. Made from the code, so a new sector needs
// no change here.
function sectorLabel(code: string): string {
  const s = String(code || '').trim().replace(/-/g, ' ');
  return s ? s.charAt(0).toUpperCase() + s.slice(1) : '';
}
// The Regulatory change section (ADR 0028): regulatory signals in the patterns window (or all with showOlder), one
// jurisdiction when given ('' = all), the time frame when given ('' = any date) and the sector when given ('' = all);
// newest key date first, then title, no date last.
function getRegulatoryItems<T extends EngineSignal>(signals: T[], todayMs: number, showOlder: boolean, jurisdiction: string, timeFrame: string = '', sector: string = ''): T[] {
  return signals
    .filter((s) => isRegulatory(s) && inPatternWindow(s.keyDate, todayMs, showOlder) && (!jurisdiction || (s.jurisdiction || '') === jurisdiction) && inRegulatoryTimeFrame(s.keyDate, todayMs, timeFrame) && inRegulatorySector(s.sectors, sector))
    .sort((a, b) => {
      const da = toUtcDayMs(a.keyDate);
      const db = toUtcDayMs(b.keyDate);
      if (da === null || db === null) return da === db ? compareTitles(a.title, b.title) : da === null ? 1 : -1;
      return db - da || compareTitles(a.title, b.title);
    });
}
// Solution view (ADR 0020; engine ChangeRadar.Solutions.psm1). Group keys per asset: its solutions' unique names
// (makers' first, each part by display name), else '(not in a solution)' when its environment has Dataverse detail,
// else '(solution not known)'.
type SolMember = { assetid: string; uniquename: string; displayname?: string; microsoft?: boolean };
type SolInfo = { uniquename: string; displayname: string; microsoft: boolean };
type SolExposure = { assetid: string; signal: string; impact: string; keyDate: string | null; actionRequired: boolean };
type SolSummaryRow = { uniquename: string; displayname: string; microsoft: boolean; assets: number; items: number; highest: string | null; nextDeadline: string | null; action: number };
const NOT_IN_SOLUTION = '(not in a solution)';
const SOLUTION_NOT_KNOWN = '(solution not known)';
const SOL_IMPACT_RANK: Record<string, number> = { none: 0, low: 1, medium: 2, high: 3, critical: 4 };

function getSolutionGroups(assets: Array<{ assetid: string; environmentid: string }>, membership: SolMember[], detailEnvironments: string[]): Record<string, string[]> {
  const out: Record<string, string[]> = {};
  assets.forEach((a) => {
    const mine = membership
      .filter((m) => m.assetid === a.assetid)
      .slice()
      .sort((x, y) => (x.microsoft ? 1 : 0) - (y.microsoft ? 1 : 0) || (x.displayname || '').localeCompare(y.displayname || ''));
    out[a.assetid] = mine.length > 0
      ? mine.map((m) => m.uniquename)
      : [detailEnvironments.indexOf(a.environmentid) >= 0 ? NOT_IN_SOLUTION : SOLUTION_NOT_KNOWN];
  });
  return out;
}

function getSolutionSummary(solutions: SolInfo[], membership: SolMember[], exposures: SolExposure[], todayMs: number): SolSummaryRow[] {
  const rows = solutions.map((s) => {
    const assets: Record<string, true> = {};
    membership.forEach((m) => { if (m.uniquename === s.uniquename) assets[m.assetid] = true; });
    const ex = exposures.filter((x) => assets[x.assetid]);
    const distinct = (list: string[]) => Array.from(new Set(list)).length;
    let highest: string | null = null;
    ex.forEach((x) => {
      if (!(x.impact in SOL_IMPACT_RANK)) return;
      if (highest === null || SOL_IMPACT_RANK[x.impact] > SOL_IMPACT_RANK[highest]) highest = x.impact;
    });
    const future = ex
      .map((x) => toUtcDayMs(x.keyDate))
      .filter((d): d is number => d !== null && d >= todayMs)
      .sort((a, b) => a - b);
    return {
      uniquename: s.uniquename,
      displayname: s.displayname,
      microsoft: s.microsoft,
      assets: distinct(ex.map((x) => x.assetid)),
      items: distinct(ex.map((x) => x.signal)),
      highest,
      nextDeadline: future.length > 0 ? formatUtcDay(future[0]) : null,
      action: distinct(ex.filter((x) => x.actionRequired).map((x) => x.signal)),
    };
  });
  const rank = (r: SolSummaryRow) => (r.highest ? SOL_IMPACT_RANK[r.highest] : -1);
  return rows.sort((a, b) => rank(b) - rank(a) || b.items - a.items || a.displayname.localeCompare(b.displayname));
}

// demo_data (ADR 0022; engine Test-DemoDataOn): off, false, no or 0 (any case, trimmed) switch demo data off; no value
// leaves it on.
function isDemoDataOn(value: string | null | undefined): boolean {
  const v = (value || '').trim().toLowerCase();
  return ['off', 'false', 'no', '0'].indexOf(v) < 0;
}

// Which estate the page shows (Simon 2026-11-24, 'Demo replaces live'; engine Get-EstateShown, tests/config estateShown):
// the demo organisation while demo data is on, the live estate while it's off. One at a time: never mixed.
// With no demo data loaded, the live estate whatever the setting, never an empty demo one.
function estateShown(value: string | null | undefined, loaded: boolean): 'synthetic' | 'live' {
  return loaded && isDemoDataOn(value) ? 'synthetic' : 'live';
}

// What the header's demo data switch writes to demo_data (engine Get-DemoDataValue; tests/config demoToggle).
function demoDataValue(on: boolean): string {
  return on ? 'on' : 'off';
}

// Related signals (Simon, 2026-11-24; engine Get-RelatedSignals): an accepted signal fingerprint on one of the related
// facets whose value a component of the solution also has (no case). Signals that affect the solution are left out.
type RelFingerprint = { facet: string; value: string };
const RELATED_FACETS = ['connector', 'capability', 'model', 'setting', 'harness', 'auth_mode'];
function getRelatedSignals(
  solutionAssets: string[],
  assetFingerprints: Array<RelFingerprint & { assetid: string }>,
  signalFingerprints: Array<RelFingerprint & { signal: string; status: string }>,
  affects: string[],
  facets: string[],
): Array<{ signal: string; links: string[] }> {
  const inSolution: Record<string, true> = {};
  solutionAssets.forEach((a) => { inSolution[a] = true; });
  const have: Record<string, true> = {};
  assetFingerprints.forEach((f) => {
    if (inSolution[f.assetid] && facets.indexOf(f.facet) >= 0) have[f.facet + '|' + (f.value || '').toLowerCase()] = true;
  });
  const links: Record<string, Record<string, true>> = {};
  signalFingerprints.forEach((f) => {
    if (f.status !== 'accepted' || affects.indexOf(f.signal) >= 0) return;
    const k = f.facet + '|' + (f.value || '').toLowerCase();
    if (!have[k]) return;
    (links[f.signal] = links[f.signal] || {})[k.replace('|', ': ')] = true;
  });
  return Object.keys(links).sort().map((s) => ({ signal: s, links: Object.keys(links[s]).sort() }));
}

// Outcome views (ADR 0031, release plan 0.5.0). Mirrors engine/ChangeRadar.Outcomes.psm1 and must reproduce
// tests/outcomes/outcomes.json. Rules come from crdr_config rows outcome_rule.<id> and capability_map.<id>
// (seed/outcome-rules.csv and seed/capability-map.csv, loaded by setup/Import-Config.ps1).
type OutcomeId = 'run' | 'obl' | 'val' | 'cap' | 'ado' | 'est';
type OutcomeSignal = {
  id?: string;
  title?: string | null;
  nature?: string | null;
  impactType?: string | null;
  theme?: string | null;
  audience?: string | null;
  products?: string | null;
  actionRequired?: boolean | null;
  keyDate?: string | null;
  textDate?: string | null;
  liveExposures?: number | null;
  horizon?: string | null;
  source?: string | null;
};
type OutcomeRule = { id: string; outcome: string; use: string; theme: string; nature: string; impacttype: string; audience: string; flag: string; description: string };
type CapabilityRow = { id: string; capability: string; kind: string; theme: string; nature: string; audience: string; module: string; description: string };
type TriageExposure = { status: string; source: string; createdOn: string; rating?: string | null };
type PersonaDefaults = { lead: OutcomeId[]; part: OutcomeId[]; lands: string; time: string; rail: OutcomeId[]; costFirst: boolean };

const OUTCOME_IDS: OutcomeId[] = ['run', 'obl', 'val', 'cap', 'ado', 'est'];
const PLACE_ORDER: OutcomeId[] = ['est', 'run', 'obl', 'cap', 'ado', 'val'];
const OUTCOME_SPANS: Record<string, number> = { now: 14, '90': 90, '12': 365 };
const PERSONAS: Record<string, { lead: OutcomeId[]; part: OutcomeId[]; lands: string; time: string; costFirst: boolean }> = {
  admin: { lead: ['run'], part: ['obl', 'est'], lands: 'run', time: 'now', costFirst: false },
  coe: { lead: ['val', 'cap', 'ado'], part: ['run', 'est'], lands: 'home', time: '90', costFirst: false },
  gov: { lead: ['obl'], part: ['run'], lands: 'obl', time: '90', costFirst: false },
  arch: { lead: ['cap', 'est'], part: ['obl', 'val'], lands: 'home', time: '12', costFirst: false },
  spon: { lead: ['val', 'ado'], part: ['cap'], lands: 'val', time: '12', costFirst: false },
  fin: { lead: ['val'], part: ['cap', 'est'], lands: 'val', time: '12', costFirst: true },
};

function isIncidentSignal(s: OutcomeSignal): boolean {
  return s.nature === 'incident' || s.theme === 'Service incidents';
}
// Only a service health issue (source graph_health) can be resolved: the service health flow stores the horizon future for a
// resolved issue and now for one that isn't (ADR 0007 and its addendum of 28 December 2026). No horizon: not known to be resolved.
function isServiceHealthSignal(s: OutcomeSignal): boolean {
  return s.source === 'graph_health';
}
function isResolvedSignal(s: OutcomeSignal): boolean {
  return isServiceHealthSignal(s) && s.horizon === 'future';
}
// One cell: alternatives separated by |; a leading ! means none of them. Exact, or a case-insensitive substring.
function testRuleCell(cell: string | null | undefined, value: string | null | undefined, substring: boolean): boolean {
  const c = String(cell || '').trim();
  if (!c) return true;
  const negate = c.charAt(0) === '!';
  const alts = c.replace(/^!+/, '').split('|').map((x) => x.trim()).filter((x) => x);
  const v = String(value == null ? '' : value);
  const hit = alts.some((a) => (substring ? v.toLowerCase().indexOf(a.toLowerCase()) >= 0 : v === a));
  return negate ? !hit : hit;
}
function testRuleFlag(flag: string | null | undefined, s: OutcomeSignal): boolean {
  switch (String(flag || '').trim()) {
    case '': return true;
    case 'incident': return isIncidentSignal(s);
    case 'action': return !!s.actionRequired;
    case 'exposure': return (s.liveExposures || 0) > 0;
    default: return false;
  }
}
function testRuleRow(r: { theme?: string; nature?: string; impacttype?: string; audience?: string; flag?: string }, s: OutcomeSignal): boolean {
  return testRuleCell(r.theme, s.theme, false) && testRuleCell(r.nature, s.nature, false) && testRuleCell(r.impacttype, s.impactType, false)
    && testRuleCell(r.audience, s.audience, true) && testRuleFlag(r.flag, s);
}
function getCapabilityNeeds(s: OutcomeSignal, map: CapabilityRow[]): string[] {
  const seen: string[] = [];
  map.forEach((r) => { if (seen.indexOf(r.capability) < 0 && testRuleRow(r, s)) seen.push(r.capability); });
  return seen;
}
function getSignalOutcomes(s: OutcomeSignal, rules: OutcomeRule[], map: CapabilityRow[]): OutcomeId[] {
  return OUTCOME_IDS.filter((o) => (o === 'cap' ? getCapabilityNeeds(s, map).length > 0
    : rules.some((r) => r.outcome === o && r.use === 'both' && testRuleRow(r, s)))).sort();
}
function getOverviewSector(s: OutcomeSignal, rules: OutcomeRule[]): OutcomeId | null {
  for (const o of PLACE_ORDER) if (rules.some((r) => r.outcome === o && testRuleRow(r, s))) return o;
  return null;
}
function getSignalForce(s: OutcomeSignal): 'push' | 'pull' {
  const n = s.nature || '', it = s.impactType || '';
  if (it === 'risk' || s.actionRequired || ['breaking', 'deprecation', 'incident', 'regulatory', 'licensing'].indexOf(n) >= 0) return 'push';
  if (it === 'opportunity' || it === 'risk_and_opportunity' || n === 'new_capability') return 'pull';
  return 'push';
}
function getRiskArea(s: OutcomeSignal): string {
  const aud = s.audience || '', theme = s.theme || '', title = s.title || '', prod = s.products || '';
  if (/security/i.test(aud)) return 'Security';
  if (/privacy|compliance|data protection/i.test(aud) || /\b(data|privacy|retention|residency)\b/i.test(title)) return 'Data and privacy';
  if (/AI models|Agents|Copilot/.test(theme) || /Copilot|AI Builder/.test(prod)) return 'AI';
  if (theme === 'Governance and controls') return 'Governance controls';
  return 'Other';
}
function getAudienceGroup(s: OutcomeSignal): string {
  const aud = s.audience || '', theme = s.theme || '';
  if (/end users/i.test(aud) || theme === 'Copilot for end users') return 'End users';
  if (/maker|builder/i.test(aud) || theme === 'Maker experience') return 'Makers';
  return 'Admins and others';
}
// The outcome lists and their time range use the placement date; "Needs you" and "Action due" stay on the key date
// (byKeyDate; ADR 0041, decision 6). A service health issue is in every window while it isn't resolved, whatever its age,
// and in none once it is (ADR 0007's addendum of 28 December 2026; release plan 0.7, row 1). Any other incident is in from
// 14 days ago onwards, as before.
function inOutcomeWindow(s: OutcomeSignal, range: string, todayMs: number, byKeyDate: boolean = false): boolean {
  if (isIncidentSignal(s) && isServiceHealthSignal(s)) return !isResolvedSignal(s);
  const day = toUtcDayMs(byKeyDate ? s.keyDate : getSignalPlacementDate(s, todayMs));
  if (day === null) return false;
  const n = Math.round((day - todayMs) / DAY_MS);
  if (isIncidentSignal(s)) return n >= -14;
  return n >= 0 && n <= (OUTCOME_SPANS[range] || 0);
}
// Monday to Friday after the given day, up to and including today.
function getWorkingDays(fromMs: number, todayMs: number): number {
  let n = 0;
  for (let d = fromMs + DAY_MS; d <= todayMs; d += DAY_MS) { const w = new Date(d).getUTCDay(); if (w !== 0 && w !== 6) n++; }
  return n;
}
function getTriageStatus(exposures: TriageExposure[], targets: { days: number; critical: number }, todayMs: number) {
  const open = exposures.filter((e) => e.status === 'new' && e.source === 'live');
  const oldest = (set: TriageExposure[]): number | null => {
    const days = set.map((e) => toUtcDayMs(e.createdOn)).filter((d): d is number => d !== null).sort((a, b) => a - b);
    return days.length ? getWorkingDays(days[0], todayMs) : null;
  };
  const critical = open.filter((e) => e.rating === 'critical'), all = oldest(open), crit = oldest(critical);
  return { toReview: open.length, oldestWaiting: all, breach: all !== null && all > targets.days, criticalWaiting: crit, criticalBreach: crit !== null && crit > targets.critical, criticalToReview: critical.length };
}
// The Critical waiting tile (release plan 0.7, row 1): the number of Critical exposures waiting, and the oldest one's working
// days against the Critical target, red past it.
function getCriticalTile(t: { criticalToReview: number; criticalWaiting: number | null; criticalBreach: boolean }, target: number): { value: number; sub: string; warn: boolean } {
  if (t.criticalWaiting === null) return { value: 0, sub: 'no Critical exposure waiting', warn: false };
  return { value: t.criticalToReview, sub: 'oldest ' + t.criticalWaiting + ' working day' + (t.criticalWaiting === 1 ? '' : 's') + ' · target ' + target, warn: t.criticalBreach };
}
function getKeepRunningItems<T extends OutcomeSignal>(signals: T[], todayMs: number): { actionDue: T[]; incidents: T[] } {
  return {
    actionDue: signals.filter((s) => s.actionRequired && !isIncidentSignal(s) && inOutcomeWindow(s, 'now', todayMs, true)),
    incidents: signals.filter((s) => isIncidentSignal(s) && inOutcomeWindow(s, 'now', todayMs)),
  };
}
function getPersonaDefaults(persona: string | null | undefined): PersonaDefaults {
  const p = (persona && PERSONAS[persona]) || PERSONAS.admin;
  const rest = OUTCOME_IDS.filter((o) => p.lead.indexOf(o) < 0 && p.part.indexOf(o) < 0);
  return { lead: p.lead, part: p.part, lands: p.lands, time: p.time, rail: p.lead.concat(p.part, rest), costFirst: p.costFirst };
}
// The rules back from crdr_config: sorted by id; other settings ignored; a broken row skipped and reported.
function outcomeConfigFromRows(rows: Array<{ key: string; value: string | null; description?: string | null }>) {
  const shapes: Record<string, { fields: string[]; required: string[] }> = {
    'outcome_rule.': { fields: ['outcome', 'use', 'theme', 'nature', 'impacttype', 'audience', 'flag'], required: ['outcome', 'use'] },
    'capability_map.': { fields: ['capability', 'kind', 'theme', 'nature', 'audience', 'module'], required: ['capability', 'kind'] },
  };
  const rules: OutcomeRule[] = [], map: CapabilityRow[] = [], problems: Array<{ key: string; problem: string }> = [];
  rows.slice().sort((a, b) => (a.key < b.key ? -1 : a.key > b.key ? 1 : 0)).forEach((r) => {
    const prefix = Object.keys(shapes).filter((p) => r.key.indexOf(p) === 0)[0];
    if (!prefix) return;
    let v: Record<string, unknown> | null = null;
    try { const parsed = JSON.parse(r.value || ''); v = parsed && typeof parsed === 'object' ? parsed : null; } catch (_e) { v = null; }
    if (!v || shapes[prefix].required.some((f) => !String(v![f] == null ? '' : v![f]).trim())) { problems.push({ key: r.key, problem: 'not a valid rule' }); return; }
    const o: Record<string, string> = { id: r.key.substring(prefix.length) };
    shapes[prefix].fields.forEach((f) => { o[f] = String(v![f] == null ? '' : v![f]); });
    o.description = String(r.description || '');
    if (prefix === 'outcome_rule.') rules.push(o as unknown as OutcomeRule); else map.push(o as unknown as CapabilityRow);
  });
  return { rules, map, problems };
}
// Chart + agenda (ADR 0029 M3): Now and 90 days in weeks, 12 months in months, from today's bin to the bin of the range's
// last day (getTimelineBin, cases bins in tests/radar/radar.json). An item dated before today goes in the first bin.
function getAgendaBins(range: string, todayMs: number): { granularity: TimelineGranularity; bins: number[] } {
  const g: TimelineGranularity = range === '12' ? 'month' : 'week';
  const first = getTimelineBin(todayMs, g), last = getTimelineBin(todayMs + (OUTCOME_SPANS[range] || 0) * DAY_MS, g);
  const bins: number[] = [];
  for (let b = first; b <= last;) {
    bins.push(b);
    const d = new Date(b);
    b = g === 'month' ? Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 1) : b + 7 * DAY_MS;
  }
  return { granularity: g, bins };
}
function getAgendaItemBin(keyDayMs: number, range: string, todayMs: number): number {
  const g: TimelineGranularity = range === '12' ? 'month' : 'week';
  const first = getTimelineBin(todayMs, g), b = getTimelineBin(keyDayMs, g);
  return b < first ? first : b;
}
// triage_target_days (default 2) and triage_target_days_critical (default 1): a whole number, 0 or more.
function getTriageTargets(config: Record<string, string | null | undefined>): { days: number; critical: number } {
  const read = (name: string, def: number) => { const s = String(config[name] == null ? '' : config[name]).trim(); return /^\d+$/.test(s) ? parseInt(s, 10) : def; };
  return { days: read('triage_target_days', 2), critical: read('triage_target_days_critical', 1) };
}

// The same document from a feed and from the EYW register (ADR 0029 M2, backlog B4): mirrors engine Get-SameDocument.
function celexOf(url: string | null | undefined): string | null {
  const m = /CELEX(?::|%3A)([0-9A-Z()]+)/i.exec(String(url || ''));
  return m ? m[1].toUpperCase() : null;
}
function getSameDocument(signals: Array<{ id: string; url?: string | null }>): Record<string, string[]> {
  const docs: Record<string, string[]> = {};
  signals.forEach((s) => {
    if (s.id.indexOf('REG-') !== 0 || !/-DOC$/.test(s.id)) return;
    const c = celexOf(s.url);
    if (c) (docs[c] = docs[c] || []).push(s.id);
  });
  const out: Record<string, string[]> = {};
  const add = (a: string, b: string) => { const l = (out[a] = out[a] || []); if (l.indexOf(b) < 0) l.push(b); l.sort(); };
  signals.forEach((s) => {
    if (s.id.indexOf('REG-') === 0) return;
    const c = celexOf(s.url);
    if (!c || !docs[c]) return;
    docs[c].forEach((r) => { add(s.id, r); add(r, s.id); });
  });
  const sorted: Record<string, string[]> = {};
  Object.keys(out).sort().forEach((k) => { sorted[k] = out[k]; });
  return sorted;
}
// The decision log and the review dialog (ADR 0033; ADR 0042 item 1, the 'assigned' decision): mirrors
// engine/ChangeRadar.Decisions.psm1 and passes tests/decisions/decisions.json. Pure: no data access and no clock.
type ReviewKind = 'confirm' | 'dismiss' | 'override' | 'remove_override' | 'reopen';
type DecisionKind = 'exposure_confirmed' | 'exposure_dismissed' | 'exposure_reopened' | 'rating_overridden' | 'override_removed' | 'assigned';
type AssignmentValue = { assigneeId?: string | null; assigneeName?: string | null; dueBy?: string | null };
type ReviewInput = { kind?: string; reason?: string | null; note?: string | null; noteLength?: number | null; newRating?: string | null; assigneeId?: string | null; assigneeName?: string | null; dueBy?: string | null; exposureId?: string | null };
type ReviewContext = { newExposures?: number; openExposures?: number; rating?: string | null; hasAssessment?: boolean; overrideSet?: boolean; assignment?: AssignmentValue | null };
type ReviewExposure = { id: string; label?: string | null; status: string; source: string };
type ReviewAssessment = { id: string; estateImpact?: string | null; overrideImpact?: string | null };
type DecisionDraft = {
  kind: DecisionKind; signal: string; exposure: string | null; assessment: string | null; name: string; from: string; to: string;
  reason: string | null; note: string | null; source: string; assigneeId?: string | null; assigneeName?: string | null; dueBy?: string | null;
};
type ReviewUpdate = { table: 'exposure'; id: string; status: string } | { table: 'assessment'; id: string; overrideImpact: string | null; overrideReason: string | null };
type ReviewPlan = { error: string; decisions: DecisionDraft[]; updates: ReviewUpdate[] };
type DecisionFact = { id?: string; kind: string; source: string; createdOn: string; exposure?: string | null; assigneeId?: string | null; assigneeName?: string | null; dueBy?: string | null };

const DECISION_KIND_LABELS: Record<string, string> = { exposure_confirmed: 'Confirmed', exposure_dismissed: 'Dismissed', exposure_reopened: 'Reopened', rating_overridden: 'Rating changed', override_removed: 'Override removed', assigned: 'Assigned' };
const DECISION_REASON_LABELS: Record<string, string> = { not_in_use: 'Not in use', sandbox_only: 'Sandbox only', already_handled: 'Already handled', owner_accepts_risk: 'Owner accepts the risk', rating_too_high: 'Rating too high', rating_too_low: 'Rating too low', other: 'Other' };
const DISMISS_REASONS = ['not_in_use', 'sandbox_only', 'already_handled', 'owner_accepts_risk', 'other'];
const RATING_REASONS = ['rating_too_high', 'rating_too_low', 'other'];
const REVIEW_RATINGS = ['critical', 'high', 'medium', 'low', 'none'];
const EXPOSURE_STATUS_LABELS: Record<string, string> = { new: 'New', confirmed: 'Confirmed', dismissed: 'Dismissed', unmatched: 'No longer matches', system: 'System' };
const STATUS_BY_DECISION: Record<string, string> = { exposure_confirmed: 'confirmed', exposure_dismissed: 'dismissed', exposure_reopened: 'new' };
const DECISION_NOTE_MAX = 2000;
const DECISION_NAME_MAX = 400;
const LONG_MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

function decisionKindLabel(kind: string): string { return DECISION_KIND_LABELS[kind] || kind; }
function decisionReasonLabel(reason: string | null | undefined): string { return reason ? DECISION_REASON_LABELS[reason] || reason : ''; }
// The reason codes the dialog offers for a kind of review. Confirming takes none.
function getDecisionReasons(kind: string): string[] {
  return kind === 'dismiss' ? DISMISS_REASONS.slice() : kind === 'override' || kind === 'remove_override' ? RATING_REASONS.slice() : [];
}
// The ratings offered as a new rating: every rating but the one shown now.
function getRatingChoices(current: string | null | undefined): string[] {
  const now = String(current || '').toLowerCase();
  return REVIEW_RATINGS.filter((r) => r !== now);
}
// '15 January 2027' (UTC day), or '' when there is no date.
function formatLongDate(value: string | null | undefined): string {
  const ms = toUtcDayMs(value);
  if (ms === null) return '';
  const d = new Date(ms);
  return d.getUTCDate() + ' ' + LONG_MONTHS[d.getUTCMonth()] + ' ' + d.getUTCFullYear();
}
function capitalised(code: string | null | undefined): string { const s = String(code || ''); return s ? s.charAt(0).toUpperCase() + s.slice(1) : ''; }
function thousands(n: number): string { return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ','); }
function isDayText(text: string): boolean {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(text);
  if (!m) return false;
  const d = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
  return d.getUTCFullYear() === Number(m[1]) && d.getUTCMonth() === Number(m[2]) - 1 && d.getUTCDate() === Number(m[3]);
}
function dayText(value: string | null | undefined): string {
  const ms = toUtcDayMs(value);
  return ms === null ? '' : new Date(ms).toISOString().slice(0, 10);
}
// A date-only column is typed Date by the runtime (RuntimeTypes.ts), and its createRow calls toISOString() on it, so a
// 'yyyy-MM-dd' text fails there. Midnight UTC of the chosen day keeps that calendar day in toISOString() for any user time zone.
function dayToDate(value: string | null | undefined): Date | null {
  const ms = toUtcDayMs(value);
  return ms === null ? null : new Date(ms);
}
// 'Lee Okafor, due 15 January 2027', 'Lee Okafor', 'Nobody, due 1 February 2027' or 'Nobody'.
function formatAssignment(a: AssignmentValue | null | undefined): string {
  const name = String((a && a.assigneeName) || '').trim(), due = a ? a.dueBy : null;
  const who = name || 'Nobody';
  return due ? who + ', due ' + formatLongDate(due) : who;
}
function sameAssignment(a: AssignmentValue | null | undefined, b: AssignmentValue | null | undefined): boolean {
  const id = (x: AssignmentValue | null | undefined) => String((x && x.assigneeId) || '').toLowerCase();
  const due = (x: AssignmentValue | null | undefined) => (x && x.dueBy ? dayText(x.dueBy) : '');
  return id(a) === id(b) && due(a) === due(b);
}
// What the review dialog refuses: '' when the review can be recorded, otherwise the message to show.
function testReviewInput(review: ReviewInput, context: ReviewContext): string {
  const kind = String(review.kind || ''), reason = String(review.reason || ''), note = String(review.note || '').trim();
  const length = review.noteLength != null ? Number(review.noteLength) : note.length;
  if (kind === 'dismiss' || kind === 'override' || kind === 'remove_override') {
    if (kind !== 'dismiss' && !context.hasAssessment) return 'This change has no rating for your estate yet, so there is no rating to change.';
    if (kind === 'remove_override' && !context.overrideSet) return "This rating hasn't been changed by a person, so there is nothing to remove.";
    if (kind === 'dismiss' && Number(context.openExposures || 0) === 0) return 'Nothing here is waiting or confirmed, so there is nothing to dismiss.';
    if (!reason || getDecisionReasons(kind).indexOf(reason) < 0) return 'Choose a reason.';
    if (reason === 'other' && length === 0) return 'Add a note to say why, as the reason is Other.';
    if (kind === 'override') {
      const next = String(review.newRating || '').toLowerCase();
      if (!next || getRatingChoices(context.rating).indexOf(next) < 0) return 'Choose a new rating.';
    }
  } else if (kind === 'confirm') {
    const name = String(review.assigneeName || '').trim(), id = String(review.assigneeId || '').trim(), due = String(review.dueBy || '').trim();
    if (name && !id) return 'Choose the person from the list, or clear the name.';
    if (due && !isDayText(due)) return 'Give the due date as a date.';
    if (Number(context.newExposures || 0) === 0 && sameAssignment({ assigneeId: id, dueBy: due }, context.assignment)) return "Nothing is waiting to be confirmed, and the assignment hasn't changed.";
  } else if (kind !== 'reopen') return 'Choose a decision.';
  if (length > DECISION_NOTE_MAX) return 'The note can hold ' + thousands(DECISION_NOTE_MAX) + ' characters; this one has ' + thousands(length) + '.';
  return '';
}
// What one review writes: the decision rows first, then the current state (ADR 0033 section 1). A refused review writes nothing.
function getReviewPlan(signal: { id: string; title: string }, exposures: ReviewExposure[], assessment: ReviewAssessment | null | undefined, source: string, review: ReviewInput, assignment: AssignmentValue | null | undefined): ReviewPlan {
  const mine = (exposures || []).filter((e) => !!e && e.source === source);
  const fresh = mine.filter((e) => e.status === 'new');
  const open = mine.filter((e) => e.status === 'new' || e.status === 'confirmed');
  const override = String((assessment && assessment.overrideImpact) || ''), estate = String((assessment && assessment.estateImpact) || '');
  const rating = override || estate;
  const kind = String(review.kind || '');
  const fail = (m: string): ReviewPlan => ({ error: m, decisions: [], updates: [] });
  const problem = testReviewInput(review, { newExposures: fresh.length, openExposures: open.length, rating, hasAssessment: !!assessment, overrideSet: !!override, assignment });
  if (problem) return fail(problem);
  const title = String(signal.title || ''), note = String(review.note || '').trim() || null;
  const reason = kind === 'confirm' || kind === 'reopen' ? null : String(review.reason || '');
  const row = (k: DecisionKind, exposure: string | null, assessmentId: string | null, record: string, from: string, to: string): DecisionDraft => {
    const name = record ? decisionKindLabel(k) + ': ' + record + ' · ' + title : decisionKindLabel(k) + ': ' + title;
    return { kind: k, signal: signal.id, exposure, assessment: assessmentId, name: name.length > DECISION_NAME_MAX ? name.slice(0, DECISION_NAME_MAX) : name, from, to, reason, note, source };
  };
  const decisions: DecisionDraft[] = [], updates: ReviewUpdate[] = [];
  const setStatus = (e: ReviewExposure, k: DecisionKind) => {
    const to = STATUS_BY_DECISION[k];
    decisions.push(row(k, e.id, null, String(e.label || ''), EXPOSURE_STATUS_LABELS[e.status], EXPOSURE_STATUS_LABELS[to]));
    updates.push({ table: 'exposure', id: e.id, status: to });
  };
  const assessmentId = assessment ? assessment.id : null;
  if (kind === 'confirm') {
    fresh.forEach((e) => setStatus(e, 'exposure_confirmed'));
    const id = String(review.assigneeId || '').trim(), name = String(review.assigneeName || '').trim(), due = String(review.dueBy || '').trim();
    const wanted = { assigneeId: id || null, assigneeName: id ? name : null, dueBy: due || null };
    if (!sameAssignment(wanted, assignment)) {
      const d = row('assigned', null, assessmentId, '', formatAssignment(assignment), formatAssignment(wanted));
      d.assigneeId = wanted.assigneeId; d.assigneeName = wanted.assigneeName; d.dueBy = wanted.dueBy;
      decisions.push(d);
    }
  } else if (kind === 'dismiss') {
    open.forEach((e) => setStatus(e, 'exposure_dismissed'));
  } else if (kind === 'reopen') {
    const e = mine.filter((x) => x.id === String(review.exposureId || '') && x.status === 'dismissed');
    if (!e.length) return fail('Only a dismissed item can be reopened.');
    setStatus(e[0], 'exposure_reopened');
  } else if (kind === 'override') {
    const to = String(review.newRating || '').toLowerCase();
    decisions.push(row('rating_overridden', null, assessmentId, '', capitalised(rating), capitalised(to)));
    updates.push({ table: 'assessment', id: String(assessmentId), overrideImpact: to, overrideReason: decisionReasonLabel(reason) + (note ? ': ' + note : '') });
  } else if (kind === 'remove_override') {
    decisions.push(row('override_removed', null, assessmentId, '', capitalised(override), capitalised(estate)));
    updates.push({ table: 'assessment', id: String(assessmentId), overrideImpact: null, overrideReason: null });
  }
  return { error: '', decisions, updates };
}
// The newest 'assigned' decision in the estate shown; null when there is none, or when it names nobody and no date.
function getCurrentAssignment(decisions: DecisionFact[], source: string): { assigneeId: string | null; assigneeName: string | null; dueBy: string | null } | null {
  const list = (decisions || []).filter((d) => !!d && d.kind === 'assigned' && d.source === source);
  if (!list.length) return null;
  let last = list[0];
  list.forEach((d) => { if (Date.parse(d.createdOn) >= Date.parse(last.createdOn)) last = d; });
  const id = last.assigneeId || null, due = last.dueBy || null;
  if (!id && !due) return null;
  return { assigneeId: id ? String(id) : null, assigneeName: id ? String(last.assigneeName || '') : null, dueBy: due ? dayText(due) : null };
}
// Overdue: the due day is before today.
function isOverdue(dueBy: string | null | undefined, todayMs: number): boolean {
  const ms = toUtcDayMs(dueBy);
  return ms !== null && ms < todayMs;
}
// What the page shows beside an item: 'Nobody yet' or the name (with '(you)'), and '–' or the due date (with ': overdue').
function getAssignmentView(decisions: DecisionFact[], source: string, todayMs: number, me: string): { assigned: boolean; assigneeId: string | null; text: string; due: string; overdue: boolean } {
  const a = getCurrentAssignment(decisions, source);
  if (!a) return { assigned: false, assigneeId: null, text: 'Nobody yet', due: '–', overdue: false };
  const late = isOverdue(a.dueBy, todayMs);
  const text = a.assigneeId ? a.assigneeName + (me && a.assigneeId.toLowerCase() === me.toLowerCase() ? ' (you)' : '') : 'Nobody yet';
  const due = a.dueBy ? formatLongDate(a.dueBy) + (late ? ': overdue' : '') : '–';
  return { assigned: true, assigneeId: a.assigneeId, text, due, overdue: late };
}
// The 'Waiting for you' line (after its bold lead) and its link; both empty when nothing is assigned to you.
function formatWaitingLine(mine: number, late: number): { text: string; link: string } {
  if (mine <= 0) return { text: '', link: '' };
  const what = mine === 1 ? '1 change is assigned to you' : mine + ' changes are assigned to you';
  const lateWords = late <= 0 ? '' : mine === 1 ? ', and it is overdue' : ', and ' + late + ' ' + (late === 1 ? 'is' : 'are') + ' overdue';
  return { text: what + lateWords + '.', link: mine === 1 ? 'Show it' : 'Show them' };
}
// Exposures whose newest confirm, dismiss or reopen decision disagrees with their status (the install test reports them).
function getDecisionMismatches(exposures: Array<{ id: string; status: string }>, decisions: DecisionFact[]): Array<{ exposure: string; status: string; decided: string }> {
  const latest: Record<string, string> = {};
  (decisions || []).filter((d) => !!d && !!STATUS_BY_DECISION[d.kind] && !!d.exposure).slice()
    .sort((a, b) => Date.parse(a.createdOn) - Date.parse(b.createdOn)).forEach((d) => { latest[String(d.exposure)] = STATUS_BY_DECISION[d.kind]; });
  const out: Array<{ exposure: string; status: string; decided: string }> = [];
  (exposures || []).forEach((e) => {
    if (!e) return;
    const decided = latest[e.id];
    if (decided && ['new', 'confirmed', 'dismissed'].indexOf(e.status) >= 0 && decided !== e.status) out.push({ exposure: e.id, status: e.status, decided });
  });
  return out;
}
// The decisions the Obligations view lists: the estate shown, one kind when given, the last `days` days when given, newest first.
function selectRecentDecisions<T extends DecisionFact>(decisions: T[], source: string, kind: string, days: number, todayMs: number): T[] {
  const from = todayMs - days * 86400000;
  return (decisions || []).filter((d) => !!d && d.source === source && (!kind || d.kind === kind) && (days <= 0 || Date.parse(d.createdOn) >= from))
    .slice().sort((a, b) => Date.parse(b.createdOn) - Date.parse(a.createdOn));
}

// Who acts (ADR 0042 item 2): engine Format-WhoActs and Test-WhoActs; tests/assessment/who-acts.json.
const WHO_ACTS_ORDER = ['makers', 'admins', 'end_users'];
const WHO_ACTS_LABELS: Record<string, string> = { makers: 'Makers', admins: 'Admins', end_users: 'End users' };
// The groups named, as words, in one fixed order: [] for 'none' and for nothing known.
function whoActsLabels(code: string | null | undefined): string[] {
  const parts = String(code || '').split(';');
  return WHO_ACTS_ORDER.filter((k) => parts.indexOf(k) >= 0).map((k) => WHO_ACTS_LABELS[k]);
}
function formatWhoActs(code: string | null | undefined): string {
  if (!code) return '';
  return code === 'none' ? 'No action' : whoActsLabels(code).join(', ');
}
// Whether an item shows under the 'Who acts' filter: '' is Everyone; a group shows only the items that name it.
function testWhoActs(code: string | null | undefined, filter: string): boolean {
  if (!filter) return true;
  return String(code || '').split(';').indexOf(filter) >= 0;
}

// Whether a person has reviewed a change (ADR 0042 item 3): engine Get-ReviewState; tests/decisions/review.json.
// The newest of two things shows: the latest confirm or dismiss (a reopen puts the change back to waiting), and the
// latest rating change (taking the changed rating off again cancels it). An assignment is not a review.
type ReviewFact = DecisionFact & { by?: string | null; to?: string | null; reason?: string | null };
type ReviewState = { state: 'not_reviewed' | 'reviewed' | 'dismissed' | 'fixed'; text: string; short: string; earlier: string };
const FIXED_TEXT_LABEL = 'Fixed text from Change Radar, not AI';
function getReviewState(decisions: ReviewFact[], source: string, fixedText: boolean): ReviewState {
  let exposure: ReviewFact | null = null, rating: ReviewFact | null = null;
  (decisions || []).filter((d) => !!d && d.source === source).slice().sort((a, b) => Date.parse(a.createdOn) - Date.parse(b.createdOn)).forEach((d) => {
    if (d.kind === 'exposure_confirmed' || d.kind === 'exposure_dismissed') exposure = d;
    else if (d.kind === 'exposure_reopened') exposure = null;
    else if (d.kind === 'rating_overridden') rating = d;
    else if (d.kind === 'override_removed') rating = null;
  });
  const ex = exposure as ReviewFact | null, ra = rating as ReviewFact | null;
  const last = ex && ra ? (Date.parse(ra.createdOn) > Date.parse(ex.createdOn) ? ra : ex) : ra || ex;
  let state: ReviewState['state'] = 'not_reviewed', text = "Not yet reviewed: written by AI from your estate's facts", short = 'Not yet reviewed';
  if (last) {
    const by = String(last.by || '').trim(), day = formatLongDate(last.createdOn);
    const reason = decisionReasonLabel(last.reason), why = reason ? ' (' + reason + ')' : '';
    if (last.kind === 'exposure_dismissed') {
      state = 'dismissed'; short = by ? 'Dismissed by ' + by : 'Dismissed'; text = short + ', ' + day + why;
    } else {
      state = 'reviewed'; short = by ? 'Reviewed by ' + by : 'Reviewed';
      text = short + ', ' + day + ': ' + (last.kind === 'rating_overridden' ? 'rating changed to ' + String(last.to || '') + why : 'confirmed');
    }
  }
  if (fixedText) return { state: 'fixed', text: FIXED_TEXT_LABEL, short: '', earlier: last ? text : '' };
  return { state, text, short, earlier: '' };
}

// Nothing is affected any more (ADR 0043): engine Get-FixedTextView; tests/assessment/nothing-affected.json, 'page'.
// The assess flow marks its own texts by what it writes to crdr_model.
const FIXED_TEXT_MODEL = 'Change Radar: nothing affected';
function getFixedTextView(model: string | null | undefined, overrideImpact: string | null | undefined): { fixedText: boolean; label: string; overrideNote: string } {
  if (model !== FIXED_TEXT_MODEL) return { fixedText: false, label: '', overrideNote: '' };
  return {
    fixedText: true, label: FIXED_TEXT_LABEL,
    overrideNote: overrideImpact ? 'A person changed this rating to ' + capitalised(overrideImpact) + ', and that still stands. The rules now give None, because nothing in your estate is affected now.' : '',
  };
}

// The 'Create a Planner task' handler (ADR 0042 item 1): engine Get-PlannerLine; tests/handlers/planner.json, 'line'.
// handlerOn is whether the handler's subscription is enabled; null when the page couldn't read it, and then it says nothing.
function getPlannerLine(handlerOn: boolean | null | undefined, taskId: string | null | undefined, assigned: boolean): { side: string; dialog: string } {
  const known = handlerOn === true || handlerOn === false, name = 'the "Create a Planner task" handler';
  const side = taskId ? (handlerOn === false ? 'Task made; the handler is now off, so it is no longer updated' : 'Task made')
    : !known || !assigned ? '' : handlerOn ? 'No task yet' : 'No task: the handler is off';
  const dialog = !known ? ''
    : !handlerOn ? (taskId ? 'Planner: this change has a task, but ' + name + ' is off, so the task is no longer updated. An Admin can switch it on.' : 'Planner: ' + name + ' is off in this install, so no task is made. An Admin can switch it on.')
      : taskId ? 'Planner: this change has a task. Changing the person or the date updates it.' : "Planner: a task is made for the person you assign, in your organisation's plan.";
  return { side, dialog };
}
// Say when a source stops (ADR 0039, decision 8; engine ChangeRadar.Sources Get-StoppedLine; cases in tests/sources/sources.json
// "lines" and "names"). Rows are crdr_sourcestatus as the Check sources flow left them. Times are UTC.
type SourceRow = { source: string; name: string; stopped: boolean; firstWatched?: string | null; lastGoodRun?: string | null; latestError?: string | null; lastChecked?: string | null };
// From 0.6.1 (ADR 0044): readNothing marks a source whose latest run succeeded but read nothing; shown is its table cell (the
// latest error, led by 'Read nothing: ' for such a run); column is the heading of the table's third column.
type StoppedSource = { source: string; name: string; lastGoodRun: string | null; lastGood: string; latestError: string; sinceMs: number | null; readNothing: boolean; shown: string };
type StoppedLine = { kind: 'none' | 'stopped' | 'unchecked'; lead: string; text: string; hours: number; sources: StoppedSource[]; column: string };
const SOURCE_IN_TEXT: Record<string, string> = { 'service-health': 'service health', 'message-center': 'Message Center', roadmap: 'the roadmap', 'estate-inventory': 'the estate inventory', horizons: 'horizons', fingerprint: 'fingerprinting', match: 'matching', assess: 'rating', 'dataverse-detail': 'Dataverse detail' };
const SOURCES_PAUSED_HOURS = 8;
function toUtcMs(value: string | null | undefined): number | null {
  if (!value) return null;
  const t = Date.parse(/[zZ]|[+-]\d\d:?\d\d$/.test(value) ? value : value + (value.length <= 10 ? 'T00:00:00Z' : 'Z'));
  return isNaN(t) ? null : t;
}
// 'Sunday 20 December', and with the time 'Sunday 20 December, 05:00'.
function formatSourceDay(ms: number | null, withTime: boolean): string {
  if (ms === null) return '';
  const d = new Date(ms);
  const day = WEEKDAY_NAMES[d.getUTCDay()] + ' ' + d.getUTCDate() + ' ' + MONTH_NAMES[d.getUTCMonth()];
  return withTime ? day + ', ' + String(d.getUTCHours()).padStart(2, '0') + ':' + String(d.getUTCMinutes()).padStart(2, '0') : day;
}
// 'A', 'A and B', 'A, B and C'; past three, the first three 'and N more'.
function joinSourceNames(names: string[]): string {
  const n = names.filter((x) => !!x);
  if (n.length > 3) return n[0] + ', ' + n[1] + ', ' + n[2] + ' and ' + (n.length - 3) + ' more';
  if (n.length <= 1) return n.join('');
  return n.slice(0, n.length - 1).join(', ') + ' and ' + n[n.length - 1];
}
// Whether a stopped source's latest run succeeded but read nothing (ADR 0044; engine Test-ReadNothing; cases "readNothing" in
// tests/sources/sources.json). The stored latest error is the run's name, then ' | ' and its gaps: the name ends at the first
// ' | '. It read nothing when all three of these hold. The gaps say 'page shape changed' and neither part says the run failed
// or was incomplete (the engine's run verdict 'shape-changed'). The name says 'in scope 0,', as a feed collector's run name
// does when the run read no row in scope: a partly read page (one table's rows not read, another's read) that gave a row in
// scope says 'in scope 1' or more and is shown as before 0.6.1, and so is a name with no count; one that gave none says
// 'in scope 0,' and is marked. And the text is shorter than the 4,000 characters the row stores: one that fills them may
// have been cut, and what was cut may have said the run failed. The length is measured on the text as stored, as the engine
// measures it: toLowerCase can lengthen a text (U+0130 becomes two characters). Case is ignored.
const SOURCE_SCOPE_STATES = ['failed', 'timedout', 'cancelled', 'aborted', 'skipped', 'not run'];
const SOURCE_ERROR_MAX = 4000;
function testReadNothing(latestError: string | null | undefined): boolean {
  const stored = String(latestError || '');
  if (stored.length >= SOURCE_ERROR_MAX) return false;
  const t = stored.toLowerCase();
  const i = t.indexOf(' | ');
  if (i < 0) return false;
  const name = t.slice(0, i), gaps = t.slice(i + 3);
  if (!name.includes('in scope 0,')) return false;
  if (name.startsWith('incomplete ') || name.includes('failed')) return false;
  if (SOURCE_SCOPE_STATES.some((s) => gaps.includes('collect ' + s) || gaps.includes('collect scope: ' + s))) return false;
  return gaps.includes('page shape changed');
}
function getStoppedLine(rows: SourceRow[], nowMs: number): StoppedLine {
  const checked = rows.map((r) => toUtcMs(r.lastChecked)).filter((t): t is number => t !== null).sort((a, b) => b - a);
  if (checked.length > 0 && (nowMs - checked[0]) / 3600000 > SOURCES_PAUSED_HOURS) {
    const h = Math.floor((nowMs - checked[0]) / 3600000);
    return { kind: 'unchecked', lead: '', text: "Change Radar hasn't checked its sources for " + h + ' hours.', hours: h, sources: [], column: '' };
  }
  const down: StoppedSource[] = rows.filter((r) => r.stopped).map((r) => {
    const g = toUtcMs(r.lastGoodRun), w = toUtcMs(r.firstWatched);
    const error = r.latestError || '', readNothing = testReadNothing(error);
    return { source: r.source, name: r.name, lastGoodRun: r.lastGoodRun || null, lastGood: formatSourceDay(g, true), latestError: error, sinceMs: g !== null && (w === null || g > w) ? g : w, readNothing, shown: readNothing ? 'Read nothing: ' + error : error };
  }).sort((a, b) => {
    // By name in lower case, then key, character by character, as the engine and the flow order them (a tab sorts before a space).
    const x = String(a.name || '').toLowerCase() + '\t' + a.source, y = String(b.name || '').toLowerCase() + '\t' + b.source;
    return x < y ? -1 : x > y ? 1 : 0;
  });
  if (down.length === 0) return { kind: 'none', lead: '', text: '', hours: 0, sources: [], column: '' };
  const since = down.map((d) => d.sinceMs).filter((t): t is number => t !== null).sort((a, b) => a - b);
  const lead = down.length === 1 ? '1 source has stopped:' : down.length + ' sources have stopped:';
  const names = joinSourceNames(down.map((d) => SOURCE_IN_TEXT[d.source] || d.name));
  // ADR 0044: say so when a latest run succeeded but read nothing, after the day; the table's third heading follows.
  const rn = down.filter((d) => d.readNothing).length;
  const said = rn === 0 ? '' : rn < down.length ? ' ' + rn + ' of them ran but read nothing.' : rn === 1 ? ' Its latest run read nothing.' : ' Their latest runs read nothing.';
  return { kind: 'stopped', lead, text: names + ', since ' + formatSourceDay(since.length ? since[0] : null, false) + '.' + said, hours: 0, sources: down, column: rn > 0 ? 'Latest run' : 'Latest error' };
}

// What people see of the estate at scale (ADR 0040, sections 3 to 5): mirrors engine Get-EstateLoading,
// Format-EstateLoadingLine and Format-AssetPresence, with the same cases (tests/radar/radar.json).
const PROMPT_TYPE = 'microsoft.aibuilder/prompts';
function formatLongDay(value: string | null | undefined): string | null {
  const ms = toUtcDayMs(value);
  if (ms === null) return null;
  const d = new Date(ms);
  return d.getUTCDate() + ' ' + LONG_MONTHS[d.getUTCMonth()] + ' ' + d.getUTCFullYear();
}
function formatCount(n: number): string {
  return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
}
// The words after "Your estate is still loading:".
function formatEstateLoadingLine(waiting: number, read: number): string {
  return formatCount(waiting) + ' of ' + formatCount(read) + (read === 1 ? ' item ' : ' items ') + (waiting === 1 ? 'is' : 'are') + ' still to be read, so counts may be low until it finishes.';
}
type EstateRun = { collector?: string | null; name?: string | null; startedOn?: string | null };
type EstateLoading = { waiting: number; read: number; text: string };
// null, or what the "still loading" line says: the newest estate-inventory run that didn't fail, when its name ends with
// the night's counts and some items are waiting. A newest run with no counts gives null: an older count would mislead.
function getEstateLoading(runs: EstateRun[]): EstateLoading | null {
  let newest: EstateRun | null = null, newestAt = -Infinity;
  runs.forEach((r) => {
    if (r.collector !== 'estate-inventory' || String(r.name || '').indexOf(': FAILED: ') >= 0) return;
    const at = Date.parse(String(r.startedOn || ''));
    if (!isNaN(at) && at > newestAt) { newest = r; newestAt = at; }
  });
  if (!newest) return null;
  const m = /read (\d+), saved \d+, not saved \d+, waiting (\d+), back \d+, gone \d+, gone waiting \d+$/.exec(String((newest as EstateRun).name || ''));
  if (!m) return null;
  const read = parseInt(m[1], 10), waiting = parseInt(m[2], 10);
  if (waiting <= 0) return null;
  return { waiting, read, text: formatEstateLoadingLine(waiting, read) };
}
type PresenceAsset = { type?: string | null; source?: string | null; sourceId?: string | null; goneSince?: string | null; lastSeen?: string | null };
// Where an asset is: "In the tenant", "Gone since <day>: not counted", or "Last seen <day>" for a prompt or an estate
// loaded by script, which the estate flow doesn't find. counted is false only for something that has gone.
function formatAssetPresence(a: PresenceAsset): { text: string; counted: boolean } {
  if (a.goneSince) return { text: 'Gone since ' + (formatLongDay(a.goneSince) || '') + ': not counted', counted: false };
  const inventory = a.source !== 'synthetic' && a.type !== PROMPT_TYPE && !/^(synthetic|fixture)\//i.test(String(a.sourceId || ''));
  return { text: inventory ? 'In the tenant' : a.lastSeen ? 'Last seen ' + formatLongDay(a.lastSeen) : 'Last seen: not recorded', counted: true };
}
// ENGINE:END

// ---------------------------------------------------------------------------------------------
// The page error block (rules.md, Missing Error Handling), unchanged apart from PAGE_NAME.

type PageErrorKind = 'read' | 'write' | 'indeterminate' | 'network' | 'render';
type PageErrorView = {
  operation: string;
  message: string;
  fallbackKey: string;
  code?: string;
  kind: PageErrorKind;
  retry?: () => void;
};
type PageErrorTelemetry = {
  trackException?: (error: unknown, properties?: Record<string, unknown>) => void;
};

const PAGE_NAME = 'Radar';

const ERROR_COPY: Record<string, string> = {
  'error.read': 'Unable to load data. Please try again.',
  'error.write': 'The change could not be saved. Refresh before trying again.',
  'error.network': 'The request did not go through. You can try again.',
  'error.indeterminate': "We couldn't confirm this completed — refresh before retrying.",
  'error.render': 'This page hit a problem and could not render. Refresh the page.',
  'error.tryAgain': 'Try again',
};

function translate(key: string): string {
  return ERROR_COPY[key] || key;
}

function reportPageError(
  pageName: string,
  operation: string,
  code: unknown,
  message: unknown,
  kind: PageErrorKind,
  retry?: () => void,
  appInsights?: PageErrorTelemetry,
): PageErrorView {
  const fields: Record<string, unknown> = {};
  for (const path of ['code', 'errorCode', 'message', 'error.code', 'error.message']) {
    try {
      let value: unknown = message;
      for (const part of path.split('.')) {
        value = value !== null && typeof value === 'object' ? (value as Record<string, unknown>)[part] : undefined;
      }
      fields[path] = value;
    } catch {
      fields[path] = undefined;
    }
  }
  let normalizedCode = '';
  for (const candidate of [code, fields['code'], fields['errorCode'], fields['error.code']]) {
    const text = typeof candidate === 'string' ? candidate : typeof candidate === 'number' && Number.isFinite(candidate) ? String(candidate) : '';
    normalizedCode = text.replace(/[\s\u0000-\u001f\u007f-\u009f]+/g, ' ').trim().slice(0, 80);
    if (normalizedCode) break;
  }
  let normalizedMessage = '';
  for (const candidate of [message, fields['message'], fields['error.message']]) {
    const line = typeof candidate === 'string' ? candidate.trim().split(/[\r\n\u2028\u2029]/)[0].replace(/[\s\u0000-\u001f\u007f-\u009f]+/g, ' ').trim() : '';
    if (!line || /^\[object [^\]]*\]$/.test(line) || /^at\s.*(?::\d+:\d+\)?|\((?:native|<anonymous>)\))$/.test(line)) continue;
    normalizedMessage = line.length > 300 ? line.slice(0, 299) + '\u2026' : line;
    break;
  }
  console.error('[' + String(pageName).replace(/[\r\n\]]/g, '') + '] ' + operation + ' failed', { code: normalizedCode, message: normalizedMessage });
  void appInsights;
  const quiet = kind === 'indeterminate' || kind === 'render';
  const view: PageErrorView = { operation, message: quiet ? '' : normalizedMessage, fallbackKey: 'error.' + kind, kind };
  if (normalizedCode) view.code = normalizedCode;
  if (typeof retry === 'function' && (kind === 'read' || kind === 'network')) view.retry = retry;
  return view;
}

function PageErrorBar(props: { error: PageErrorView | null }) {
  const { error } = props;
  if (!error) return null;
  return (
    <MessageBar intent="error">
      <MessageBarBody>{error.message || translate(error.fallbackKey)}</MessageBarBody>
      {error.retry && (
        <MessageBarActions>
          <Button onClick={error.retry}>{translate('error.tryAgain')}</Button>
        </MessageBarActions>
      )}
    </MessageBar>
  );
}

class PageErrorBoundary extends React.Component<
  { children: React.ReactNode; appInsights?: PageErrorTelemetry },
  { failed: boolean }
> {
  public state = { failed: false };

  public static getDerivedStateFromError(): { failed: boolean } {
    return { failed: true };
  }

  public componentDidCatch(error: Error): void {
    reportPageError(PAGE_NAME, 'render', undefined, error, 'render');
  }

  public render(): React.ReactNode {
    if (this.state.failed) {
      return (
        <MessageBar intent="error">
          <MessageBarBody>{translate('error.render')}</MessageBarBody>
        </MessageBar>
      );
    }
    return this.props.children;
  }
}

// ---------------------------------------------------------------------------------------------
// Lookup references (rules.md, Lookup references), unchanged.

type LookupReference = { table: string; id: string };
type LookupNormalization =
  | { state: 'unset' }
  | { state: 'resolved'; reference: LookupReference }
  | { state: 'needs-target'; id: string }
  | { state: 'invalid' };

const LOOKUP_GUID = /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/;
const LOOKUP_QUALIFIED = /^\/([a-z_][a-z0-9_]*)\(([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\)$/;

function normalizeLookupReference(
  row: unknown,
  property: string,
  allowedTargets: readonly string[],
): LookupNormalization {
  if (typeof row !== 'object' || row === null || Array.isArray(row) || allowedTargets.length === 0) return { state: 'invalid' };
  const record = row as Record<string, unknown>;
  if (!Object.prototype.hasOwnProperty.call(record, property)) return { state: 'invalid' };
  const raw = record[property];
  if (raw === null) return { state: 'unset' };
  if (typeof raw !== 'string') return { state: 'invalid' };
  const value = raw.trim();
  const qualified = LOOKUP_QUALIFIED.exec(value);
  if (!qualified && !LOOKUP_GUID.test(value)) return { state: 'invalid' };
  const prefix = qualified ? qualified[1] : undefined;
  const id = (qualified ? qualified[2] : value).toLowerCase();
  if (prefix !== undefined && !allowedTargets.includes(prefix)) return { state: 'invalid' };
  const annotationKey = `${property}@Microsoft.Dynamics.CRM.lookuplogicalname`;
  let annotation: string | undefined;
  if (Object.prototype.hasOwnProperty.call(record, annotationKey)) {
    const named = record[annotationKey];
    if (typeof named !== 'string' || !allowedTargets.includes(named)) return { state: 'invalid' };
    annotation = named;
  }
  if (annotation !== undefined && prefix !== undefined && annotation !== prefix) return { state: 'invalid' };
  const table = annotation ?? prefix ?? (allowedTargets.length === 1 ? allowedTargets[0] : undefined);
  return table === undefined ? { state: 'needs-target', id } : { state: 'resolved', reference: { table, id } };
}

// ---------------------------------------------------------------------------------------------
// Choice values (schema.json order; option value = 169890000 + ordinal) and labels.

const SOURCE_CODES: Record<number, string> = {
  169890000: 'graph_mc', 169890001: 'graph_health', 169890002: 'roadmap', 169890003: 'blog', 169890004: 'community_archive', 169890005: 'manual', 169890006: 'feed',
};
const SOURCE_LABELS: Record<string, string> = {
  graph_mc: 'Message Center', graph_health: 'Service health', roadmap: 'Roadmap', blog: 'Blog', community_archive: 'Community archive', manual: 'Manual', feed: 'Feeds (Learn pages and blogs)',
};
const SOURCE_ORDER = ['graph_mc', 'graph_health', 'roadmap', 'feed', 'blog', 'community_archive', 'manual'];
const HORIZON_CODES: Record<number, string> = { 169890000: 'now', 169890001: 'imminent', 169890002: 'future' };
const HORIZON_OPTIONS: Array<{ value: string; label: string }> = [
  { value: 'now', label: 'Now' },
  { value: 'imminent', label: 'Imminent' },
  { value: 'future', label: 'Future' },
];
const IMPACT_CODES: Record<number, string> = { 169890000: 'none', 169890001: 'low', 169890002: 'medium', 169890003: 'high', 169890004: 'critical' };
const IMPACT_LABELS: Record<string, string> = { none: 'None', low: 'Low', medium: 'Medium', high: 'High', critical: 'Critical', unrated: 'Not yet rated' };
const IMPACT_RANK: Record<string, number> = { critical: 5, high: 4, medium: 3, low: 2, none: 1, unrated: 0 };
const IMPACT_TYPE_CODES: Record<number, string> = { 169890000: 'risk', 169890001: 'opportunity', 169890002: 'risk_and_opportunity' };
const IMPACT_TYPE_LABELS: Record<string, string> = { risk: 'Risk', opportunity: 'Opportunity', risk_and_opportunity: 'Risk and opportunity' };
const NATURE_CODES: Record<number, string> = {
  169890000: 'breaking', 169890001: 'deprecation', 169890002: 'behaviour_change', 169890003: 'new_capability', 169890004: 'licensing', 169890005: 'incident', 169890006: 'informational', 169890007: 'regulatory',
};
// ADR 0028 claim limit 1: shown with every regulatory signal.
const CLAIM_LIMITS = 'Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you.';
// Time frame choices on the Regulatory change section. The date is the item's own, so no label says "applies".
const REG_TIME_FRAME_OPTIONS: { value: string; label: string; text: string }[] = [
  { value: '', label: 'Any date', text: '' },
  { value: 'next30', label: 'Next 30 days', text: 'in the next 30 days' },
  { value: 'next90', label: 'Next 90 days', text: 'in the next 90 days' },
  { value: 'next365', label: 'Next 12 months', text: 'in the next 12 months' },
  { value: 'past', label: 'Past dates', text: 'before today' },
];
function regTimeFrameText(v: string): string {
  const o = REG_TIME_FRAME_OPTIONS.filter((x) => x.value === v)[0];
  return o ? o.text : '';
}
const ASSET_SOURCE_LIVE = 169890000;
const ASSET_SOURCE_SYNTHETIC = 169890002;
const ASSET_SOURCE_LABELS: Record<number, string> = { 169890000: 'Live', 169890001: 'Fixture', 169890002: 'Synthetic' };
const ENV_TYPE_LABELS: Record<number, string> = { 169890000: 'Production', 169890001: 'Sandbox', 169890002: 'Developer', 169890003: 'Default', 169890004: 'Trial' };
const TIER_LABELS: Record<number, string> = { 169890000: 'Full', 169890001: 'Reader', 169890002: 'Maker', 169890003: 'Public' };
const TIER_MEANING: Record<number, string> = {
  169890000: 'Full access: every source is read, and the estate covers the whole tenant.',
  169890001: 'Reader access: Message Center through your own access; the estate covers only environments you can reach.',
  169890002: 'Maker access: public sources only; the estate covers only what you own or can see.',
  169890003: 'Public access: public sources only; no estate, so every rating is generic.',
};
const TIER_LIMIT_ORDER: Record<number, number> = { 169890003: 0, 169890002: 1, 169890001: 2, 169890000: 3 };
const THEMES = [
  'Copilot Credits and consumption',
  'Capability moving into Copilot',
  'Governance and controls',
  'Agents and Work IQ platform',
  'Maker experience',
  'Copilot for end users',
  'AI models and lifecycle',
  'Other',
];
// seed/themes.csv also has 'Service incidents' (a rule theme). This page lists service health incidents only in the
// active incidents tile, never as items, so that theme would always be empty here and is left out.
const NOT_THEMED = '__none';
const NOT_RATED = '__none';

// Simon, 2026-11-24: 'Later or landed' split into Landed and Later; items without a key date are counted beside the grid.
const BUCKETS: Array<{ key: string; label: string }> = [
  { key: 'landed', label: 'Landed' },
  { key: 'next30', label: 'Next 30 days' },
  { key: 'm1to3', label: '1–3 months' },
  { key: 'm3to6', label: '3–6 months' },
  { key: 'later', label: 'Later' },
];
const MATRIX_ROWS: Array<{ key: string; label: string }> = [
  { key: 'high', label: 'High or critical' },
  { key: 'medium', label: 'Medium' },
  { key: 'low', label: 'Low' },
  { key: 'none', label: 'Rated no impact' },
  { key: 'unrated', label: 'Not yet rated' },
];
const TIMELINE_ROWS: Array<{ key: string; label: string }> = [
  { key: 'imminent', label: 'Imminent' },
  { key: 'retiring', label: 'Retiring' },
  { key: 'shipped', label: 'Shipped' },
  { key: 'future', label: 'Future' },
];
const CELL_LIMIT = 8;
const TABLE_LIMIT = 20;

type SignalRow = ReadableTableRow<crdr_signal>;
type AssessmentRow = ReadableTableRow<crdr_assessment>;
type ExposureRow = ReadableTableRow<crdr_exposure>;
type AssetRow = ReadableTableRow<crdr_asset>;
type RunRow = ReadableTableRow<crdr_collectionrun>;
type SolutionRow = ReadableTableRow<crdr_solution>;
type MemberRow = ReadableTableRow<crdr_solutionmember>;
type SignalFpRow = ReadableTableRow<crdr_signalfingerprint>;
type AssetFpRow = ReadableTableRow<crdr_assetfingerprint>;
type ConfigRow = ReadableTableRow<crdr_config>;
type FeedRow = ReadableTableRow<crdr_feed>;
// A feed as the Regulatory change section shows it: its name, and the profile's label and attribution line (ADR 0028).
type FeedInfo = { name: string; label: string; attribution: string };

type RawBundle = {
  signals: SignalRow[];
  assessments: AssessmentRow[];
  exposures: ExposureRow[];
  assets: AssetRow[];
  hasDemoData: boolean;
  runs: RunRow[];
  solutions: SolutionRow[];
  members: MemberRow[];
  signalFps: SignalFpRow[];
  assetFps: AssetFpRow[];
  demoData: string | null;
  demoConfigId: string | null; // the demo_data row, so the header switch can change it (null: no row, demo data on)
  feeds: FeedRow[];
  outcomeConfig: ConfigRow[]; // outcome_rule.*, capability_map.* and triage_target_* settings (release plan 0.5.0)
};

// A solution as the page shows it: one per source and unique name (a solution deployed to several environments is one
// solution here), plus the two catch-all groups. Live and demo never share a key.
type SolutionOption = { key: string; source: number; uniquename: string; label: string; microsoft: boolean; catchAll: boolean };

type AssessmentView = {
  id: string | null;
  source: number | null;
  estateImpact: string | null;
  overrideImpact: string | null;
  rationale: string;
  action: string;
  assessedOn: number;
  whoActs: string; // ADR 0042 item 2: codes, 'none', or '' when not known
  model: string;
  summary: string; // the estate summary; Change Radar's own words when nothing is affected any more (ADR 0043)
  earlier: { impact: string | null; rationale: string; action: string; assessedOn: string } | null; // ADR 0043: kept when the fixed texts were written
};

type Item = {
  id: string;
  ref: string;
  title: string;
  summary: string;
  products: string[];
  productsText: string;
  source: string;
  horizon: string | null;
  keyDate: string | null;
  textDate: string | null; // the date a Message Center notice gives only in its text (ADR 0041)
  dateLabel: string;
  actionRequired: boolean;
  genericImpact: string | null;
  nature: string | null;
  jurisdiction: string;
  sectors: string;
  feedId: string | null;
  impactType: string | null;
  risk: string;
  opportunity: string;
  audience: string;
  whoActs: string; // the signal's own 'who acts', for a typical organisation: used when the estate shown has no assessment
  plannerTaskId: string; // the task the 'Create a Planner task' handler made for this change, if any (ADR 0042)
  theme: string | null;
  watched: boolean;
  confidence: string;
  url: string;
  live: AssessmentView | null;
  impact: ItemImpact;
  solutionKeys: string[];
  // Solutions this signal is related to (not affects): solution key -> links such as 'connector: shared_teams'.
  related: Record<string, string[]>;
};

type EstateEntry = {
  key: string;
  item: Item;
  sourceLabel: string;
  assetCount: number;
  byType: Array<{ label: string; count: number }>;
  byEnv: Array<{ label: string; count: number }>;
  assessment: AssessmentView | null;
  impact: string;
  assetIds: string[];
  source: number;
};

// solutionScope: '' = signals that affect the solution and signals related to it; 'affects' = exposures only.
type Filters = { tile: string; horizon: string; source: string; product: string; theme: string; impactType: string; watched: string; solution: string; solutionScope: string };
const EMPTY_FILTERS: Filters = { tile: '', horizon: '', source: '', product: '', theme: '', impactType: '', watched: '', solution: '', solutionScope: '' };
const FACET_CODES: Record<number, string> = {
  169890000: 'product', 169890001: 'resource_type', 169890002: 'connector', 169890003: 'capability', 169890004: 'auth_mode',
  169890005: 'harness', 169890006: 'setting', 169890007: 'environment_type', 169890008: 'model',
};
const FINGERPRINT_ACCEPTED = 169890000;
const RELATED_FACET_FILTER = RELATED_FACETS.map((f) => {
  const code = Object.keys(FACET_CODES).filter((c) => FACET_CODES[Number(c)] === f)[0];
  return 'crdr_facet eq ' + code;
}).join(' or ');

// ---------------------------------------------------------------------------------------------
// Row mapping helpers.

function codeOf(value: unknown, map: Record<number, string>): string | null {
  const n = typeof value === 'number' ? value : typeof value === 'string' && value !== '' ? Number(value) : NaN;
  return isNaN(n) ? null : map[n] || null;
}

function isTrue(value: unknown): boolean {
  return value === true || value === 1 || value === '1' || value === 'true';
}

function textOf(value: unknown): string {
  return typeof value === 'string' ? value : value === null || value === undefined ? '' : String(value);
}

// A date-only column may arrive as a yyyy-MM-dd string, an ISO string, or a Date the host built either at UTC
// midnight or at local midnight. Return the calendar day as yyyy-MM-dd.
function toDayString(value: unknown): string | null {
  if (value === null || value === undefined || value === '') return null;
  if (value instanceof Date) {
    if (isNaN(value.getTime())) return null;
    const utcMidnight = value.getUTCHours() === 0 && value.getUTCMinutes() === 0;
    const ms = utcMidnight
      ? Date.UTC(value.getUTCFullYear(), value.getUTCMonth(), value.getUTCDate())
      : Date.UTC(value.getFullYear(), value.getMonth(), value.getDate());
    return formatUtcDay(ms);
  }
  const s = String(value);
  if (/^\d{4}-\d{2}-\d{2}$/.test(s)) return s;
  const ms = toUtcDayMs(s);
  return ms === null ? null : formatUtcDay(ms);
}

// A date and time column as an ISO string, or null: it may arrive as a string or as a Date the host built.
function isoOf(value: unknown): string | null {
  if (value instanceof Date) return isNaN(value.getTime()) ? null : value.toISOString();
  return textOf(value) || null;
}

function timeOf(value: unknown): number {
  if (value instanceof Date) return value.getTime();
  const t = Date.parse(textOf(value));
  return isNaN(t) ? 0 : t;
}

function stripHtml(html: string): string {
  const named: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' };
  const text = html
    .replace(/<(br|\/p|\/li|\/h\d)[^>]*>/gi, ' ')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&(#\d+|#x[0-9a-f]+|[a-z]+);/gi, (whole, ent: string) => {
      if (ent[0] === '#') {
        const code = ent[1] === 'x' || ent[1] === 'X' ? parseInt(ent.slice(2), 16) : parseInt(ent.slice(1), 10);
        return isNaN(code) ? whole : String.fromCharCode(code);
      }
      return named[ent.toLowerCase()] ?? whole;
    });
  return text.replace(/\s+/g, ' ').trim();
}

function cut(text: string, max: number): string {
  return text.length > max ? text.slice(0, max - 1).trimEnd() + '\u2026' : text;
}

function splitProducts(value: string): string[] {
  const parts = value.split(/[;,]/).map((p) => p.trim()).filter((p) => p !== '');
  return Array.from(new Set(parts));
}

function lookupId(row: unknown, property: string, target: string): string | null {
  const n = normalizeLookupReference(row, property, [target]);
  return n.state === 'resolved' ? n.reference.id : null;
}

function toAssessmentView(row: AssessmentRow): AssessmentView {
  const r = row as unknown as Record<string, unknown>;
  return {
    id: textOf(r.crdr_assessmentid).toLowerCase() || null,
    source: typeof r.crdr_source === 'number' ? (r.crdr_source as number) : r.crdr_source ? Number(r.crdr_source) : null,
    estateImpact: codeOf(r.crdr_estateimpact, IMPACT_CODES),
    overrideImpact: codeOf(r.crdr_overrideimpact, IMPACT_CODES),
    rationale: textOf(r.crdr_rationale),
    action: textOf(r.crdr_recommendedaction),
    assessedOn: timeOf(r.crdr_assessedon),
    whoActs: textOf(r.crdr_whoacts),
    model: textOf(r.crdr_model),
    summary: textOf(r.crdr_exposuresummary),
    earlier: r.crdr_earlierassessedon || r.crdr_earlierrationale
      ? { impact: codeOf(r.crdr_earlierimpact, IMPACT_CODES), rationale: textOf(r.crdr_earlierrationale), action: textOf(r.crdr_earlieraction), assessedOn: textOf(r.crdr_earlierassessedon) }
      : null,
  };
}

function utcTodayMs(): number {
  const now = new Date();
  return Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
}

function formatDisplayDate(day: string | null): string {
  const ms = toUtcDayMs(day);
  if (ms === null) return 'No date';
  return new Date(ms).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' });
}

function countBy(labels: string[]): Array<{ label: string; count: number }> {
  const counts: Record<string, number> = {};
  labels.forEach((l) => { counts[l] = (counts[l] || 0) + 1; });
  return Object.keys(counts)
    .map((label) => ({ label, count: counts[label] }))
    .sort((a, b) => b.count - a.count || a.label.localeCompare(b.label));
}

function byDateThenTitle(a: Item, b: Item): number {
  const da = toUtcDayMs(a.keyDate);
  const db = toUtcDayMs(b.keyDate);
  if (da !== db) {
    if (da === null) return 1;
    if (db === null) return -1;
    return da - db;
  }
  return compareTitles(a.title, b.title);
}

function impactRow(impact: string): string {
  if (impact === 'high' || impact === 'critical') return 'high';
  if (impact === 'medium' || impact === 'low' || impact === 'none') return impact;
  return 'unrated';
}

function themeKey(item: Item): string {
  if (!item.theme) return NOT_THEMED;
  return THEMES.indexOf(item.theme) >= 0 ? item.theme : 'Other';
}

function impactBadgeColour(impact: string): 'danger' | 'warning' | 'success' | 'informative' {
  if (impact === 'high' || impact === 'critical') return 'danger';
  if (impact === 'medium') return 'warning';
  if (impact === 'low') return 'success';
  return 'informative';
}

function basisLabel(basis: string): string {
  if (basis === 'override') return 'override';
  if (basis === 'estate') return 'estate rating';
  if (basis === 'generic') return 'generic rating';
  return 'not yet rated';
}

function passesTile(item: Item, tile: string, todayMs: number): boolean {
  if (!tile) return true;
  if (tile === 'now') return false;
  if (tile === 'action') return item.actionRequired;
  if (tile === 'high') return HIGH_IMPACTS.indexOf(item.impact.impact) >= 0;
  if (tile === 'retiring') return isRetiringItem(item, todayMs);
  if (tile === 'future') return item.source === 'roadmap' && item.horizon === 'future';
  return true;
}

function passesBar(item: Item, f: Filters): boolean {
  if (f.solution && item.solutionKeys.indexOf(f.solution) < 0 && (f.solutionScope === 'affects' || !item.related[f.solution])) return false;
  if (f.horizon && item.horizon !== f.horizon) return false;
  if (f.source && item.source !== f.source) return false;
  if (f.product && item.products.indexOf(f.product) < 0) return false;
  if (f.theme && themeKey(item) !== f.theme) return false;
  // Watch list (ADR 0015): signals a topic put on the list, or someone marked Watched.
  if (f.watched === 'watched' && !item.watched) return false;
  if (f.impactType) {
    if (f.impactType === NOT_RATED) { if (item.impactType) return false; }
    else if (item.impactType !== f.impactType) return false;
  }
  return true;
}

function openSignalForm(id: string, onError: (view: PageErrorView) => void): void {
  try {
    const xrm = (window as unknown as { Xrm?: { Navigation?: { openForm?: (o: unknown) => Promise<unknown> } } }).Xrm;
    const result = xrm?.Navigation?.openForm?.({ entityName: 'crdr_signal', entityId: id });
    if (result && typeof (result as Promise<unknown>).catch === 'function') {
      (result as Promise<unknown>).catch((error) => onError(reportPageError(PAGE_NAME, 'openSignal', undefined, error, 'read')));
    }
  } catch (error) {
    onError(reportPageError(PAGE_NAME, 'openSignal', undefined, error, 'read'));
  }
}

// ---------------------------------------------------------------------------------------------
// Data loading: one cached bundle, de-duplicated across the host double-mount (data-caching.md).

const winAny = window as any;
// v3: the bundle gained solutions and members (v2, ADR 0020) fingerprints for related signals (v3) the demo_data switch (v4) its row id for the header switch (v5) feeds with signal jurisdiction (v6, ADR 0028) and signal sectors (v7) and the outcome rules with exposure dates (v8, release plan 0.5.0) and the runs' names with where each asset is (v9, ADR 0040); a bundle cached by an earlier version must not be reused.
// v10: signals gained crdr_textdate (ADR 0041).
// v11: signals gained crdr_whoacts and crdr_plannertaskid, and assessments crdr_whoacts and crdr_model (ADR 0042, ADR 0043).
const CACHE_KEY = '__ppRadarHome_bundleCache_v11';
const INFLIGHT_KEY = '__ppRadarHome_bundleInflight_v11';

async function readAllRows<T>(first: DataTable<T>): Promise<T[]> {
  let page = first;
  const rows: T[] = page.rows.slice();
  while (page.hasMoreRows && page.loadMoreRows) {
    page = await page.loadMoreRows();
    page.rows.forEach((r) => rows.push(r));
  }
  return rows;
}

async function loadBundle(dataApi: GeneratedComponentProps['dataApi']): Promise<RawBundle> {
  const results = await Promise.allSettled([
    dataApi
      .queryTable('crdr_signal', {
        select: [
          'crdr_signalid', 'crdr_title', 'crdr_source', 'crdr_externalid', 'crdr_summary', 'crdr_products', 'crdr_horizon', 'crdr_keydate', 'crdr_textdate',
          'crdr_datelabel', 'crdr_actionrequired', 'crdr_url', 'crdr_genericimpact', 'crdr_nature', 'crdr_impacttype', 'crdr_risk',
          'crdr_opportunity', 'crdr_audience', 'crdr_whoacts', 'crdr_plannertaskid', 'crdr_theme', 'crdr_ratingconfidence', 'crdr_watched', 'crdr_jurisdiction', 'crdr_sectors', '_crdr_feed_value',
        ],
        filter: 'statecode eq 0',
        pageSize: 500,
      })
      .then((t) => readAllRows(t)),
    dataApi
      .queryTable('crdr_assessment', {
        select: ['crdr_assessmentid', '_crdr_signal_value', 'crdr_source', 'crdr_estateimpact', 'crdr_overrideimpact', 'crdr_rationale', 'crdr_recommendedaction', 'crdr_assessedon',
          'crdr_whoacts', 'crdr_model', 'crdr_exposuresummary', 'crdr_earlierimpact', 'crdr_earlierrationale', 'crdr_earlieraction', 'crdr_earlierassessedon'],
        pageSize: 500,
      })
      .then((t) => readAllRows(t)),
    dataApi
      .queryTable('crdr_exposure', {
        select: ['crdr_exposureid', 'crdr_name', '_crdr_signal_value', '_crdr_asset_value', 'crdr_source', 'crdr_status', 'createdon'],
        filter: 'crdr_status eq 169890000 or crdr_status eq 169890001',
        pageSize: 500,
      })
      .then((t) => readAllRows(t)),
    dataApi.queryTable('crdr_asset', { select: ['crdr_assetid'], filter: 'crdr_source ne 169890000', pageSize: 1 }),
    dataApi.queryTable('crdr_collectionrun', { select: ['crdr_collectionrunid', 'crdr_name', 'crdr_collector', 'crdr_accesstier', 'crdr_startedon'], orderBy: 'crdr_startedon desc', pageSize: 500 }),
    dataApi
      .queryTable('crdr_solution', { select: ['crdr_solutionid', 'crdr_name', 'crdr_uniquename', 'crdr_environmentid', 'crdr_microsoft', 'crdr_source'], pageSize: 500 })
      .then((t) => readAllRows(t)),
    dataApi
      .queryTable('crdr_solutionmember', { select: ['crdr_solutionmemberid', '_crdr_asset_value', '_crdr_solution_value'], pageSize: 500 })
      .then((t) => readAllRows(t)),
    dataApi
      .queryTable('crdr_signalfingerprint', {
        select: ['crdr_signalfingerprintid', '_crdr_signal_value', 'crdr_facet', 'crdr_value'],
        filter: 'crdr_status eq ' + FINGERPRINT_ACCEPTED + ' and (' + RELATED_FACET_FILTER + ')',
        pageSize: 500,
      })
      .then((t) => readAllRows(t)),
    dataApi.queryTable('crdr_config', { select: ['crdr_configid', 'crdr_value'], filter: "crdr_key eq 'demo_data'", pageSize: 1 }),
    dataApi
      .queryTable('crdr_assetfingerprint', { select: ['crdr_assetfingerprintid', '_crdr_asset_value', 'crdr_facet', 'crdr_value'], filter: RELATED_FACET_FILTER, pageSize: 500 })
      .then((t) => readAllRows(t)),
    dataApi.queryTable('crdr_feed', { select: ['crdr_feedid', 'crdr_name', 'crdr_profile'], pageSize: 500 }).then((t) => readAllRows(t)),
    dataApi
      .queryTable('crdr_config', {
        select: ['crdr_configid', 'crdr_key', 'crdr_value', 'crdr_description'],
        filter: "startswith(crdr_key,'outcome_rule.') or startswith(crdr_key,'capability_map.') or startswith(crdr_key,'triage_target')",
        pageSize: 500,
      })
      .then((t) => readAllRows(t)),
  ]);
  const operations = ['loadSignals', 'loadAssessments', 'loadExposures', 'loadDemoBadge', 'loadCollectionRuns', 'loadSolutions', 'loadSolutionMembers', 'loadSignalFingerprints', 'loadDemoSwitch', 'loadAssetFingerprints', 'loadFeeds', 'loadOutcomeRules'];
  let firstFailure: { operation: string; reason: unknown } | null = null;
  results.forEach((r, i) => {
    if (r.status === 'rejected' && !firstFailure) firstFailure = { operation: operations[i], reason: r.reason };
  });
  if (firstFailure) throw firstFailure;
  const signals = (results[0] as PromiseFulfilledResult<SignalRow[]>).value;
  const assessments = (results[1] as PromiseFulfilledResult<AssessmentRow[]>).value;
  const exposures = (results[2] as PromiseFulfilledResult<ExposureRow[]>).value;
  const demo = (results[3] as PromiseFulfilledResult<DataTable<AssetRow>>).value;
  const runs = (results[4] as PromiseFulfilledResult<DataTable<RunRow>>).value.rows;
  const solutions = (results[5] as PromiseFulfilledResult<SolutionRow[]>).value;
  const members = (results[6] as PromiseFulfilledResult<MemberRow[]>).value;
  const signalFps = (results[7] as PromiseFulfilledResult<SignalFpRow[]>).value;
  const demoRows = (results[8] as PromiseFulfilledResult<DataTable<ConfigRow>>).value.rows;
  const assetFps = (results[9] as PromiseFulfilledResult<AssetFpRow[]>).value;
  const feeds = (results[10] as PromiseFulfilledResult<FeedRow[]>).value;
  const outcomeConfig = (results[11] as PromiseFulfilledResult<ConfigRow[]>).value;
  const demoData = demoRows.length > 0 ? textOf((demoRows[0] as unknown as Record<string, unknown>).crdr_value) : null;
  const demoConfigId = demoRows.length > 0 ? textOf((demoRows[0] as unknown as Record<string, unknown>).crdr_configid) || null : null;

  // Assets behind the open exposures (the data API reads one table at a time).
  const assetIds = Array.from(new Set(exposures.map((e) => lookupId(e, '_crdr_asset_value', 'crdr_asset')).filter((id): id is string => !!id)));
  const assets: AssetRow[] = [];
  for (let i = 0; i < assetIds.length; i += 15) {
    const chunk = assetIds.slice(i, i + 15);
    try {
      const page = await dataApi.queryTable('crdr_asset', {
        select: ['crdr_assetid', 'crdr_name', 'crdr_resourcetype', 'crdr_environmenttype', 'crdr_environmentid', 'crdr_environmentname', 'crdr_source', 'crdr_sourceid', 'crdr_gonesince', 'crdr_lastseen'],
        filter: chunk.map((id) => 'crdr_assetid eq ' + id).join(' or '),
        pageSize: 50,
      });
      (await readAllRows(page)).forEach((a) => assets.push(a));
    } catch (reason) {
      throw { operation: 'loadAssets', reason };
    }
  }
  return { signals, assessments, exposures, assets, hasDemoData: demo.rows.length > 0, runs, solutions, members, signalFps, assetFps, demoData, demoConfigId, feeds, outcomeConfig };
}

// ---------------------------------------------------------------------------------------------
// Styles.

const useStyles = makeStyles({
  root: {
    height: '100%',
    overflowY: 'auto',
    boxSizing: 'border-box',
    position: 'relative',
    display: 'flex',
    flexDirection: 'column',
    gap: tokens.spacingVerticalL,
    padding: tokens.spacingHorizontalL,
    color: tokens.colorNeutralForeground1,
    backgroundColor: tokens.colorNeutralBackground2,
  },
  header: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: tokens.spacingHorizontalM, flexShrink: 0 },
  headerTitle: { marginRight: 'auto' },
  note: { color: tokens.colorNeutralForeground3 },
  headline: { fontSize: tokens.fontSizeBase500, lineHeight: tokens.lineHeightBase500, fontWeight: tokens.fontWeightSemibold, flexShrink: 0 },
  tiles: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(150px, 1fr))', gap: tokens.spacingHorizontalM, flexShrink: 0 },
  tile: {
    display: 'flex',
    flexDirection: 'column',
    alignItems: 'flex-start',
    height: 'auto',
    minHeight: '84px',
    padding: tokens.spacingHorizontalM,
    textAlign: 'left',
  },
  tileCount: { fontSize: tokens.fontSizeHero800, lineHeight: tokens.lineHeightHero800, fontWeight: tokens.fontWeightSemibold },
  filters: { display: 'flex', flexWrap: 'wrap', alignItems: 'flex-end', gap: tokens.spacingHorizontalM, flexShrink: 0 },
  filter: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXXS, minWidth: '160px' },
  card: { flexShrink: 0, display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalM },
  sectionHead: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: tokens.spacingHorizontalM },
  sectionTitle: { marginRight: 'auto' },
  sectionH2: { marginTop: '0', marginBottom: '0', marginRight: 'auto' },
  sectionToggle: {
    border: 'none',
    backgroundColor: 'transparent',
    padding: '0',
    display: 'inline-flex',
    alignItems: 'center',
    gap: tokens.spacingHorizontalS,
    textAlign: 'left',
    cursor: 'pointer',
    color: tokens.colorNeutralForeground1,
    fontFamily: tokens.fontFamilyBase,
    ':hover': { color: tokens.colorBrandForeground1 },
    ':focus-visible': { outline: '2px solid ' + tokens.colorStrokeFocus2 },
  },
  sectionBody: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalM },
  sectionTools: { display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalS, justifyContent: 'flex-end' },
  scrollX: { overflowX: 'auto' },
  itemButton: {
    display: 'flex',
    flexDirection: 'column',
    alignItems: 'flex-start',
    gap: '2px',
    width: '100%',
    textAlign: 'left',
    cursor: 'pointer',
    padding: '4px 6px 4px 10px',
    border: 'none',
    borderRadius: tokens.borderRadiusSmall,
    backgroundColor: tokens.colorNeutralBackground1,
    color: tokens.colorNeutralForeground1,
    fontFamily: tokens.fontFamilyBase,
    fontSize: tokens.fontSizeBase200,
    boxShadow: tokens.shadow2,
    ':hover': { backgroundColor: tokens.colorNeutralBackground1Hover },
    ':focus-visible': { outline: '2px solid ' + tokens.colorStrokeFocus2, outlineOffset: '1px' },
  },
  itemMeta: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: '4px', color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase100 },
  actionMark: { color: tokens.colorPaletteRedForeground1, fontWeight: tokens.fontWeightSemibold, display: 'inline-flex', alignItems: 'center', gap: '2px' },
  themes: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(260px, 1fr))', gap: tokens.spacingHorizontalM },
  theme: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXS, padding: tokens.spacingHorizontalS, backgroundColor: tokens.colorNeutralBackground3, borderRadius: tokens.borderRadiusMedium },
  themeHead: { display: 'flex', alignItems: 'baseline', gap: tokens.spacingHorizontalS },
  tlControls: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: tokens.spacingHorizontalS },
  tlScroll: { overflowX: 'auto', maxWidth: '100%' },
  tlTable: { borderCollapse: 'collapse', width: '100%', minWidth: '720px', tableLayout: 'fixed' },
  mxRowHead: { width: '130px', textAlign: 'left', paddingTop: tokens.spacingVerticalS, paddingBottom: tokens.spacingVerticalS, paddingRight: tokens.spacingHorizontalS, fontWeight: tokens.fontWeightSemibold, color: tokens.colorNeutralForeground2, fontSize: tokens.fontSizeBase200 },
  tlRowHead: { width: '96px', textAlign: 'left', paddingTop: tokens.spacingVerticalS, paddingBottom: tokens.spacingVerticalS, paddingRight: tokens.spacingHorizontalS, fontWeight: tokens.fontWeightSemibold, color: tokens.colorNeutralForeground2, fontSize: tokens.fontSizeBase200 },
  tlHead: { fontWeight: tokens.fontWeightRegular, fontSize: tokens.fontSizeBase100, color: tokens.colorNeutralForeground3, textAlign: 'center', paddingBottom: tokens.spacingVerticalXS, verticalAlign: 'bottom' },
  tlHeadNow: { fontWeight: tokens.fontWeightSemibold, fontSize: tokens.fontSizeBase100, color: tokens.colorBrandForeground1, textAlign: 'center', paddingBottom: tokens.spacingVerticalXS, verticalAlign: 'bottom', backgroundColor: tokens.colorBrandBackground2 },
  tlNowTag: { display: 'block', fontSize: tokens.fontSizeBase100, fontWeight: tokens.fontWeightRegular },
  tlCell: { textAlign: 'center', paddingTop: '4px', paddingBottom: '4px', borderTopWidth: '1px', borderTopStyle: 'solid', borderTopColor: tokens.colorNeutralStroke3 },
  tlCellNow: { textAlign: 'center', paddingTop: '4px', paddingBottom: '4px', borderTopWidth: '1px', borderTopStyle: 'solid', borderTopColor: tokens.colorNeutralStroke3, backgroundColor: tokens.colorBrandBackground2 },
  tlPill: {
    display: 'inline-flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center',
    minWidth: '40px', minHeight: '32px', paddingLeft: '6px', paddingRight: '6px',
    borderTopStyle: 'solid', borderRightStyle: 'solid', borderBottomStyle: 'solid', borderLeftStyle: 'solid',
    borderRadius: tokens.borderRadiusLarge, cursor: 'pointer', fontFamily: tokens.fontFamilyBase, color: tokens.colorNeutralForeground1,
    ':hover': { boxShadow: tokens.shadow4 },
    ':focus-visible': { outline: '2px solid ' + tokens.colorStrokeFocus2 },
  },
  tlCount: { fontSize: tokens.fontSizeBase300, fontWeight: tokens.fontWeightSemibold, lineHeight: tokens.lineHeightBase300 },
  tlAction: { fontSize: '10px', lineHeight: '12px', color: tokens.colorPaletteRedForeground2, fontWeight: tokens.fontWeightSemibold, whiteSpace: 'nowrap' },
  tlPanel: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalS, padding: tokens.spacingHorizontalM, backgroundColor: tokens.colorNeutralBackground3, borderRadius: tokens.borderRadiusMedium },
  tlPanelItem: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: tokens.spacingHorizontalS },
  srOnly: { position: 'absolute', width: '1px', height: '1px', overflow: 'hidden', clip: 'rect(0 0 0 0)', whiteSpace: 'nowrap' },
  legend: { display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalM, color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase200 },
  table: { minWidth: '980px', tableLayout: 'fixed' },
  solTable: { minWidth: '760px', tableLayout: 'fixed' },
  scopeBar: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', justifyContent: 'space-between', gap: tokens.spacingHorizontalM, padding: tokens.spacingHorizontalM, backgroundColor: tokens.colorNeutralBackground3, borderRadius: tokens.borderRadiusMedium },
  solBlock: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXS, paddingTop: tokens.spacingVerticalS, borderTopWidth: '1px', borderTopStyle: 'solid', borderTopColor: tokens.colorNeutralStroke3 },
  cellText: { display: 'flex', flexDirection: 'column', gap: '2px', paddingTop: tokens.spacingVerticalXS, paddingBottom: tokens.spacingVerticalXS, whiteSpace: 'normal', overflowWrap: 'anywhere' },
  muted: { color: tokens.colorNeutralForeground3 },
  linkButton: {
    border: 'none',
    backgroundColor: 'transparent',
    padding: '0',
    textAlign: 'left',
    cursor: 'pointer',
    color: tokens.colorBrandForegroundLink,
    fontFamily: tokens.fontFamilyBase,
    fontSize: tokens.fontSizeBase300,
    fontWeight: tokens.fontWeightSemibold,
    ':hover': { textDecorationLine: 'underline' },
    ':focus-visible': { outline: '2px solid ' + tokens.colorStrokeFocus2 },
  },
  estateGrid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(320px, 1fr))', gap: tokens.spacingHorizontalM },
  estateCard: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXS, padding: tokens.spacingHorizontalM, backgroundColor: tokens.colorNeutralBackground1, borderRadius: tokens.borderRadiusMedium, boxShadow: tokens.shadow4 },
  badges: { display: 'flex', flexWrap: 'wrap', gap: '4px', alignItems: 'center' },
  incidentList: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXS },
  list: { margin: '0', paddingLeft: tokens.spacingHorizontalL, display: 'flex', flexDirection: 'column', gap: '2px' },
});

// ---------------------------------------------------------------------------------------------
// Sub-components.

function typeBarStyle(impactType: string | null): React.CSSProperties {
  const risk = tokens.colorPaletteRedForeground1;
  const opp = tokens.colorPaletteTealBorderActive;
  if (impactType === 'risk') return { borderLeft: '4px solid ' + risk };
  if (impactType === 'opportunity') return { borderLeft: '4px solid ' + opp };
  if (impactType === 'risk_and_opportunity') {
    return { borderLeft: '4px solid transparent', borderImage: 'linear-gradient(to bottom, ' + risk + ' 50%, ' + opp + ' 50%) 1' };
  }
  return { borderLeft: '4px solid ' + tokens.colorNeutralStroke1 };
}

function ItemChip(props: { item: Item; onOpen: (id: string) => void }) {
  const styles = useStyles();
  const { item, onOpen } = props;
  const typeLabel = item.impactType ? IMPACT_TYPE_LABELS[item.impactType] : 'Not rated';
  const label = item.ref + ': ' + item.title + '. ' + typeLabel + (item.actionRequired ? '. Action required' : '') + '. Opens the signal.';
  return (
    <button type="button" className={styles.itemButton} style={typeBarStyle(item.impactType)} title={item.title} aria-label={label} onClick={() => onOpen(item.id)}>
      <span>{cut(item.title, 60)}</span>
      <span className={styles.itemMeta}>
        <span>{item.ref}</span>
        <span>· {typeLabel}</span>
        {item.actionRequired && (
          <span className={styles.actionMark}>
            <WarningRegular aria-hidden="true" /> Action
          </span>
        )}
      </span>
    </button>
  );
}

function ItemList(props: { cellKey: string; items: Item[]; expanded: Record<string, boolean>; onToggle: (key: string) => void; onOpen: (id: string) => void }) {
  const { cellKey, items, expanded, onToggle, onOpen } = props;
  const open = !!expanded[cellKey];
  const shown = open ? items : items.slice(0, CELL_LIMIT);
  const hidden = items.length - shown.length;
  return (
    <>
      {shown.map((item) => (
        <ItemChip key={item.id} item={item} onOpen={onOpen} />
      ))}
      {items.length > CELL_LIMIT && (
        <Button size="small" appearance="subtle" onClick={() => onToggle(cellKey)}>
          {open ? 'Show fewer' : 'Show ' + hidden + ' more'}
        </Button>
      )}
    </>
  );
}

function ImpactBadge(props: { impact: string; prefix?: string }) {
  return (
    <Badge appearance="tint" color={impactBadgeColour(props.impact)}>
      {(props.prefix ? props.prefix + ': ' : '') + (IMPACT_LABELS[props.impact] || props.impact)}
    </Badge>
  );
}

type TimelinePoint = { id: string; title: string; ref: string; row: string; day: number; action: boolean; impact: string };
type TimelineCell = { row: string; bin: number };

const TIMELINE_PRESETS: Array<{ key: TimelinePreset; label: string }> = [
  { key: 'next90', label: 'Next 90 days' },
  { key: 'next12m', label: 'Next 12 months' },
  { key: 'past90', label: 'Past 90 days' },
];
const MONTH_SHORT = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const MONTH_LONG = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

function binLabel(ms: number, g: TimelineGranularity): string {
  const d = new Date(ms);
  return g === 'month' ? MONTH_SHORT[d.getUTCMonth()] + ' ' + String(d.getUTCFullYear()).slice(2) : d.getUTCDate() + ' ' + MONTH_SHORT[d.getUTCMonth()];
}

function binLongLabel(ms: number, g: TimelineGranularity): string {
  const d = new Date(ms);
  return g === 'month' ? MONTH_LONG[d.getUTCMonth()] + ' ' + d.getUTCFullYear() : 'week of ' + d.getUTCDate() + ' ' + MONTH_LONG[d.getUTCMonth()] + ' ' + d.getUTCFullYear();
}

function rowPillStyle(row: string, action: boolean, selected: boolean): React.CSSProperties {
  const bg: Record<string, string> = {
    retiring: tokens.colorPaletteBerryBackground2,
    imminent: tokens.colorPaletteDarkOrangeBackground2,
    future: tokens.colorPaletteBlueBackground2,
    shipped: tokens.colorPaletteGreenBackground2,
  };
  const edge = action ? tokens.colorPaletteRedBorder2 : tokens.colorNeutralStroke1;
  return {
    backgroundColor: bg[row] || tokens.colorNeutralBackground3,
    borderTopColor: edge, borderRightColor: edge, borderBottomColor: edge, borderLeftColor: edge,
    borderTopWidth: action ? '2px' : '1px', borderRightWidth: action ? '2px' : '1px', borderBottomWidth: action ? '2px' : '1px', borderLeftWidth: action ? '2px' : '1px',
    outline: selected ? '2px solid ' + tokens.colorBrandStroke1 : 'none',
    outlineOffset: '2px',
  };
}

function TimelineGrid(props: {
  points: TimelinePoint[];
  bins: number[];
  granularity: TimelineGranularity;
  rows: Array<{ key: string; label: string }>;
  todayMs: number;
  selected: TimelineCell | null;
  onSelect: (cell: TimelineCell | null) => void;
}) {
  const styles = useStyles();
  const { points, bins, granularity, rows, todayMs, selected, onSelect } = props;
  const cells = React.useMemo(() => {
    const map: Record<string, TimelinePoint[]> = {};
    points.forEach((p) => {
      const k = p.row + '|' + getTimelineBin(p.day, granularity);
      (map[k] = map[k] || []).push(p);
    });
    return map;
  }, [points, granularity]);
  const todayBin = getTimelineBin(todayMs, granularity);
  return (
    <div className={styles.tlScroll}>
      <table className={styles.tlTable}>
        <caption className={styles.srOnly}>Items by timeline row and {granularity === 'month' ? 'month' : 'week'}. Select a count to list its items.</caption>
        <thead>
          <tr>
            <th scope="col" className={styles.tlRowHead}><span className={styles.srOnly}>Row</span></th>
            {bins.map((b) => (
              <th key={b} scope="col" className={b === todayBin ? styles.tlHeadNow : styles.tlHead}>
                {binLabel(b, granularity)}
                {b === todayBin && <span className={styles.tlNowTag}>{granularity === 'month' ? 'This month' : 'This week'}</span>}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.key}>
              <th scope="row" className={styles.tlRowHead}>{r.label}</th>
              {bins.map((b) => {
                const list = cells[r.key + '|' + b] || [];
                const action = list.filter((p) => p.action).length;
                const isSel = !!selected && selected.row === r.key && selected.bin === b;
                return (
                  <td key={b} className={b === todayBin ? styles.tlCellNow : styles.tlCell}>
                    {list.length > 0 && (
                      <button
                        type="button"
                        className={styles.tlPill}
                        style={rowPillStyle(r.key, action > 0, isSel)}
                        aria-pressed={isSel}
                        aria-label={r.label + ', ' + binLongLabel(b, granularity) + ': ' + list.length + (list.length === 1 ? ' item' : ' items') + (action ? ', ' + action + ' need action' : '')}
                        title={list.slice(0, 5).map((p) => p.ref + ': ' + p.title).join('\n') + (list.length > 5 ? '\n\u2026 and ' + (list.length - 5) + ' more' : '')}
                        onClick={() => onSelect(isSel ? null : { row: r.key, bin: b })}
                      >
                        <span className={styles.tlCount}>{list.length}</span>
                        {action > 0 && <span className={styles.tlAction}>{action + ' action'}</span>}
                      </button>
                    )}
                  </td>
                );
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

// ---------------------------------------------------------------------------------------------
// The page.

// The priority matrix as counts, in the style of the timeline grid (Simon, 2026-11-24): rows are impact, columns are
// time to land, and each pill is the number of items; a red outline and "action" mean some need action.
type MatrixCell = { row: string; col: string };
const MATRIX_PILL_BG: Record<string, string> = {
  high: tokens.colorPaletteRedBackground1,
  medium: tokens.colorPaletteMarigoldBackground2,
  low: tokens.colorPaletteLightGreenBackground2,
  none: tokens.colorNeutralBackground3,
  unrated: tokens.colorNeutralBackground2,
};
function MatrixGrid(props: { cells: Record<string, Item[]>; selected: MatrixCell | null; onSelect: (cell: MatrixCell | null) => void }) {
  const styles = useStyles();
  const { cells, selected, onSelect } = props;
  return (
    <div className={styles.tlScroll}>
      <table className={styles.tlTable}>
        <caption className={styles.srOnly}>Items by impact and time to land. Select a count to list its items.</caption>
        <thead>
          <tr>
            <th scope="col" className={styles.mxRowHead}><span className={styles.srOnly}>Impact</span></th>
            {BUCKETS.map((b) => <th key={b.key} scope="col" className={styles.tlHead}>{b.label}</th>)}
          </tr>
        </thead>
        <tbody>
          {MATRIX_ROWS.map((r) => (
            <tr key={r.key}>
              <th scope="row" className={styles.mxRowHead}>{r.label}</th>
              {BUCKETS.map((b) => {
                const list = cells[r.key + '|' + b.key] || [];
                const action = list.filter((i) => i.actionRequired).length;
                const isSel = !!selected && selected.row === r.key && selected.col === b.key;
                const edge = action > 0 ? tokens.colorPaletteRedBorder2 : tokens.colorNeutralStroke1;
                const width = action > 0 ? '2px' : '1px';
                return (
                  <td key={b.key} className={styles.tlCell}>
                    {list.length > 0 && (
                      <button
                        type="button"
                        className={styles.tlPill}
                        style={{
                          backgroundColor: MATRIX_PILL_BG[r.key] || tokens.colorNeutralBackground3,
                          borderTopColor: edge, borderRightColor: edge, borderBottomColor: edge, borderLeftColor: edge,
                          borderTopWidth: width, borderRightWidth: width, borderBottomWidth: width, borderLeftWidth: width,
                          outline: isSel ? '2px solid ' + tokens.colorBrandStroke1 : 'none', outlineOffset: '2px',
                        }}
                        aria-pressed={isSel}
                        aria-label={r.label + ' impact, ' + b.label + ': ' + list.length + (list.length === 1 ? ' item' : ' items') + (action ? ', ' + action + ' need action' : '')}
                        title={list.slice(0, 5).map((i) => i.ref + ': ' + i.title).join('\n') + (list.length > 5 ? '\n… and ' + (list.length - 5) + ' more' : '')}
                        onClick={() => onSelect(isSel ? null : { row: r.key, col: b.key })}
                      >
                        <span className={styles.tlCount}>{list.length}</span>
                        {action > 0 && <span className={styles.tlAction}>{action + ' action'}</span>}
                      </button>
                    )}
                  </td>
                );
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

// A card whose body can be collapsed; the choice is remembered per viewer (browser storage, best effort).
// v3: the default changed (Simon, 2026-11-24), so earlier saved choices are ignored once.
const SECTIONS_KEY = 'changeRadar.radar.collapsedSections.v3';
const SECTION_IDS = ['matrix', 'timeline', 'solutions', 'patterns', 'imminent', 'estate', 'regulatory'];
// By default the two overview visuals are open and every detailed section is collapsed, so a viewer sees where to go next.
const DEFAULT_COLLAPSED: Record<string, boolean> = { matrix: false, timeline: false, solutions: true, patterns: true, imminent: true, estate: true, regulatory: true };
function readCollapsed(): Record<string, boolean> {
  try {
    const raw = window.localStorage.getItem(SECTIONS_KEY);
    const parsed = raw ? JSON.parse(raw) : null;
    return parsed && typeof parsed === 'object' ? { ...DEFAULT_COLLAPSED, ...(parsed as Record<string, boolean>) } : { ...DEFAULT_COLLAPSED };
  } catch (_e) {
    return { ...DEFAULT_COLLAPSED };
  }
}
function writeCollapsed(value: Record<string, boolean>) {
  try { window.localStorage.setItem(SECTIONS_KEY, JSON.stringify(value)); } catch (_e) { /* storage unavailable: the choice lasts this visit only */ }
}

function Section(props: { id: string; title: string; summary?: string; collapsed: boolean; onToggle: () => void; actions?: React.ReactNode; children: React.ReactNode }) {
  const styles = useStyles();
  const titleId = props.id + '-title';
  const bodyId = props.id + '-body';
  return (
    <Card className={styles.card} aria-labelledby={titleId}>
      <div className={styles.sectionHead}>
        <h2 className={styles.sectionH2} id={titleId}>
          <button type="button" className={styles.sectionToggle} aria-expanded={!props.collapsed} aria-controls={props.collapsed ? undefined : bodyId} onClick={props.onToggle}>
            {props.collapsed ? <ChevronRightRegular aria-hidden="true" /> : <ChevronDownRegular aria-hidden="true" />}
            <Subtitle2 as="span">{props.title}</Subtitle2>
          </button>
        </h2>
        {props.collapsed ? (props.summary ? <Caption1 className={styles.muted}>{props.summary}</Caption1> : null) : props.actions}
      </div>
      {!props.collapsed && <div id={bodyId} className={styles.sectionBody}>{props.children}</div>}
    </Card>
  );
}

// ---------------------------------------------------------------------------------------------
// Outcome views (ADR 0031, release plan 0.5.0): the rail, Viewing as, the time control, the Overview radar and Home.
// The outcome pages themselves follow in step 3c; until then an outcome shows the sections below.

const OUTCOME_INFO: Record<OutcomeId, { name: string; short: string; question: string }> = {
  run: { name: 'Keep running and safe', short: 'Keep running', question: 'What will break or weaken what we run, and have we dealt with it?' },
  obl: { name: 'Stay within our obligations', short: 'Obligations', question: 'What changes our security, privacy or AI risk, or our obligations, and can we show we responded?' },
  val: { name: 'Capture value', short: 'Value', question: 'What opportunities are coming, and what might change our costs?' },
  cap: { name: 'Build the capabilities we need', short: 'Capability', question: 'What capabilities should we build, to benefit from what’s coming or to cope with it?' },
  ado: { name: 'Adoption and enablement', short: 'Adoption', question: 'Which new capabilities reach our people, and are they ready to use them?' },
  est: { name: 'Shape the estate', short: 'Estate', question: 'What in our estate is on a retirement path, or about to break?' },
};
const PERSONA_NAMES: Record<string, string> = { admin: 'Platform Admin', coe: 'CoE Lead', gov: 'Governance and compliance', arch: 'Architect', spon: 'Business sponsor', fin: 'FinOps' };
const TIME_RANGES: Array<{ key: string; label: string }> = [{ key: 'now', label: 'Now' }, { key: '90', label: '90 days' }, { key: '12', label: '12 months' }];
const PERSONA_STORE = 'crdr.radarHome.persona';
const EXPOSURE_NEW = 169890000;

function readPersona(): string {
  try { const v = window.localStorage.getItem(PERSONA_STORE); return v && PERSONAS[v] ? v : 'admin'; } catch (_e) { return 'admin'; }
}
function writePersona(value: string) {
  try { window.localStorage.setItem(PERSONA_STORE, value); } catch (_e) { /* storage unavailable: the choice lasts this visit only */ }
}

type OutcomeItem = OutcomeSignal & {
  id: string;
  title: string;
  item: Item;
  outcomes: OutcomeId[];
  sector: OutcomeId | null;
  force: 'push' | 'pull';
  openExposures: number;
  newExposures: number;
  exposures: TriageExposure[];
  reviewExposures: ReviewExposure[]; // the open exposures in the estate shown, for the review dialog (ADR 0033)
  sameAs: string[]; // ADR 0029 M2: the same document from another source, as a line to show
  touches: TouchedAsset[]; // ADR 0040: the assets behind its open exposures, and where each is
};
// One row of "What it touches": an asset behind an open exposure. counted is false for something that has gone.
type TouchedAsset = { id: string; name: string; kind: string; environment: string; where: string; counted: boolean };
const KIND_LABELS: Record<string, string> = {
  'microsoft.powerapps/canvasapps': 'Canvas app', 'microsoft.powerapps/modeldrivenapps': 'Model-driven app', 'microsoft.powerautomate/cloudflows': 'Cloud flow',
  'microsoft.powerautomate/agentflows': 'Agent flow', 'microsoft.copilotstudio/agents': 'Agent', 'microsoft.aibuilder/prompts': 'AI prompt',
};
const ASSET_SOURCE_CODES: Record<number, string> = { 169890000: 'live', 169890001: 'fixture', 169890002: 'synthetic' };
type OutcomeModel = {
  items: OutcomeItem[];
  map: CapabilityRow[];
  problems: Array<{ key: string; problem: string }>;
  targets: { days: number; critical: number };
  triage: ReturnType<typeof getTriageStatus>;
  hasRules: boolean;
};

// Keep running's "Needs you": incidents, then action items, then changes with exposures to review (whatever their date),
// by rating and date.
const RATING_RANK: Record<string, number> = { critical: 0, high: 1, medium: 2, low: 3, none: 4, unrated: 5 };
function outcomeNeeds(m: OutcomeModel, range: string, todayMs: number): OutcomeItem[] {
  const day = (s: OutcomeItem) => toUtcDayMs(s.keyDate) || 0;
  return m.items.filter((s) => s.newExposures > 0 || (inOutcomeWindow(s, range, todayMs, true) && (isIncidentSignal(s) || !!s.actionRequired)))
    .sort((a, b) => Number(isIncidentSignal(b)) - Number(isIncidentSignal(a)) || Number(!!b.actionRequired) - Number(!!a.actionRequired)
      || Number(b.newExposures > 0) - Number(a.newExposures > 0) || (RATING_RANK[a.item.impact.impact] ?? 9) - (RATING_RANK[b.item.impact.impact] ?? 9) || day(a) - day(b));
}
function outcomeNumbers(o: OutcomeId, m: OutcomeModel, range: string, todayMs: number): { nums: Array<[number, string]>; top: OutcomeItem[] } {
  const inRange = m.items.filter((s) => s.outcomes.indexOf(o) >= 0 && inOutcomeWindow(s, range, todayMs));
  const soon = (a: OutcomeItem, b: OutcomeItem) => (toUtcDayMs(getSignalPlacementDate(a, todayMs)) || 0) - (toUtcDayMs(getSignalPlacementDate(b, todayMs)) || 0);
  if (o === 'run') {
    const kr = getKeepRunningItems(m.items, todayMs);
    const needs = outcomeNeeds(m, range, todayMs);
    return { nums: [[m.triage.toReview, 'to review'], [kr.actionDue.length, 'action in 14 days'], [kr.incidents.length, 'incidents']], top: needs.slice(0, 3) };
  }
  if (o === 'obl') {
    const reg = inRange.filter((s) => s.nature === 'regulatory');
    return { nums: [[inRange.length - reg.length, 'risk posture changes'], [reg.length, 'regulatory, for awareness']], top: inRange.filter((s) => s.nature !== 'regulatory').sort(soon).slice(0, 3) };
  }
  if (o === 'val') {
    const opp = inRange.filter((s) => s.nature === 'new_capability'), cost = inRange.filter((s) => s.nature === 'licensing' || s.theme === 'Copilot Credits and consumption');
    return { nums: [[opp.length, 'opportunities'], [cost.length, 'cost changes']], top: opp.sort(soon).slice(0, 3) };
  }
  if (o === 'cap') {
    const needs: Record<string, number> = {};
    inRange.forEach((s) => getCapabilityNeeds(s, m.map).forEach((c) => { needs[c] = (needs[c] || 0) + 1; }));
    return { nums: [[Object.keys(needs).length, 'capability needs'], [inRange.length, 'changes behind them']], top: inRange.sort(soon).slice(0, 3) };
  }
  if (o === 'ado') {
    return { nums: [[inRange.length, 'reaching people'], [inRange.filter((s) => getAudienceGroup(s) === 'End users').length, 'for end users']], top: inRange.sort(soon).slice(0, 3) };
  }
  const debt = m.items.filter((s) => s.outcomes.indexOf('est') >= 0 && s.openExposures > 0);
  return { nums: [[debt.reduce((a, s) => a + s.openExposures, 0), 'exposures on a retirement path'], [inRange.length, 'breaking or retiring']], top: inRange.sort(soon).slice(0, 3) };
}

const useOutcomeStyles = makeStyles({
  shell: { display: 'grid', gridTemplateColumns: 'minmax(0, 210px) minmax(0, 1fr)', gap: tokens.spacingHorizontalL, alignItems: 'start', '@media (max-width: 760px)': { gridTemplateColumns: 'minmax(0, 1fr)' } },
  rail: { display: 'flex', flexDirection: 'column', gap: '2px', paddingTop: tokens.spacingVerticalS, paddingBottom: tokens.spacingVerticalS, backgroundColor: tokens.colorNeutralBackground1, borderRadius: tokens.borderRadiusMedium, boxShadow: tokens.shadow2 },
  railHead: { paddingTop: tokens.spacingVerticalS, paddingLeft: tokens.spacingHorizontalM, paddingRight: tokens.spacingHorizontalM, fontSize: tokens.fontSizeBase100, letterSpacing: '0.06em', textTransform: 'uppercase', color: tokens.colorNeutralForeground3 },
  railItem: {
    display: 'flex', flexDirection: 'column', alignItems: 'flex-start', gap: '1px', textAlign: 'left', cursor: 'pointer',
    paddingTop: tokens.spacingVerticalS, paddingBottom: tokens.spacingVerticalS, paddingLeft: tokens.spacingHorizontalM, paddingRight: tokens.spacingHorizontalM,
    borderTopWidth: '0', borderRightWidth: '0', borderBottomWidth: '0', borderLeftWidth: '3px', borderLeftStyle: 'solid', borderLeftColor: 'transparent',
    backgroundColor: 'transparent', color: tokens.colorNeutralForeground1, fontFamily: tokens.fontFamilyBase, fontSize: tokens.fontSizeBase300,
    ':hover': { backgroundColor: tokens.colorNeutralBackground1Hover },
    ':focus-visible': { outlineWidth: '2px', outlineStyle: 'solid', outlineColor: tokens.colorStrokeFocus2 },
  },
  railItemOn: { backgroundColor: tokens.colorBrandBackground2, borderLeftColor: tokens.colorBrandStroke1 },
  railName: { fontWeight: tokens.fontWeightSemibold },
  railRole: { fontSize: tokens.fontSizeBase100, color: tokens.colorNeutralForeground3 },
  railLead: { fontSize: tokens.fontSizeBase100, color: tokens.colorBrandForeground1, fontWeight: tokens.fontWeightSemibold },
  main: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalL, minWidth: '0' },
  topBar: { display: 'flex', flexWrap: 'wrap', alignItems: 'flex-end', gap: tokens.spacingHorizontalL },
  field: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXXS },
  head: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXS },
  question: { color: tokens.colorNeutralForeground2, maxWidth: '80ch' },
  chips: { display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalXS, alignItems: 'center', color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase200 },
  overview: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(360px, 1fr))', gap: tokens.spacingHorizontalL, alignItems: 'start' },
  radarSvg: { width: '100%', maxWidth: '640px', height: 'auto', display: 'block', marginLeft: 'auto', marginRight: 'auto' },
  legend: { display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalM, color: tokens.colorNeutralForeground2, fontSize: tokens.fontSizeBase200, alignItems: 'center' },
  swatch: { display: 'inline-block', width: '10px', height: '10px', borderRadius: '50%', marginRight: tokens.spacingHorizontalXS },
  steps: { margin: '0', paddingLeft: tokens.spacingHorizontalL, display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalS },
  num: { textAlign: 'right', fontVariantNumeric: 'tabular-nums' },
  home: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(300px, 1fr))', gap: tokens.spacingHorizontalM },
  card: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalS },
  cardLead: { borderTopWidth: '3px', borderTopStyle: 'solid', borderTopColor: tokens.colorBrandStroke1 },
  nums: { display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalXL },
  numBlock: { display: 'flex', flexDirection: 'column' },
  big: { fontSize: tokens.fontSizeHero700, lineHeight: tokens.lineHeightHero700, fontWeight: tokens.fontWeightSemibold, fontVariantNumeric: 'tabular-nums' },
  topLink: { display: 'inline', textAlign: 'left' },
  top: { margin: '0', paddingLeft: tokens.spacingHorizontalL, display: 'flex', flexDirection: 'column', gap: '2px', color: tokens.colorNeutralForeground2, fontSize: tokens.fontSizeBase200 },
});

function OutcomeRail(props: { persona: string; view: string; onView: (v: string) => void }) {
  const o = useOutcomeStyles();
  const d = getPersonaDefaults(props.persona);
  const item = (key: string, name: string, roleText: string, lead: boolean) => (
    <button key={key} type="button" className={o.railItem + (props.view === key ? ' ' + o.railItemOn : '')} aria-current={props.view === key ? 'page' : undefined} onClick={() => props.onView(key)}>
      <span className={o.railName}>{name}</span>
      {roleText && <span className={lead ? o.railLead : o.railRole}>{roleText}</span>}
    </button>
  );
  return (
    <nav aria-label="Outcomes" className={o.rail}>
      {item('overview', 'Overview', 'the whole picture', false)}
      {item('home', 'Home', 'for ' + PERSONA_NAMES[props.persona], false)}
      <span className={o.railHead}>Outcomes, ordered for {PERSONA_NAMES[props.persona]}</span>
      {d.rail.map((id) => {
        const lead = d.lead.indexOf(id) >= 0, part = d.part.indexOf(id) >= 0;
        return item(id, OUTCOME_INFO[id].short, lead ? 'you lead' : part ? 'you take part' : '', lead);
      })}
    </nav>
  );
}

function OutcomeHead(props: { id: OutcomeId }) {
  const o = useOutcomeStyles();
  const leads = Object.keys(PERSONAS).filter((p) => PERSONAS[p].lead.indexOf(props.id) >= 0);
  const parts = Object.keys(PERSONAS).filter((p) => PERSONAS[p].part.indexOf(props.id) >= 0);
  return (
    <div className={o.head}>
      <Title2 as="h2">{OUTCOME_INFO[props.id].name}</Title2>
      <Text className={o.question}>{OUTCOME_INFO[props.id].question}</Text>
      <div className={o.chips}>
        <span>Led by</span>
        {leads.map((p) => <Badge key={p} appearance="tint" color="brand">{PERSONA_NAMES[p]}</Badge>)}
        {parts.length > 0 && <span>with</span>}
        {parts.map((p) => <Badge key={p} appearance="outline" color="informative">{PERSONA_NAMES[p]}</Badge>)}
      </div>
    </div>
  );
}

const RADAR_SECTORS: OutcomeId[] = ['run', 'obl', 'est', 'cap', 'ado', 'val'];
function OverviewView(props: { model: OutcomeModel; persona: string; todayMs: number; onView: (v: string) => void; onOpen: (id: string) => void }) {
  const o = useOutcomeStyles();
  const d = getPersonaDefaults(props.persona);
  const role = (id: OutcomeId) => (d.lead.indexOf(id) >= 0 ? 'lead' : d.part.indexOf(id) >= 0 ? 'part' : '');
  const all = props.model.items.filter((s) => inOutcomeWindow(s, '12', props.todayMs));
  const buckets: Record<string, OutcomeItem[]> = {};
  RADAR_SECTORS.forEach((id) => { buckets[id] = []; });
  all.forEach((s) => { if (s.sector) buckets[s.sector].push(s); });
  const R = [0, 70, 135, 195], cx = 320, cy = 240;
  const ringOf = (n: number) => (n <= 14 ? 0 : n <= 90 ? 1 : 2);
  const rad = (n: number) => { const r = ringOf(n), lo = [0, 14, 90][r], hi = [14, 90, 365][r]; return R[r] + 14 + (R[r + 1] - R[r] - 22) * Math.min(1, (n - lo) / (hi - lo)); };
  const pt = (a: number, r: number): [number, number] => [cx + r * Math.cos(a), cy + r * Math.sin(a)];
  const angA = (i: number) => -Math.PI / 2 + (i * Math.PI) / 3;
  const hash = (s: string) => { let x = 0; for (let k = 0; k < s.length; k++) x = (x * 31 + s.charCodeAt(k)) % 9973; return x / 9973; };
  const days = (s: OutcomeItem) => Math.max(0, Math.round(((toUtcDayMs(getSignalPlacementDate(s, props.todayMs)) || props.todayMs) - props.todayMs) / DAY_MS));
  const colour = (f: 'push' | 'pull') => (f === 'push' ? tokens.colorPaletteDarkOrangeBorderActive : tokens.colorPaletteBlueBorderActive);
  const rows = RADAR_SECTORS.map((id) => {
    const its = buckets[id], push = its.filter((s) => s.force === 'push').length;
    return { id, push, pull: its.length - push, now: its.filter((s) => days(s) <= 14).length, any: all.filter((s) => s.outcomes.indexOf(id) >= 0).length };
  });
  return (
    <>
      <div className={o.head}>
        <Title2 as="h2">Overview: the forces on your platform</Title2>
        <Text className={o.question}>
          Everything keyed in the next 12 months, by the outcome it affects and how soon. The nearer the centre, the sooner. Orange pushes on you (a risk or a must-do); blue pulls you forward (an opportunity). Each change sits in one sector: the first outcome its rules match, in the order Estate, Keep running, Obligations, Capability, Adoption, Value.
        </Text>
      </div>
      <div className={o.overview}>
        <Card>
          <svg className={o.radarSvg} viewBox="0 0 640 480" role="img" aria-label={'Forcefield radar: six outcomes as sectors, time as rings from now at the centre to 12 months at the edge, ' + all.length + ' changes. The table beside it gives the same numbers.'}>
            {RADAR_SECTORS.map((id, i) => {
              const [x0, y0] = pt(angA(i), R[3]), [x1, y1] = pt(angA(i + 1), R[3]), r = role(id);
              return (
                <path key={'s' + id} d={'M' + cx + ',' + cy + ' L' + x0 + ',' + y0 + ' A' + R[3] + ',' + R[3] + ' 0 0 1 ' + x1 + ',' + y1 + ' Z'}
                  fill={r === 'lead' ? tokens.colorBrandBackground2 : r === 'part' ? tokens.colorNeutralBackground3 : tokens.colorNeutralBackground1}
                  stroke={tokens.colorNeutralStroke2} strokeWidth={1} style={{ cursor: 'pointer' }} tabIndex={0} role="button"
                  aria-label={'Open ' + OUTCOME_INFO[id].name}
                  onClick={() => props.onView(id)}
                  onKeyDown={(e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); props.onView(id); } }} />
              );
            })}
            {[1, 2, 3].map((k) => <circle key={'r' + k} cx={cx} cy={cy} r={R[k]} fill="none" stroke={tokens.colorNeutralStroke2} strokeDasharray="3 4" />)}
            {[['now', R[1]], ['90 days', R[2]], ['12 months', R[3]]].map(([l, r]) => (
              <text key={'l' + l} x={cx + 4} y={cy - (r as number) + 12} fontSize={10.5} fill={tokens.colorNeutralForeground3} style={{ pointerEvents: 'none' }}>{l}</text>
            ))}
            {RADAR_SECTORS.map((id, i) => buckets[id].map((s) => {
              const [x, y] = pt(angA(i) + (Math.PI / 3) * (0.12 + 0.76 * hash(s.id)), rad(days(s)));
              const big = !!s.actionRequired || isIncidentSignal(s) || s.newExposures > 0;
              return (
                <circle key={'d' + s.id} cx={x.toFixed(1)} cy={y.toFixed(1)} r={big ? 6 : 4.5} fill={colour(s.force)} stroke={tokens.colorNeutralBackground1} strokeWidth={1.5}
                  style={{ cursor: 'pointer' }} onClick={() => props.onOpen(s.id)}>
                  <title>{s.title + ' · ' + formatDisplayDate(getSignalPlacementDate(s, props.todayMs))}</title>
                </circle>
              );
            }))}
            {RADAR_SECTORS.map((id, i) => {
              const [lx, ly] = pt(angA(i) + Math.PI / 6, R[3] + 26), anchor = Math.abs(lx - cx) < 20 ? 'middle' : lx > cx ? 'start' : 'end';
              const push = buckets[id].filter((s) => s.force === 'push').length;
              return (
                <g key={'t' + id} style={{ pointerEvents: 'none' }}>
                  <text x={lx} y={ly} textAnchor={anchor} fontSize={13} fontWeight={role(id) ? 600 : 400} fill={role(id) ? tokens.colorNeutralForeground1 : tokens.colorNeutralForeground3}>{OUTCOME_INFO[id].short + (role(id) === 'lead' ? ' ★' : '')}</text>
                  <text x={lx} y={ly + 14} textAnchor={anchor} fontSize={12} fill={tokens.colorNeutralForeground2}>{buckets[id].length + ' · ' + push + ' push'}</text>
                </g>
              );
            })}
            <circle cx={cx} cy={cy} r={4} fill={tokens.colorNeutralForeground1} />
          </svg>
          <div className={o.legend}>
            <span><span className={o.swatch} style={{ backgroundColor: colour('push') }} />Push: a risk or a must-do</span>
            <span><span className={o.swatch} style={{ backgroundColor: colour('pull') }} />Pull: an opportunity</span>
            <span><span className={o.swatch} style={{ backgroundColor: tokens.colorBrandBackground2, borderRadius: '2px' }} />Outcomes you lead ★</span>
            <span>Larger dot: needs action or review. Select a sector to open it, or a dot to open the change.</span>
          </div>
        </Card>
        <div className={o.main}>
          <Card>
            <Subtitle2 as="h3">How this works</Subtitle2>
            <ol className={o.steps}>
              <li><Text><strong>Choose who you are.</strong> Viewing as, above, sets your persona: you're viewing as <strong>{PERSONA_NAMES[props.persona]}</strong>.</Text></li>
              <li><Text><strong>Your outcomes come first.</strong> The outcomes on the left are ordered for you: the ones you lead, then those you take part in. Every outcome stays open to everyone.</Text></li>
              <li><Text><strong>Pick a time range.</strong> Now, 90 days or 12 months. <strong>Home</strong> brings your outcomes together on one page.</Text></li>
            </ol>
          </Card>
          <Card>
            <Subtitle2 as="h3">{'By outcome, 12 months: ' + all.length + ' changes'}</Subtitle2>
            <Table size="small" aria-label="The radar in numbers">
              <TableHeader>
                <TableRow>
                  <TableHeaderCell>Outcome</TableHeaderCell>
                  <TableHeaderCell>Your role</TableHeaderCell>
                  <TableHeaderCell className={o.num}>Push</TableHeaderCell>
                  <TableHeaderCell className={o.num}>Pull</TableHeaderCell>
                  <TableHeaderCell className={o.num}>In 14 days</TableHeaderCell>
                  <TableHeaderCell className={o.num}>In it at all</TableHeaderCell>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((r) => (
                  <TableRow key={r.id}>
                    <TableCell><Link as="button" onClick={() => props.onView(r.id)}>{OUTCOME_INFO[r.id].name}</Link></TableCell>
                    <TableCell>{role(r.id) === 'lead' ? <Badge appearance="tint" color="brand">lead</Badge> : role(r.id) === 'part' ? <Badge appearance="outline" color="informative">take part</Badge> : null}</TableCell>
                    <TableCell className={o.num}>{r.push}</TableCell>
                    <TableCell className={o.num}>{r.pull}</TableCell>
                    <TableCell className={o.num}>{r.now}</TableCell>
                    <TableCell className={o.num}>{r.any}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
            <Caption1>"In it at all" counts every change an outcome's rules match, so a change can count in several.</Caption1>
          </Card>
          <div><Button appearance="primary" onClick={() => props.onView(d.lands)}>{d.lands === 'home' ? 'Go to your Home' : 'Go to ' + OUTCOME_INFO[d.lands as OutcomeId].short}</Button></div>
        </div>
      </div>
    </>
  );
}

function HomeView(props: { model: OutcomeModel; persona: string; range: string; todayMs: number; onView: (v: string) => void; onOpen: (id: string) => void }) {
  const o = useOutcomeStyles();
  const d = getPersonaDefaults(props.persona);
  const label = (TIME_RANGES.filter((t) => t.key === props.range)[0] || TIME_RANGES[0]).label.toLowerCase();
  return (
    <>
      <div className={o.head}>
        <Title2 as="h2">{'Home: ' + PERSONA_NAMES[props.persona]}</Title2>
        <Text className={o.question}>{'Your outcomes, ' + label + '. The ones you lead first.'}</Text>
      </div>
      <div className={o.home}>
        {d.lead.concat(d.part).map((id) => {
          const lead = d.lead.indexOf(id) >= 0, v = outcomeNumbers(id, props.model, props.range, props.todayMs);
          return (
            <Card key={id} className={o.card + (lead ? ' ' + o.cardLead : '')}>
              <Subtitle2 as="h3">{OUTCOME_INFO[id].name} <Caption1>{lead ? 'you lead' : 'you take part'}</Caption1></Subtitle2>
              <div className={o.nums}>
                {v.nums.map(([n, l]) => <div key={l} className={o.numBlock}><span className={o.big}>{n}</span><Caption1>{l}</Caption1></div>)}
              </div>
              {v.top.length ? (
                <ul className={o.top}>{v.top.map((s) => <li key={s.id}><Link as="button" className={o.topLink} onClick={() => props.onOpen(s.id)}>{cut(s.title, 90)}</Link></li>)}</ul>
              ) : (
                <Caption1>{'Nothing in ' + label + '. Try a longer range.'}</Caption1>
              )}
              <div><Button size="small" onClick={() => props.onView(id)}>{'Open ' + OUTCOME_INFO[id].short}</Button></div>
            </Card>
          );
        })}
      </div>
      <PatternsSection model={props.model} range={props.range} todayMs={props.todayMs} onOpen={props.onOpen} />
      <Caption1>Other outcomes are one click away on the left. Nothing is hidden by persona; it only sets the order and the defaults.</Caption1>
    </>
  );
}

// Patterns across the items (ADR 0012), on Home: the seed themes with their counts in the range; select one to list it.
function PatternsSection(props: { model: OutcomeModel; range: string; todayMs: number; onOpen: (id: string) => void }) {
  const [theme, setTheme] = React.useState<string | null>(null);
  const its = props.model.items.filter((s) => s.nature !== 'regulatory' && !isIncidentSignal(s) && inOutcomeWindow(s, props.range, props.todayMs));
  const groups = THEMES.filter((th) => th !== 'Service incidents').map((th) => ({ th, items: its.filter((s) => themeKey(s.item) === th) }))
    .concat([{ th: NOT_THEMED, items: its.filter((s) => themeKey(s.item) === NOT_THEMED) }]);
  const label = (th: string) => (th === NOT_THEMED ? 'Not yet themed' : th);
  const shown = theme === null ? [] : (groups.filter((g) => g.th === theme)[0] || { items: [] as OutcomeItem[] }).items;
  return (
    <ViewSection title={'Patterns across the items (' + its.length + ')'} note={'Themes building up ' + rangeLabel(props.range) + '. Select a theme to list its changes.'}>
      <div role="group" aria-label="Themes" style={{ display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalS }}>
        {groups.map((g) => (
          <ToggleButton key={g.th} size="small" checked={theme === g.th} aria-pressed={theme === g.th} onClick={() => setTheme(theme === g.th ? null : g.th)}>{label(g.th) + ' (' + g.items.length + ')'}</ToggleButton>
        ))}
      </div>
      {theme !== null && (
        <OutcomeItemList items={shown} limit={8} todayMs={props.todayMs} solutionLabel={{}} onOpen={props.onOpen}
          empty={<EmptyState title={'Nothing in ' + label(theme) + ' ' + rangeLabel(props.range) + '.'}>Try a longer range.</EmptyState>} />
      )}
    </ViewSection>
  );
}

// Outcome views, step 3c: shared pieces (count tiles, item cards with a rating edge, empty states) and Keep running.

// One warm hue, light to dark (ADR 0029, Simon 2026-11-30): Low to Critical. Every edge also has a text label.
const RATING_EDGE: Record<string, string> = {
  critical: tokens.colorPaletteDarkRedBorderActive,
  high: tokens.colorPaletteDarkOrangeBorderActive,
  medium: tokens.colorPaletteDarkOrangeBorder2,
  low: tokens.colorPaletteDarkOrangeBorder1,
};
const RATING_LABEL: Record<string, string> = { critical: 'Critical', high: 'High', medium: 'Medium', low: 'Low', none: 'No impact', unrated: 'Not rated' };
const BASIS_LABEL: Record<string, string> = { estate: 'your estate', override: 'overridden', generic: 'generic' };

function dayCounter(keyDate: string | null | undefined, todayMs: number): { text: string; soon: boolean } {
  const d = toUtcDayMs(keyDate || null);
  if (d === null) return { text: 'no date', soon: false };
  const n = Math.round((d - todayMs) / DAY_MS);
  return { text: n === 0 ? 'today' : n === 1 ? 'in 1 day' : n > 1 ? 'in ' + n + ' days' : n === -1 ? '1 day ago' : -n + ' days ago', soon: n >= -1 && n <= 14 };
}

const useViewStyles = makeStyles({
  tiles: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(190px, 1fr))', gap: tokens.spacingHorizontalM },
  tile: { display: 'flex', flexDirection: 'column', gap: '2px', paddingTop: tokens.spacingVerticalM, paddingBottom: tokens.spacingVerticalM, paddingLeft: tokens.spacingHorizontalM, paddingRight: tokens.spacingHorizontalM, backgroundColor: tokens.colorNeutralBackground1, borderRadius: tokens.borderRadiusMedium, boxShadow: tokens.shadow2 },
  tileNum: { fontSize: tokens.fontSizeHero700, lineHeight: tokens.lineHeightHero700, fontWeight: tokens.fontWeightSemibold, fontVariantNumeric: 'tabular-nums' },
  tileLabel: { fontWeight: tokens.fontWeightSemibold },
  tileSub: { fontSize: tokens.fontSizeBase200, color: tokens.colorNeutralForeground3 },
  tileWarn: { fontSize: tokens.fontSizeBase200, color: tokens.colorPaletteRedForeground1, fontWeight: tokens.fontWeightSemibold },
  list: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalS },
  card: {
    display: 'grid', gridTemplateColumns: 'minmax(0, 110px) minmax(0, 1fr) minmax(0, 150px)', gap: tokens.spacingHorizontalM, alignItems: 'start',
    paddingTop: tokens.spacingVerticalS, paddingBottom: tokens.spacingVerticalS, paddingLeft: tokens.spacingHorizontalM, paddingRight: tokens.spacingHorizontalM,
    backgroundColor: tokens.colorNeutralBackground1, borderRadius: tokens.borderRadiusMedium, boxShadow: tokens.shadow2,
    borderLeftWidth: '4px', borderLeftStyle: 'solid', borderLeftColor: tokens.colorNeutralStroke1,
    '@media (max-width: 640px)': { gridTemplateColumns: 'minmax(0, 1fr)' },
  },
  when: { display: 'flex', flexDirection: 'column', fontSize: tokens.fontSizeBase200, fontVariantNumeric: 'tabular-nums' },
  soon: { color: tokens.colorPaletteRedForeground1, fontWeight: tokens.fontWeightSemibold },
  later: { fontWeight: tokens.fontWeightSemibold },
  body: { display: 'flex', flexDirection: 'column', gap: '2px', minWidth: '0' },
  title: { display: 'inline', textAlign: 'left', fontWeight: tokens.fontWeightSemibold },
  meta: { color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase200, overflowWrap: 'anywhere' },
  // A cell of "What it touches": a name with no spaces wraps inside its column and does not run into the next.
  touchCell: { minWidth: 0, overflowWrap: 'anywhere', wordBreak: 'break-word' },
  right: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXXS, alignItems: 'flex-start', fontSize: tokens.fontSizeBase200 },
  chips: { display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalXS },
  empty: { display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalXS, paddingTop: tokens.spacingVerticalM, paddingBottom: tokens.spacingVerticalM, paddingLeft: tokens.spacingHorizontalM, paddingRight: tokens.spacingHorizontalM, backgroundColor: tokens.colorNeutralBackground3, borderRadius: tokens.borderRadiusMedium },
  sectionHead: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: tokens.spacingHorizontalM },
});

function CountTiles(props: { tiles: Array<{ label: string; value: number | string; sub: string; warn?: boolean }> }) {
  const v = useViewStyles();
  return (
    <div className={v.tiles}>
      {props.tiles.map((t) => (
        <div key={t.label} role="group" aria-label={t.label} className={v.tile}>
          <span className={v.tileNum}>{t.value}</span>
          <span className={v.tileLabel}>{t.label}</span>
          <span className={t.warn ? v.tileWarn : v.tileSub}>{t.sub}</span>
        </div>
      ))}
    </div>
  );
}

// ---------------------------------------------------------------------------------------------
// Decisions (ADR 0033; ADR 0042 item 1): the decision log, the review dialog, and who a change is assigned to.
// The page writes the decision row first, then the current state (exposure status or the override), one pair at a time,
// so a failure part-way leaves at most one decision without its state: the dialog says so and offers a retry, and the
// install test reports any exposure whose newest decision disagrees with its status. Dataverse decides who may write
// (roles.json: User and Admin create decisions, no Change Radar role changes or deletes them); the roles read here only decide
// whether the buttons show, and a refused write is still explained.
// crdr_decision is read and written through a loosely typed view of the data API until RuntimeTypes.ts is regenerated:
// the page upload has to list crdr_decision among its data sources (--data-sources), or these calls are refused.

const DECISION_KIND_ORDER: DecisionKind[] = ['exposure_confirmed', 'exposure_dismissed', 'exposure_reopened', 'rating_overridden', 'override_removed', 'assigned'];
const DECISION_REASON_ORDER = ['not_in_use', 'sandbox_only', 'already_handled', 'owner_accepts_risk', 'rating_too_high', 'rating_too_low', 'other'];
const CHOICE_BASE = 169890000;
const EXPOSURE_STATUS_ORDER = ['new', 'confirmed', 'dismissed', 'unmatched', 'system'];
const SOURCE_NAMES: Record<number, string> = { 169890000: 'live', 169890001: 'fixture', 169890002: 'synthetic' };
const REVIEW_ROLES = ['Change Radar User', 'Change Radar Admin', 'System Administrator'];
const ROLE_ORDER = ['Change Radar Admin', 'Change Radar User', 'Change Radar Viewer', 'System Administrator'];

type DecisionRow = DecisionFact & { id: string; signalId: string | null; assessment: string | null; name: string; from: string; to: string; reason: string; note: string; by: string };
type SignedIn = { name: string; roles: string[]; rolesKnown: boolean; objectId: string };
type Person = { id: string; name: string; mail: string };
type LooseApi = {
  queryTable: (table: string, options: Record<string, unknown>) => Promise<DataTable<Record<string, unknown>>>;
  createRow: (table: string, row: Record<string, unknown>) => Promise<unknown>;
  updateRow: (table: string, id: string, row: Record<string, unknown>) => Promise<unknown>;
};
type XrmLike = {
  Utility?: { getGlobalContext?: () => { userSettings?: { userId?: string; userName?: string; roles?: unknown } } };
  WebApi?: {
    retrieveRecord?: (table: string, id: string, options?: string) => Promise<Record<string, unknown>>;
    retrieveMultipleRecords?: (table: string, options?: string, maxPageSize?: number) => Promise<{ entities: Array<Record<string, unknown>> }>;
  };
};
function getXrm(): XrmLike | undefined {
  return (window as unknown as { Xrm?: XrmLike }).Xrm;
}
function bareGuid(value: unknown): string {
  return String(value || '').replace(/[{}]/g, '').toLowerCase();
}
function isRefused(reason: unknown): boolean {
  const detail = (() => { try { return JSON.stringify(reason) + String(reason); } catch (_e) { return String(reason); } })().toLowerCase();
  return detail.indexOf('privilege') >= 0 || detail.indexOf('403') >= 0 || detail.indexOf('0x80040220') >= 0 || detail.indexOf('access') >= 0;
}

// Who is signed in, from the app's own context: the name and roles at once, the Entra object id (which assignments use)
// from the person's user record a moment later.
function readSignedIn(): SignedIn {
  try {
    const xrm = getXrm();
    const u = xrm && xrm.Utility && xrm.Utility.getGlobalContext ? xrm.Utility.getGlobalContext().userSettings : undefined;
    if (!u) return { name: '', roles: [], rolesKnown: false, objectId: '' };
    const raw = u.roles as { get?: () => unknown[] } | unknown[] | undefined;
    const list = raw && typeof (raw as { get?: unknown }).get === 'function' ? (raw as { get: () => unknown[] }).get() : Array.isArray(raw) ? raw : null;
    const roles = (list || []).map((r) => textOf((r as { name?: unknown }).name)).filter((n) => !!n);
    return { name: textOf(u.userName), roles, rolesKnown: list !== null, objectId: '' };
  } catch (_e) {
    return { name: '', roles: [], rolesKnown: false, objectId: '' };
  }
}
function roleLabel(me: SignedIn): string {
  const held = ROLE_ORDER.filter((r) => me.roles.indexOf(r) >= 0);
  return held.length ? held[0] : me.rolesKnown ? 'no Change Radar role' : '';
}
function mayReview(me: SignedIn): boolean {
  return !me.rolesKnown || REVIEW_ROLES.some((r) => me.roles.indexOf(r) >= 0);
}

async function loadDecisions(dataApi: GeneratedComponentProps['dataApi']): Promise<DecisionRow[]> {
  const api = dataApi as unknown as LooseApi;
  const first = await api.queryTable('crdr_decision', {
    select: ['crdr_decisionid', 'crdr_name', 'crdr_kind', 'crdr_source', 'createdon', '_createdby_value', '_crdr_signal_value', '_crdr_exposure_value', '_crdr_assessment_value',
      'crdr_fromvalue', 'crdr_tovalue', 'crdr_reason', 'crdr_note', 'crdr_assigneeid', 'crdr_assigneename', 'crdr_dueby'],
    orderBy: 'createdon desc',
    pageSize: 500,
  });
  const rows = (await readAllRows(first)) as Array<Record<string, unknown>>;
  return rows.map((r) => {
    const kind = Number(r.crdr_kind) - CHOICE_BASE, reason = r.crdr_reason == null ? -1 : Number(r.crdr_reason) - CHOICE_BASE;
    return {
      id: bareGuid(r.crdr_decisionid), kind: DECISION_KIND_ORDER[kind] || '', source: SOURCE_NAMES[Number(r.crdr_source)] || '', createdOn: textOf(r.createdon),
      signalId: lookupId(r, '_crdr_signal_value', 'crdr_signal'), exposure: lookupId(r, '_crdr_exposure_value', 'crdr_exposure'), assessment: lookupId(r, '_crdr_assessment_value', 'crdr_assessment'),
      name: textOf(r.crdr_name), from: textOf(r.crdr_fromvalue), to: textOf(r.crdr_tovalue), reason: DECISION_REASON_ORDER[reason] || '', note: textOf(r.crdr_note),
      by: textOf(r['_createdby_value@OData.Community.Display.V1.FormattedValue']),
      assigneeId: textOf(r.crdr_assigneeid) || null, assigneeName: textOf(r.crdr_assigneename) || null, dueBy: toDayString(r.crdr_dueby),
    };
  });
}

// Whether the 'Create a Planner task' handler is on (ADR 0042): its subscription is enabled. null when that can't be read.
// The page can't see whether the handler's flow is on as well; setup/Set-Handlers.ps1 switches both together.
async function loadPlannerOn(dataApi: GeneratedComponentProps['dataApi']): Promise<boolean | null> {
  try {
    const api = dataApi as unknown as LooseApi;
    const first = await api.queryTable('crdr_subscription', { select: ['crdr_subscriptionid', 'crdr_handler', 'crdr_enabled'], filter: "crdr_handler eq 'Create-Planner-Task'", pageSize: 50 });
    const rows = (await readAllRows(first)) as Array<Record<string, unknown>>;
    return rows.some((r) => isTrue(r.crdr_enabled));
  } catch (_e) {
    return null;
  }
}

// Anyone in the tenant (Simon, 22 December 2026: "yes allow anyone in the tenant"), through Dataverse's read-only view of
// Microsoft Entra users. If that can't be searched, the people who are users of this environment, and the dialog says so.
async function searchPeople(text: string): Promise<{ people: Person[]; note: string }> {
  const xrm = getXrm();
  const api = xrm ? xrm.WebApi : undefined;
  if (!api || !api.retrieveMultipleRecords) return { people: [], note: 'People can only be searched when the page is open in the Change Radar app.' };
  const q = encodeURIComponent(text.replace(/'/g, "''"));
  try {
    const found = await api.retrieveMultipleRecords('aaduser', "?$select=aaduserid,displayname,mail,userprincipalname&$filter=startswith(displayname,'" + q + "')&$top=8", 8);
    return { people: found.entities.map((p) => ({ id: bareGuid(p.aaduserid), name: textOf(p.displayname), mail: textOf(p.mail) || textOf(p.userprincipalname) })).filter((p) => !!p.id && !!p.name), note: '' };
  } catch (_first) {
    try {
      const found = await api.retrieveMultipleRecords('systemuser', "?$select=fullname,azureactivedirectoryobjectid,internalemailaddress&$filter=startswith(fullname,'" + q + "') and isdisabled eq false and azureactivedirectoryobjectid ne null&$top=8", 8);
      return {
        people: found.entities.map((p) => ({ id: bareGuid(p.azureactivedirectoryobjectid), name: textOf(p.fullname), mail: textOf(p.internalemailaddress) })).filter((p) => !!p.id && !!p.name),
        note: "The tenant's directory could not be searched, so these are only the people who are users of this environment.",
      };
    } catch (_second) {
      return { people: [], note: 'People could not be searched. You can still record the decision without assigning it.' };
    }
  }
}
// Whether the person chosen holds a Change Radar role of their own. Roles held through a team aren't read, so the
// wording says "of their own". Null when it can't be told.
async function hasOwnRole(objectId: string): Promise<boolean | null> {
  const xrm = getXrm();
  const api = xrm ? xrm.WebApi : undefined;
  if (!api || !api.retrieveMultipleRecords || !LOOKUP_GUID.test(objectId)) return null;
  try {
    const found = await api.retrieveMultipleRecords('systemuser', '?$select=systemuserid&$filter=azureactivedirectoryobjectid eq ' + objectId + '&$expand=systemuserroles_association($select=name)', 1);
    if (!found.entities.length) return false;
    const roles = (found.entities[0].systemuserroles_association as Array<{ name?: unknown }> | undefined) || [];
    return roles.some((r) => ROLE_ORDER.indexOf(textOf(r.name)) >= 0);
  } catch (_e) {
    return null;
  }
}

type ReviewTarget = {
  mode: 'review' | 'assign' | 'reopen';
  signal: { id: string; title: string };
  exposures: ReviewExposure[];
  assessment: ReviewAssessment | null;
  assignment: AssignmentValue | null;
  plannerTaskId: string;
  rating: string; // the rating shown
  basis: string;
  keyDate: string | null;
  dateLabel: string;
  reopen?: { exposureId: string; record: string };
};
type DecisionsValue = {
  ready: boolean;
  unavailable: boolean;
  source: string;
  todayMs: number;
  me: SignedIn;
  canReview: boolean;
  plannerOn: boolean | null; // the 'Create a Planner task' handler: on, off, or not known (ADR 0042)
  rows: DecisionRow[];
  bySignal: Record<string, DecisionRow[]>;
  statusOf: (exposureId: string, loaded: string) => string;
  outcome: Record<string, string>; // signal id -> the line shown under an item after a decision in this visit
  openReview: (s: OutcomeItem, mode: 'review' | 'assign') => void;
  openReopen: (d: DecisionRow) => void;
};
const DecisionsContext = React.createContext<DecisionsValue | null>(null);

function reviewExposuresOf(s: OutcomeItem, c: DecisionsValue): ReviewExposure[] {
  return s.reviewExposures.map((e) => ({ ...e, status: c.statusOf(e.id, e.status) }));
}

const useReviewStyles = makeStyles({
  side: { display: 'grid', gridTemplateColumns: 'auto 1fr', columnGap: tokens.spacingHorizontalS, rowGap: '2px', marginTop: tokens.spacingVerticalXS, marginBottom: '0', fontSize: tokens.fontSizeBase200 },
  dt: { color: tokens.colorNeutralForeground3 },
  dd: { marginLeft: '0' },
  late: { color: tokens.colorPaletteRedForeground1, fontWeight: tokens.fontWeightSemibold },
  line: { display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: tokens.spacingHorizontalS, paddingTop: tokens.spacingVerticalS, paddingBottom: tokens.spacingVerticalS, paddingLeft: tokens.spacingHorizontalM, paddingRight: tokens.spacingHorizontalM, borderRadius: tokens.borderRadiusMedium },
  who: { color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase200 },
  facts: { display: 'grid', gridTemplateColumns: 'repeat(3, minmax(0, 1fr))', gap: tokens.spacingHorizontalS, marginTop: tokens.spacingVerticalS, marginBottom: tokens.spacingVerticalS },
  fact: { paddingTop: tokens.spacingVerticalXS, paddingBottom: tokens.spacingVerticalXS, paddingLeft: tokens.spacingHorizontalS, paddingRight: tokens.spacingHorizontalS, backgroundColor: tokens.colorNeutralBackground3, borderRadius: tokens.borderRadiusMedium, fontSize: tokens.fontSizeBase200 },
  box: { borderTopStyle: 'none', borderRightStyle: 'none', borderBottomStyle: 'none', borderLeftStyle: 'none', paddingTop: '0', paddingRight: '0', paddingBottom: '0', paddingLeft: '0', marginTop: tokens.spacingVerticalS, marginRight: '0', marginBottom: '0', marginLeft: '0', minWidth: '0' },
  legend: { fontWeight: tokens.fontWeightSemibold, paddingLeft: '0', marginBottom: tokens.spacingVerticalXXS },
  pills: { display: 'flex', flexWrap: 'wrap', gap: tokens.spacingHorizontalXS },
  row2: { display: 'grid', gridTemplateColumns: 'minmax(0, 2fr) minmax(0, 1fr)', gap: tokens.spacingHorizontalM, marginTop: tokens.spacingVerticalS, '@media (max-width: 640px)': { gridTemplateColumns: 'minmax(0, 1fr)' } },
  field: { display: 'flex', flexDirection: 'column', gap: '2px', minWidth: '0' },
  soft: { color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase200 },
  found: { display: 'flex', flexDirection: 'column', alignItems: 'flex-start', gap: '2px' },
  err: { color: tokens.colorPaletteRedForeground1, fontWeight: tokens.fontWeightSemibold, minHeight: '20px', marginTop: tokens.spacingVerticalXS },
  // Amber, not red: the page can't say that nothing was written, or the message only asks for the reader's next step.
  errPart: { color: tokens.colorPaletteDarkOrangeForeground1, fontWeight: tokens.fontWeightSemibold, minHeight: '20px', marginTop: tokens.spacingVerticalXS },
  lineTurn: { backgroundColor: tokens.colorPaletteYellowBackground2 },
  // The red is the lightest one, so that links keep their contrast, with a thin edge in the same red.
  lineLate: { backgroundColor: tokens.colorPaletteRedBackground1, boxShadow: 'inset 0 0 0 1px ' + tokens.colorPaletteRedBorder2 },
  notReviewed: { color: tokens.colorPaletteDarkOrangeForeground1, fontSize: tokens.fontSizeBase200 },
  reviewed: { color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase200 },
  earlier: { display: 'block', color: tokens.colorNeutralForeground3, fontSize: tokens.fontSizeBase200, marginTop: '2px' },
});

// Who acts on an item (ADR 0042 item 2): the rating in the estate shown, or the signal's own when the estate shown has no
// rating. A rating with nothing stored (fixed text, ADR 0043) shows nothing: it never falls back to the signal's own.
function whoActsOf(i: Item): string { return i.live ? (i.live.whoActs || '') : (i.whoActs || ''); }
function WhoActsChips(props: { i: Item }) {
  const code = whoActsOf(props.i);
  if (!code) return null;
  const labels = code === 'none' ? ['No action'] : whoActsLabels(code);
  return <>{labels.map((l) => <Badge key={l} appearance="outline" color="informative" title="Who acts, from the AI rating">{l}</Badge>)}</>;
}
// Under an item: whether a person has reviewed it (ADR 0042 item 3), so nobody takes the AI's summary for a person's view.
// Only for an item rated against the estate shown. Fixed text (ADR 0043) is labelled as Change Radar's own.
function ReviewLine(props: { s: OutcomeItem }) {
  const r = useReviewStyles();
  const c = React.useContext(DecisionsContext);
  const live = props.s.item.live;
  if (!c || !c.ready || !live || props.s.nature === 'regulatory') return null;
  const fixed = getFixedTextView(live.model, live.overrideImpact).fixedText;
  const state = getReviewState(c.bySignal[props.s.id] || [], c.source, fixed);
  return <span className={state.state === 'not_reviewed' ? r.notReviewed : r.reviewed}>{state.text}</span>;
}
// Nothing is affected any more (ADR 0043): Change Radar's own words, the note when a person's rating still stands, and the
// earlier assessment folded away with the review that belonged to it.
function NothingAffected(props: { s: OutcomeItem }) {
  const r = useReviewStyles();
  const c = React.useContext(DecisionsContext);
  const live = props.s.item.live;
  if (!live) return null;
  const view = getFixedTextView(live.model, live.overrideImpact);
  if (!view.fixedText) return null;
  const earlier = live.earlier;
  const state = c && c.ready ? getReviewState(c.bySignal[props.s.id] || [], c.source, true) : null;
  const assigned = c && c.ready ? getCurrentAssignment(c.bySignal[props.s.id] || [], c.source) : null;
  return (
    <>
      <span>{live.summary}</span>
      <span className={r.soft}>{[live.rationale, live.action].filter((x) => !!x).join(' ')}</span>
      {view.overrideNote && <span className={r.soft}>{view.overrideNote}</span>}
      {earlier && (
        <details>
          <summary className={r.soft}>{'Earlier assessment' + (earlier.assessedOn ? ', ' + formatLongDate(earlier.assessedOn) : '')}</summary>
          <span className={r.earlier}>{[earlier.impact ? 'Rated ' + capitalised(earlier.impact) + '.' : '', earlier.rationale, earlier.action].filter((x) => !!x).join(' ')}</span>
          {state && (state.earlier || assigned) && (
            <span className={r.earlier}>{[state.earlier ? state.earlier + '.' : '', assigned ? 'Assigned to ' + formatAssignment(assigned) + '.' : ''].filter((x) => !!x).join(' ')}</span>
          )}
        </details>
      )}
    </>
  );
}
const WHO_ACTS_FILTERS: Array<{ key: string; label: string }> = [{ key: '', label: 'Everyone' }, { key: 'admins', label: 'Admins' }, { key: 'makers', label: 'Makers' }, { key: 'end_users', label: 'End users' }];
function WhoActsFilter(props: { value: string; onChange: (key: string) => void }) {
  const r = useReviewStyles();
  return (
    <div className={r.pills} role="group" aria-label="Filter by who acts">
      <span className={r.soft}>Who acts:</span>
      {WHO_ACTS_FILTERS.map((f) => (
        <Button key={f.key} size="small" appearance={props.value === f.key ? 'primary' : 'secondary'} aria-pressed={props.value === f.key} onClick={() => props.onChange(f.key)}>{f.label}</Button>
      ))}
    </div>
  );
}

// Beside an item: who it is assigned to and when it is due, and the button to review it or change its assignment.
function ReviewActions(props: { s: OutcomeItem }) {
  const r = useReviewStyles();
  const c = React.useContext(DecisionsContext);
  if (!c || !c.ready) return null;
  const s = props.s;
  const exposures = reviewExposuresOf(s, c);
  const fresh = exposures.filter((e) => e.status === 'new').length, open = exposures.filter((e) => e.status === 'new' || e.status === 'confirmed').length;
  const a = getAssignmentView(c.bySignal[s.id] || [], c.source, c.todayMs, c.me.objectId);
  const done = c.outcome[s.id];
  // Tasks are made for the live estate only, so demo data says nothing about Planner.
  const planner = c.source === 'live' ? getPlannerLine(c.plannerOn, s.item.plannerTaskId, a.assigned).side : '';
  if (!open && !a.assigned && !done) return null;
  return (
    <>
      <dl className={r.side}>
        <dt className={r.dt}>Assigned to</dt><dd className={r.dd}>{a.text}</dd>
        <dt className={r.dt}>Due by</dt><dd className={a.overdue ? r.dd + ' ' + r.late : r.dd}>{a.due}</dd>
        {planner && <><dt className={r.dt}>Planner</dt><dd className={r.dd}>{planner}</dd></>}
      </dl>
      {c.canReview && open > 0 && (
        <div className={r.pills}>
          {fresh > 0
            ? <Button size="small" appearance="primary" onClick={() => c.openReview(s, 'review')}>Review</Button>
            : (
              <>
                <Button size="small" onClick={() => c.openReview(s, 'assign')}>Change assignment</Button>
                <Button size="small" appearance="subtle" onClick={() => c.openReview(s, 'review')}>Review again</Button>
              </>
            )}
        </div>
      )}
      {done && <span className={r.soft}>{done}</span>}
    </>
  );
}

// The line above Needs you: what is assigned to the person signed in (ADR 0042), with a way to go to it.
function WaitingLine(props: { mine: OutcomeItem[]; late: number; onlyMine: boolean; onShow: (on: boolean) => void }) {
  const r = useReviewStyles();
  const w = formatWaitingLine(props.mine.length, props.late);
  if (!w.text) return null;
  return (
    <div className={r.line + ' ' + (props.late > 0 ? r.lineLate : r.lineTurn)} role="status">
      <span aria-hidden="true">📋</span>
      <span><strong>Waiting for you:</strong>{' ' + w.text + ' '}
        {props.onlyMine
          ? <Link as="button" onClick={() => props.onShow(false)}>Show everything</Link>
          : <Link as="button" onClick={() => props.onShow(true)}>{w.link}</Link>}
      </span>
    </div>
  );
}
// The changes assigned to the person signed in that still have something open in the estate shown, and how many are overdue.
function assignedToMe(items: OutcomeItem[], c: DecisionsValue | null): { mine: OutcomeItem[]; late: number } {
  if (!c || !c.ready || !c.me.objectId) return { mine: [], late: 0 };
  let late = 0;
  const mine = items.filter((s) => {
    if (!reviewExposuresOf(s, c).some((e) => e.status === 'new' || e.status === 'confirmed')) return false;
    const a = getAssignmentView(c.bySignal[s.id] || [], c.source, c.todayMs, c.me.objectId);
    const yes = !!a.assigneeId && a.assigneeId.toLowerCase() === c.me.objectId.toLowerCase();
    if (yes && a.overdue) late++;
    return yes;
  });
  return { mine, late };
}

type ReviewStep = { decision: DecisionDraft; update: ReviewUpdate | null };

function ReviewDialog(props: { target: ReviewTarget; value: DecisionsValue; dataApi: GeneratedComponentProps['dataApi']; onClose: () => void; onRecorded: (plan: ReviewPlan, kind: string, review: ReviewInput) => void }) {
  const r = useReviewStyles();
  const t = props.target, c = props.value;
  const fresh = t.exposures.filter((e) => e.source === c.source && e.status === 'new').length;
  const open = t.exposures.filter((e) => e.source === c.source && (e.status === 'new' || e.status === 'confirmed')).length;
  const overrideSet = !!(t.assessment && t.assessment.overrideImpact);
  const [kind, setKind] = React.useState<string>(t.mode === 'reopen' ? 'reopen' : 'confirm');
  const [reason, setReason] = React.useState('');
  const choices = getRatingChoices(t.rating);
  const [newRating, setNewRating] = React.useState(choices.indexOf('medium') >= 0 ? 'medium' : choices[0] || '');
  const [person, setPerson] = React.useState<{ id: string; name: string }>({ id: (t.assignment && t.assignment.assigneeId) || '', name: (t.assignment && t.assignment.assigneeName) || '' });
  const [due, setDue] = React.useState<string>((t.assignment && t.assignment.dueBy) || '');
  const [note, setNote] = React.useState('');
  const [found, setFound] = React.useState<{ people: Person[]; note: string } | null>(null);
  const [ownRole, setOwnRole] = React.useState<boolean | null>(null);
  const [error, setError] = React.useState('');
  // The message's colour is decided where its words are written: red when nothing was changed, amber otherwise.
  const [errorPart, setErrorPart] = React.useState(false);
  const [saving, setSaving] = React.useState(false);
  // The writes still to make after a failure part-way, so a retry never writes a decision twice.
  const [pending, setPending] = React.useState<{ plan: ReviewPlan; steps: ReviewStep[]; at: number; stateOnly: boolean } | null>(null);

  // Search as the person types a name that isn't chosen yet.
  React.useEffect(() => {
    const text = person.name.trim();
    if (person.id || text.length < 2) { setFound(null); return undefined; }
    let cancelled = false;
    const timer = window.setTimeout(() => { void searchPeople(text).then((f) => { if (!cancelled) setFound(f); }); }, 300);
    return () => { cancelled = true; window.clearTimeout(timer); };
  }, [person.id, person.name]);
  React.useEffect(() => {
    setOwnRole(null);
    if (!person.id) return undefined;
    let cancelled = false;
    void hasOwnRole(person.id).then((v) => { if (!cancelled) setOwnRole(v); });
    return () => { cancelled = true; };
  }, [person.id]);

  const chooseKind = (k: string) => { setKind(k); setReason(''); setError(''); setPending(null); };
  const review: ReviewInput = { kind, reason: reason || null, note, newRating: kind === 'override' ? newRating : null, assigneeId: person.id, assigneeName: person.name, dueBy: due, exposureId: t.reopen ? t.reopen.exposureId : null };

  async function run(steps: ReviewStep[], plan: ReviewPlan, from: number, stateOnly: boolean) {
    const api = props.dataApi as unknown as LooseApi;
    setSaving(true);
    setError('');
    let at = from, wroteDecision = stateOnly;
    try {
      for (; at < steps.length; at++) {
        const d = steps[at].decision, u = steps[at].update;
        if (!wroteDecision) {
          const row: Record<string, unknown> = {
            crdr_name: d.name, crdr_kind: CHOICE_BASE + DECISION_KIND_ORDER.indexOf(d.kind), _crdr_signal_value: '/crdr_signal(' + d.signal + ')',
            crdr_fromvalue: cut(d.from, 200), crdr_tovalue: cut(d.to, 200), crdr_source: c.source === 'synthetic' ? ASSET_SOURCE_SYNTHETIC : ASSET_SOURCE_LIVE,
          };
          if (d.exposure) row._crdr_exposure_value = '/crdr_exposure(' + d.exposure + ')';
          if (d.assessment) row._crdr_assessment_value = '/crdr_assessment(' + d.assessment + ')';
          if (d.reason) row.crdr_reason = CHOICE_BASE + DECISION_REASON_ORDER.indexOf(d.reason);
          if (d.note) row.crdr_note = d.note;
          if (d.kind === 'assigned') {
            if (d.assigneeId) { row.crdr_assigneeid = d.assigneeId; row.crdr_assigneename = cut(d.assigneeName || '', 200); }
            const dueDate = dayToDate(d.dueBy);
            if (dueDate) row.crdr_dueby = dueDate;
          }
          await api.createRow('crdr_decision', row);
        }
        wroteDecision = true;
        if (u && u.table === 'exposure') await api.updateRow('crdr_exposure', u.id, { crdr_status: CHOICE_BASE + EXPOSURE_STATUS_ORDER.indexOf(u.status) });
        if (u && u.table === 'assessment') {
          const wanted = u.overrideImpact;
          const code = wanted ? Number(Object.keys(IMPACT_CODES).filter((k) => IMPACT_CODES[Number(k)] === wanted)[0]) : null;
          await api.updateRow('crdr_assessment', u.id, { crdr_overrideimpact: code, crdr_overridereason: u.overrideReason });
        }
        wroteDecision = false;
      }
      setPending(null);
      props.onRecorded(plan, kind, review);
    } catch (failure) {
      const refused = isRefused(failure);
      if (at === 0 && !wroteDecision) {
        setErrorPart(false);
        setError(refused ? "Your role can't record decisions, so nothing was changed. Ask a Change Radar admin for the Change Radar User role." : 'The decision could not be recorded, and nothing was changed. Try again.');
        setPending(null);
      } else {
        const where = wroteDecision ? 'The decision "' + cut(steps[at].decision.name, 80) + '" was recorded, but the change it describes was not saved' : at + ' of ' + steps.length + ' decisions were recorded, then one could not be';
        setErrorPart(true);
        setError(where + (refused ? ": your role can't make that change." : '.') + ' Select Try again to finish.');
        setPending({ plan, steps, at, stateOnly: wroteDecision });
      }
    } finally {
      setSaving(false);
    }
  }

  async function save() {
    if (pending) { await run(pending.steps, pending.plan, pending.at, pending.stateOnly); return; }
    let exposures = t.exposures;
    if (t.mode === 'reopen' && t.reopen) {
      // Reopen works from a decision row, so read the item's status now: it may have stopped matching since.
      try {
        const now = await (props.dataApi as unknown as LooseApi).queryTable('crdr_exposure', { select: ['crdr_exposureid', 'crdr_status', 'crdr_source'], filter: 'crdr_exposureid eq ' + t.reopen.exposureId, pageSize: 1 });
        const row = now.rows[0] as Record<string, unknown> | undefined;
        const status = row ? EXPOSURE_STATUS_ORDER[Number(row.crdr_status) - CHOICE_BASE] || '' : '';
        if (!row || status !== 'dismissed') {
          setErrorPart(true);
          setError(row ? 'This item is no longer dismissed (it is now ' + (EXPOSURE_STATUS_LABELS[status] || 'in another state') + '), so there is nothing to reopen.' : 'This item no longer exists, so there is nothing to reopen.');
          return;
        }
        exposures = [{ id: t.reopen.exposureId, label: t.reopen.record, status, source: SOURCE_NAMES[Number(row.crdr_source)] || c.source }];
      } catch (_e) {
        setErrorPart(false);
        setError("The item's status could not be read, so nothing was changed. Try again.");
        return;
      }
    }
    const plan = getReviewPlan(t.signal, exposures, t.assessment, c.source, review, t.assignment);
    if (plan.error) { setErrorPart(true); setError(plan.error); return; }
    const used: Record<number, boolean> = {};
    const steps: ReviewStep[] = plan.decisions.map((d) => {
      const i = plan.updates.findIndex((u, n) => !used[n] && ((u.table === 'exposure' && u.id === d.exposure) || (u.table === 'assessment' && d.kind !== 'assigned' && u.id === d.assessment)));
      if (i >= 0) used[i] = true;
      return { decision: d, update: i >= 0 ? plan.updates[i] : null };
    });
    await run(steps, plan, 0, false);
  }

  const assign = t.mode === 'assign', reopen = t.mode === 'reopen';
  const title = (assign ? 'Change assignment: ' : reopen ? 'Reopen: ' : 'Review: ') + (reopen && t.reopen && t.reopen.record ? t.reopen.record + ' · ' : '') + t.signal.title;
  const role = roleLabel(c.me);
  const reasons = getDecisionReasons(kind);
  const typed = person.name.trim();
  const isMe = (id: string) => !!c.me.objectId && id.toLowerCase() === c.me.objectId.toLowerCase();
  return (
    <Dialog open onOpenChange={(_e, d) => { if (!d.open && !saving) props.onClose(); }}>
      <DialogSurface>
        <DialogBody>
          <DialogTitle>{cut(title, 200)}</DialogTitle>
          <DialogContent>
            {(c.me.name || role) && <div className={r.who}>{'Signed in as ' + [c.me.name, role].filter((x) => !!x).join(' · ')}</div>}
            {!assign && !reopen && (
              <div className={r.facts}>
                <div className={r.fact}><strong>{open}</strong><br />{(open === 1 ? 'affected item' : 'affected items') + (fresh < open ? ', ' + fresh + ' to review' : '')}</div>
                <div className={r.fact}><strong>{t.rating ? capitalised(t.rating) : 'Not rated'}</strong><br />{'rating' + (t.basis ? ', ' + t.basis : '')}</div>
                <div className={r.fact}><strong>{t.keyDate ? formatDisplayDate(t.keyDate) : 'No date'}</strong><br />{(t.dateLabel || 'date').toLowerCase()}</div>
              </div>
            )}
            {reopen && <p>Reopening puts this item back to New, so it waits in Needs you for a decision again. The dismissal stays in the decision log.</p>}
            {!assign && !reopen && (
              <fieldset className={r.box}>
                <legend className={r.legend}>Your decision</legend>
                <div className={r.pills}>
                  <ToggleButton size="small" checked={kind === 'confirm'} aria-pressed={kind === 'confirm'} onClick={() => chooseKind('confirm')}>Confirm: this affects us</ToggleButton>
                  <ToggleButton size="small" checked={kind === 'dismiss'} aria-pressed={kind === 'dismiss'} onClick={() => chooseKind('dismiss')}>Dismiss</ToggleButton>
                  {!!t.assessment && <ToggleButton size="small" checked={kind === 'override'} aria-pressed={kind === 'override'} onClick={() => chooseKind('override')}>Change the rating</ToggleButton>}
                  {overrideSet && <ToggleButton size="small" checked={kind === 'remove_override'} aria-pressed={kind === 'remove_override'} onClick={() => chooseKind('remove_override')}>Go back to the worked-out rating</ToggleButton>}
                </div>
                {kind === 'confirm' && fresh === 0 && <span className={r.soft}>Nothing here is waiting to be confirmed, so this only changes who it is assigned to and when it is due.</span>}
              </fieldset>
            )}
            {reasons.length > 0 && (
              <fieldset className={r.box}>
                <legend className={r.legend}>Reason</legend>
                <div className={r.pills}>
                  {reasons.map((code) => <ToggleButton key={code} size="small" checked={reason === code} aria-pressed={reason === code} onClick={() => { setReason(code); setError(''); }}>{decisionReasonLabel(code)}</ToggleButton>)}
                </div>
                {kind === 'override' && (
                  <div className={r.field}>
                    <Label htmlFor="rv-rating">New rating</Label>
                    <Select id="rv-rating" value={newRating} onChange={(_e, d) => setNewRating(d.value)}>
                      {choices.map((x) => <option key={x} value={x}>{capitalised(x)}</option>)}
                    </Select>
                    {!!t.rating && <span className={r.soft}>{capitalised(t.rating) + " isn't offered: it is the rating already."}</span>}
                  </div>
                )}
                {kind === 'remove_override' && t.assessment && <span className={r.soft}>{'The rating goes back from ' + capitalised(t.assessment.overrideImpact) + ' to ' + (capitalised(t.assessment.estateImpact) || 'not rated') + ', the rating worked out for your estate.'}</span>}
              </fieldset>
            )}
            {kind === 'confirm' && (
              <div className={r.row2}>
                <div className={r.field}>
                  <Label htmlFor="rv-person">Assign to <span className={r.soft}>(optional)</span></Label>
                  <Input id="rv-person" value={person.name} placeholder="Search for anyone in the tenant" autoComplete="off"
                    onChange={(_e, d) => { setPerson({ id: '', name: d.value }); setError(''); }} />
                  {person.id && <span className={r.soft}>{person.name + (isMe(person.id) ? ' (you)' : '') + ' is chosen. '}<Link as="button" onClick={() => setPerson({ id: '', name: '' })}>Clear</Link></span>}
                  {person.id && ownRole === false && <span className={r.soft}>{person.name + ' has no Change Radar role of their own, so may not be able to open this item. The assignment is still recorded.'}</span>}
                  {!person.id && typed.length >= 2 && found && (
                    <div className={r.found} role="group" aria-label="People found">
                      {found.people.map((p) => (
                        <Button key={p.id} size="small" appearance="subtle" onClick={() => setPerson({ id: p.id, name: p.name })}>
                          {p.name + (isMe(p.id) ? ' (you)' : '') + (p.mail ? ' · ' + p.mail : '')}
                        </Button>
                      ))}
                      {!found.people.length && !found.note && <span className={r.soft}>{'Nobody found whose name starts with "' + typed + '".'}</span>}
                      {found.note && <span className={r.soft}>{found.note}</span>}
                    </div>
                  )}
                </div>
                <div className={r.field}>
                  <Label htmlFor="rv-due">Due by <span className={r.soft}>(optional)</span></Label>
                  <Input id="rv-due" type="date" value={due} onChange={(_e, d) => { setDue(d.value); setError(''); }} />
                </div>
                {c.source === 'live' && getPlannerLine(c.plannerOn, t.plannerTaskId, true).dialog && (
                  <span className={r.soft} style={{ flexBasis: '100%', gridColumn: '1 / -1' }}>{getPlannerLine(c.plannerOn, t.plannerTaskId, true).dialog}</span>
                )}
              </div>
            )}
            <div className={r.field} style={{ marginTop: tokens.spacingVerticalS }}>
              <Label htmlFor="rv-note">Note <span className={r.soft}>{reason === 'other' ? '(needed for Other)' : '(optional)'}</span></Label>
              <Textarea id="rv-note" rows={2} value={note} placeholder="For example: makers told at Thursday's community call" onChange={(_e, d) => { setNote(d.value); setError(''); }} />
            </div>
            <div className={errorPart ? r.errPart : r.err} role="alert">{error}</div>
          </DialogContent>
          <DialogActions>
            <Button onClick={props.onClose} disabled={saving}>{pending ? 'Close' : 'Cancel'}</Button>
            <Button appearance="primary" onClick={() => { void save(); }} disabled={saving}>
              {saving ? 'Recording…' : pending ? 'Try again' : assign ? 'Record assignment' : 'Record decision'}
            </Button>
          </DialogActions>
        </DialogBody>
      </DialogSurface>
    </Dialog>
  );
}

// Loads the decision log and who is signed in, and gives every list on the page the review dialog. The log is read apart
// from the rest of the page, so an install whose tables are older than the page still opens: the buttons just don't show.
function DecisionsProvider(props: { dataApi: GeneratedComponentProps['dataApi']; source: string; todayMs: number; reloadKey: number; onReload: () => void; children: React.ReactNode }) {
  const [log, setLog] = React.useState<{ rows: DecisionRow[]; state: 'loading' | 'ready' | 'unavailable' }>({ rows: [], state: 'loading' });
  const [me, setMe] = React.useState<SignedIn>(() => readSignedIn());
  const [target, setTarget] = React.useState<ReviewTarget | null>(null);
  const [patches, setPatches] = React.useState<Record<string, string>>({});
  const [outcome, setOutcome] = React.useState<Record<string, string>>({});
  const [logKey, setLogKey] = React.useState(0);
  const [plannerOn, setPlannerOn] = React.useState<boolean | null>(null);
  React.useEffect(() => { setPatches({}); setOutcome({}); }, [props.reloadKey]);
  React.useEffect(() => {
    if (!props.dataApi) return undefined;
    let cancelled = false;
    void loadPlannerOn(props.dataApi).then((on) => { if (!cancelled) setPlannerOn(on); });
    loadDecisions(props.dataApi)
      .then((rows) => { if (!cancelled) setLog({ rows, state: 'ready' }); })
      .catch(() => { if (!cancelled) setLog((old) => (old.state === 'ready' ? old : { rows: [], state: 'unavailable' })); });
    return () => { cancelled = true; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [props.reloadKey, logKey]);
  React.useEffect(() => {
    let cancelled = false;
    try {
      const xrm = getXrm();
      const u = xrm && xrm.Utility && xrm.Utility.getGlobalContext ? xrm.Utility.getGlobalContext().userSettings : undefined;
      const id = u ? bareGuid(u.userId) : '';
      if (id && xrm && xrm.WebApi && xrm.WebApi.retrieveRecord) {
        xrm.WebApi.retrieveRecord('systemuser', id, '?$select=azureactivedirectoryobjectid')
          .then((row) => { if (!cancelled) setMe((old) => ({ ...old, objectId: bareGuid(row.azureactivedirectoryobjectid) })); })
          .catch(() => undefined);
      }
    } catch (_e) { /* outside the app there is nobody to read */ }
    return () => { cancelled = true; };
  }, []);

  const value = React.useMemo<DecisionsValue>(() => {
    const bySignal: Record<string, DecisionRow[]> = {};
    log.rows.forEach((d) => { if (d.signalId) (bySignal[d.signalId] = bySignal[d.signalId] || []).push(d); });
    const base: DecisionsValue = {
      ready: log.state === 'ready', unavailable: log.state === 'unavailable', source: props.source, todayMs: props.todayMs, me, canReview: mayReview(me), plannerOn, rows: log.rows, bySignal,
      statusOf: (id, loaded) => patches[id] || loaded, outcome,
      openReview: () => undefined, openReopen: () => undefined,
    };
    base.openReview = (s, mode) => {
      const live = s.item.live;
      setTarget({
        mode, signal: { id: s.id, title: s.title }, exposures: reviewExposuresOf(s, base),
        assessment: live && live.id ? { id: live.id, estateImpact: live.estateImpact, overrideImpact: live.overrideImpact } : null,
        assignment: getCurrentAssignment(bySignal[s.id] || [], props.source), plannerTaskId: s.item.plannerTaskId,
        rating: live ? live.overrideImpact || live.estateImpact || '' : '', basis: BASIS_LABEL[s.item.impact.basis] || '', keyDate: s.keyDate || null, dateLabel: s.item.dateLabel,
      });
    };
    base.openReopen = (d) => {
      if (!d.signalId || !d.exposure) return;
      const parts = d.name.replace(/^[^:]*:\s*/, '').split(' · ');
      setTarget({
        mode: 'reopen', signal: { id: d.signalId, title: parts.slice(1).join(' · ') || parts[0] }, exposures: [], assessment: null, assignment: null, plannerTaskId: '', rating: '', basis: '', keyDate: null, dateLabel: '',
        reopen: { exposureId: d.exposure, record: parts.length > 1 ? parts[0] : '' },
      });
    };
    return base;
  }, [log, me, patches, outcome, props.source, props.todayMs]);

  const recorded = (plan: ReviewPlan, kind: string, review: ReviewInput) => {
    const t = target;
    setTarget(null);
    if (!t) return;
    // A changed rating moves the item on every view, so the page reloads. Otherwise the item stays where it is, with its
    // new state, until the page is refreshed, so the person can see the result.
    if (kind === 'override' || kind === 'remove_override') { props.onReload(); return; }
    const next = { ...patches };
    plan.updates.forEach((u) => { if (u.table === 'exposure') next[u.id] = u.status; });
    setPatches(next);
    const who = me.name || 'you', on = formatLongDate(new Date(props.todayMs).toISOString());
    const line = kind === 'dismiss' ? 'Dismissed by ' + who + ', ' + on + ' (' + decisionReasonLabel(review.reason) + '). Dismissed items leave Needs you once the page refreshes; it stays here so you can see the result.'
      : kind === 'reopen' ? 'Reopened by ' + who + ', ' + on + '. It shows in Needs you once the page refreshes.'
        : plan.updates.length ? 'Confirmed by ' + who + ', ' + on + '.' : 'Assignment recorded.';
    setOutcome({ ...outcome, [t.signal.id]: line });
    setLogKey((k) => k + 1);
  };

  return (
    <DecisionsContext.Provider value={value}>
      {props.children}
      {target && <ReviewDialog key={target.mode + target.signal.id + (target.reopen ? target.reopen.exposureId : '')} target={target} value={value} dataApi={props.dataApi} onClose={() => setTarget(null)} onRecorded={recorded} />}
    </DecisionsContext.Provider>
  );
}

// Obligations, Evidence of response: the decision log for the estate shown, newest first.
function DecisionLogSection() {
  const r = useReviewStyles();
  const c = React.useContext(DecisionsContext);
  const [kind, setKind] = React.useState('');
  const [days, setDays] = React.useState('30');
  if (!c || c.unavailable) {
    return <EmptyState title="The decision log can't be read.">Its table may not be installed yet, or your role may not read it. Ask a Change Radar admin to check the install (setup/Test-Install.ps1).</EmptyState>;
  }
  if (!c.ready) return <Spinner size="tiny" label="Loading the decision log…" />;
  const shown = selectRecentDecisions<DecisionRow>(c.rows, c.source, kind, Number(days), c.todayMs);
  const newestFor: Record<string, string> = {};
  c.rows.forEach((d) => { if (d.exposure && STATUS_BY_DECISION[d.kind] && !newestFor[d.exposure]) newestFor[d.exposure] = d.id; }); // rows come newest first
  return (
    <>
      <div className={r.pills} role="group" aria-label="Decision log filters">
        <Select aria-label="Kind of decision" value={kind} onChange={(_e, d) => setKind(d.value)}>
          <option value="">Every kind</option>
          {DECISION_KIND_ORDER.map((k) => <option key={k} value={k}>{decisionKindLabel(k)}</option>)}
        </Select>
        <Select aria-label="Decisions from" value={days} onChange={(_e, d) => setDays(d.value)}>
          <option value="30">Last 30 days</option>
          <option value="90">Last 90 days</option>
          <option value="365">Last 12 months</option>
          <option value="0">Every date</option>
        </Select>
      </div>
      <Caption1>Every confirm, dismiss, rating change and assignment made on this page, with who decided, when and why. No Change Radar role can change or delete a row. For an audit pack, open Decisions in the app's navigation and use Export to Excel.</Caption1>
      {!shown.length
        ? <EmptyState title="No decisions in this range.">Decisions appear here as people review changes in Needs you. Choose a longer range or every kind to see the rest.</EmptyState>
        : (
          <Table size="small" aria-label={'Decisions (' + shown.length + ')'}>
            <TableHeader>
              <TableRow>
                <TableHeaderCell>Date</TableHeaderCell><TableHeaderCell>Kind</TableHeaderCell><TableHeaderCell>Change</TableHeaderCell><TableHeaderCell>Record</TableHeaderCell>
                <TableHeaderCell>Reason</TableHeaderCell><TableHeaderCell>Note</TableHeaderCell><TableHeaderCell>By</TableHeaderCell>
              </TableRow>
            </TableHeader>
            <TableBody>
              {shown.slice(0, 200).map((d) => (
                <TableRow key={d.id}>
                  <TableCell>{formatLongDate(d.createdOn)}</TableCell>
                  <TableCell>{decisionKindLabel(d.kind)}</TableCell>
                  <TableCell>{d.from + ' → ' + d.to}</TableCell>
                  <TableCell>
                    {cut(d.name.replace(/^[^:]*:\s*/, ''), 140)}
                    {c.canReview && d.kind === 'exposure_dismissed' && !!d.exposure && newestFor[d.exposure] === d.id && c.statusOf(d.exposure, 'dismissed') === 'dismissed'
                      && <>{' '}<Link as="button" onClick={() => c.openReopen(d)}>Reopen</Link></>}
                  </TableCell>
                  <TableCell>{decisionReasonLabel(d.reason)}</TableCell>
                  <TableCell>{cut(d.note, 200)}</TableCell>
                  <TableCell>{d.by}</TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      {shown.length > 200 && <Caption1>{'The newest 200 of ' + shown.length + ' are shown. The Decisions view in the app lists them all.'}</Caption1>}
    </>
  );
}

function EmptyState(props: { title: string; children: React.ReactNode }) {
  const v = useViewStyles();
  return <div className={v.empty}><Text weight="semibold">{props.title}</Text><Text>{props.children}</Text></div>;
}

function ItemCard(props: { s: OutcomeItem; todayMs: number; solutionLabel: Record<string, string>; onOpen: (id: string) => void; extra?: React.ReactNode }) {
  const v = useViewStyles();
  const s = props.s, i = s.item, regulatory = s.nature === 'regulatory';
  const rating = regulatory ? '' : i.impact.impact;
  const when = dayCounter(getSignalPlacementDate(s, props.todayMs), props.todayMs);
  const sols = i.solutionKeys.map((k) => props.solutionLabel[k]).filter((x) => !!x);
  return (
    <div className={v.card} style={{ borderLeftColor: RATING_EDGE[rating] || tokens.colorNeutralStroke1 }}>
      <div className={v.when}>
        <span>{isIncidentSignal(s) ? 'Incident' : getSignalPlacementDate(s, props.todayMs) ? formatDisplayDate(getSignalPlacementDate(s, props.todayMs)) : 'No date'}</span>
        <span className={when.soon ? v.soon : v.later}>{when.text}</span>
      </div>
      <div className={v.body}>
        <Link as="button" className={v.title} onClick={() => props.onOpen(s.id)}>{cut(s.title, 160)}</Link>
        <span className={v.meta}>{[i.ref, i.dateLabel, sols.slice(0, 3).join(', ') + (sols.length > 3 ? ' and ' + (sols.length - 3) + ' more' : '')].filter((x) => !!x).join(' · ')}</span>
        {s.sameAs.map((line) => <span key={line} className={v.meta}>{'⧉ ' + line + '. The same document from another source; both are kept.'}</span>)}
        {textDateLine(s.keyDate, s.actionRequired, s.textDate) && <span className={v.meta}>{textDateLine(s.keyDate, s.actionRequired, s.textDate)}</span>}
        {i.live && getFixedTextView(i.live.model, i.live.overrideImpact).fixedText
          ? <NothingAffected s={s} />
          : i.live && (i.live.rationale || i.live.action) && (
            <span className={v.meta}>{'Why it matters here (AI assessment): ' + cut(i.live.rationale || '', 220) + (i.live.action ? ' Recommended: ' + cut(i.live.action, 160) : '')}</span>
          )}
        <ReviewLine s={s} />
        {s.touches.length > 0 && (
          <details>
            <summary className={v.meta}>{'What it touches (' + s.touches.filter((t) => t.counted).length + ')'}</summary>
            <Table size="extra-small" aria-label={'What ' + cut(s.title, 80) + ' touches'}>
              <TableHeader><TableRow><TableHeaderCell>Item</TableHeaderCell><TableHeaderCell>Kind</TableHeaderCell><TableHeaderCell>Environment</TableHeaderCell><TableHeaderCell>Where it is</TableHeaderCell></TableRow></TableHeader>
              <TableBody>{s.touches.map((t) => (
                <TableRow key={t.id} style={t.counted ? undefined : { color: tokens.colorNeutralForeground3 }}><TableCell className={v.touchCell}>{t.name}</TableCell><TableCell className={v.touchCell}>{t.kind}</TableCell><TableCell className={v.touchCell}>{t.environment}</TableCell><TableCell className={v.touchCell}>{t.where}</TableCell></TableRow>
              ))}</TableBody>
            </Table>
          </details>
        )}
      </div>
      <div className={v.right}>
        {regulatory ? <span>For awareness</span> : <span><strong>{RATING_LABEL[rating] || 'Not rated'}</strong>{BASIS_LABEL[i.impact.basis] ? ' · ' + BASIS_LABEL[i.impact.basis] : ''}</span>}
        <div className={v.chips}>
          {s.newExposures > 0 && <Badge appearance="outline" color="warning">{s.newExposures + ' to review'}</Badge>}
          {s.actionRequired && <Badge appearance="filled" color="danger">Action</Badge>}
          <WhoActsChips i={i} />
          {props.extra}
        </div>
        <ReviewActions s={s} />
      </div>
    </div>
  );
}

function OutcomeItemList(props: { items: OutcomeItem[]; todayMs: number; solutionLabel: Record<string, string>; onOpen: (id: string) => void; limit?: number; extra?: (s: OutcomeItem) => React.ReactNode; empty: React.ReactNode }) {
  const v = useViewStyles();
  const [all, setAll] = React.useState(false);
  const mode = React.useContext(ListModeContext);
  const limit = props.limit || 12;
  if (!props.items.length) return <>{props.empty}</>;
  const shown = all ? props.items : props.items.slice(0, limit);
  return (
    <div className={v.list}>
      {mode === 'table'
        ? <ItemTable items={shown} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} extra={props.extra} />
        : shown.map((s) => <ItemCard key={s.id} s={s} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} extra={props.extra ? props.extra(s) : undefined} />)}
      {props.items.length > limit && (
        <div><Button size="small" onClick={() => setAll(!all)}>{all ? 'Show the first ' + limit : 'Show all ' + props.items.length}</Button></div>
      )}
    </div>
  );
}

// Say when a source stops (ADR 0039, decision 8; mock-up 0.6, sections 1 and 5): one line above "Needs you", and behind
// "See which, and why" the table of stopped sources. It reads crdr_sourcestatus itself, so nothing else on the page waits
// for it; if the table can't be read (before the 0.6 upgrade, say) there is no line. Times are UTC.
// From 0.6.1 (ADR 0044) a source whose latest run succeeded but read nothing is said to have read nothing: in the line, in
// the third column's heading ('Latest run' when any did, otherwise 'Latest error') and at the start of its cell.
function StoppedSourcesLine(props: { dataApi: GeneratedComponentProps['dataApi'] }) {
  const [rows, setRows] = React.useState<SourceRow[]>([]);
  const [open, setOpen] = React.useState(false);
  React.useEffect(() => {
    let current = true;
    const api = props.dataApi as unknown as { queryTable: (table: string, options: unknown) => Promise<DataTable<Record<string, unknown>>> };
    api.queryTable('crdr_sourcestatus', { select: ['crdr_sourcestatusid', 'crdr_name', 'crdr_source', 'crdr_stopped', 'crdr_firstwatched', 'crdr_lastgoodrun', 'crdr_latesterror', 'crdr_lastchecked'], pageSize: 500 })
      .then((t) => readAllRows(t))
      .then((list) => {
        if (!current) return;
        setRows((list as Array<Record<string, unknown>>).map((r) => ({ source: textOf(r.crdr_source), name: textOf(r.crdr_name), stopped: isTrue(r.crdr_stopped), firstWatched: textOf(r.crdr_firstwatched) || null, lastGoodRun: textOf(r.crdr_lastgoodrun) || null, latestError: textOf(r.crdr_latesterror), lastChecked: textOf(r.crdr_lastchecked) || null })));
      })
      .catch(() => { /* no line: the table isn't there yet, or can't be read */ });
    return () => { current = false; };
  }, [props.dataApi]);
  const line = getStoppedLine(rows, Date.now());
  if (line.kind === 'none') return null;
  const cell: React.CSSProperties = { textAlign: 'left', verticalAlign: 'top', paddingTop: tokens.spacingVerticalXS, paddingBottom: tokens.spacingVerticalXS, paddingRight: tokens.spacingHorizontalM, borderBottom: '1px solid ' + tokens.colorNeutralStroke2 };
  return (
    <div data-line="sources-stopped" role="status" style={{ display: 'flex', flexDirection: 'column', gap: tokens.spacingVerticalS, paddingTop: tokens.spacingVerticalS, paddingBottom: tokens.spacingVerticalS, paddingLeft: tokens.spacingHorizontalM, paddingRight: tokens.spacingHorizontalM, borderRadius: tokens.borderRadiusMedium, backgroundColor: tokens.colorPaletteRedBackground1, boxShadow: 'inset 0 0 0 1px ' + tokens.colorPaletteRedBorder2 }}>
      <div style={{ display: 'flex', gap: tokens.spacingHorizontalS }}>
        <span aria-hidden="true">⚠️</span>
        <span>
          {line.lead && <strong>{line.lead + ' '}</strong>}
          {line.text}
          {line.kind === 'stopped' && <>{' '}<Link as="button" aria-expanded={open} onClick={() => setOpen(!open)}>See which, and why</Link></>}
        </span>
      </div>
      {open && line.kind === 'stopped' && (
        <div id="stopped">
          <table style={{ borderCollapse: 'collapse', width: '100%' }}>
            <thead><tr><th style={cell}>Source</th><th style={cell}>Last good run</th><th style={cell}>{line.column}</th></tr></thead>
            <tbody>
              {line.sources.map((s) => (
                <tr key={s.source}><td style={cell}>{s.name}</td><td style={cell}>{s.lastGood || 'None seen'}</td><td style={{ ...cell, overflowWrap: 'anywhere' }}>{s.shown}</td></tr>
              ))}
            </tbody>
          </table>
          <Caption1>Times are UTC. It clears at the first check after a source recovers; the sources are checked every 4 hours.</Caption1>
        </div>
      )}
    </div>
  );
}

// The lines above "Needs you" on Keep running (0.6 mock-up, section 1). Today: an estate still loading (ADR 0040).
function StatusLines(props: { estateLoading: EstateLoading | null }) {
  if (!props.estateLoading) return null;
  return (
    <div role="status" aria-label="Before you read the list">
      <MessageBar intent="warning" politeness="polite">
        <MessageBarBody><strong>Your estate is still loading:</strong>{' ' + props.estateLoading.text}</MessageBarBody>
      </MessageBar>
    </div>
  );
}

function KeepRunningView(props: { model: OutcomeModel; range: string; todayMs: number; solutionLabel: Record<string, string>; onOpen: (id: string) => void; dataApi: GeneratedComponentProps['dataApi']; estateLoading: EstateLoading | null }) {
  const v = useViewStyles();
  const m = props.model, t = m.triage, kr = getKeepRunningItems(m.items, props.todayMs);
  const decisions = React.useContext(DecisionsContext);
  const [onlyMine, setOnlyMine] = React.useState(false);
  // A change assigned to the person signed in is in Needs you while something it touches is still open, whatever its date.
  const waiting = assignedToMe(m.items, decisions);
  const inRange = outcomeNeeds(m, props.range, props.todayMs);
  const everything = waiting.mine.filter((s) => inRange.indexOf(s) < 0).concat(inRange);
  const [acts, setActs] = React.useState('');
  const mineOrAll = onlyMine && waiting.mine.length ? everything.filter((s) => waiting.mine.indexOf(s) >= 0) : everything;
  const needs = mineOrAll.filter((s) => testWhoActs(whoActsOf(s.item), acts));
  const crit = getCriticalTile(t, m.targets.critical);
  const waitText = t.oldestWaiting === null ? 'none waiting' : 'oldest waiting ' + t.oldestWaiting + ' working day' + (t.oldestWaiting === 1 ? '' : 's') + ' · target ' + m.targets.days;
  return (
    <>
      <CountTiles tiles={[
        { label: 'To review', value: t.toReview, sub: waitText, warn: t.breach },
        { label: 'Critical waiting', value: crit.value, sub: crit.sub, warn: crit.warn },
        { label: 'Action due in 14 days', value: kr.actionDue.length, sub: kr.actionDue.length ? 'needs someone to act' : 'none due' },
        { label: 'Active incidents', value: kr.incidents.length, sub: kr.incidents.length ? cut(kr.incidents[0].title, 60) : 'none active' },
      ]} />
      {/* The lines above "Needs you", in this order: waiting for you (ADR 0042), sources stopped (ADR 0039), estate still loading (ADR 0040). */}
      <WaitingLine mine={waiting.mine} late={waiting.late} onlyMine={onlyMine} onShow={setOnlyMine} />
      <StoppedSourcesLine dataApi={props.dataApi} />
      <StatusLines estateLoading={props.estateLoading} />
      <Card>
        <div className={v.sectionHead}>
          <Subtitle2 as="h3">{'Needs you (' + needs.length + ')'}</Subtitle2>
          <Caption1>Incidents first, then action items, then changes with exposures to review, by rating and date. A change with an exposure waiting shows whatever its date: it waits until someone decides. Select Review to confirm or dismiss what a change touches, to change its rating, and to assign it to someone with a date.{onlyMine && waiting.mine.length ? ' Showing only what is assigned to you.' : ''}</Caption1>
        </div>
        <WhoActsFilter value={acts} onChange={setActs} />
        <OutcomeItemList items={needs} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
          empty={acts && mineOrAll.length ? <EmptyState title="Nothing in Needs you is for this group.">{'Choose Everyone to see the rest.'}</EmptyState> : <EmptyState title="Nothing needs you.">{'No exposures are waiting for review, and no action or incident is due in this range. Change Radar matches the estate again tonight.'}</EmptyState>} />
      </Card>
      <ChartAgenda items={inRangeFor(m, 'run', props.range, props.todayMs)} range={props.range} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} idPrefix="agenda-run" />
    </>
  );
}

// Outcome views, step 3c: Obligations, Estate, Value, Capability and Adoption. Each list's heading carries its count, which
// the browser kit checks against the oracle (spikes/browser-tests).

function inRangeFor(m: OutcomeModel, o: OutcomeId, range: string, todayMs: number): OutcomeItem[] {
  const day = (s: OutcomeItem) => toUtcDayMs(getSignalPlacementDate(s, todayMs)) || 0;
  return m.items.filter((s) => s.outcomes.indexOf(o) >= 0 && inOutcomeWindow(s, range, todayMs)).sort((a, b) => day(a) - day(b));
}
function rangeLabel(range: string): string {
  return (TIME_RANGES.filter((t) => t.key === range)[0] || TIME_RANGES[0]).label.toLowerCase();
}

type ViewProps = { model: OutcomeModel; range: string; todayMs: number; solutionLabel: Record<string, string>; onOpen: (id: string) => void };

function ViewSection(props: { title: string; note?: string; children: React.ReactNode }) {
  const v = useViewStyles();
  return (
    <Card>
      <div className={v.sectionHead}>
        <Subtitle2 as="h3">{props.title}</Subtitle2>
        {props.note && <Caption1>{props.note}</Caption1>}
      </div>
      {props.children}
    </Card>
  );
}

const RISK_AREAS = ['Security', 'Data and privacy', 'AI', 'Governance controls'];
function ObligationsView(props: ViewProps & { jurisdictions: string[]; sectors: string[] }) {
  const v = useViewStyles();
  const all = inRangeFor(props.model, 'obl', props.range, props.todayMs);
  const posture = all.filter((s) => s.nature !== 'regulatory');
  // Regulatory change keeps its own filters (ADR 0028): jurisdiction, sector (only when a row has one) and time, where
  // This range follows the page's range and Past dates or Any date reach what the range leaves out.
  const [jur, setJur] = React.useState('');
  const [sector, setSector] = React.useState('');
  const [when, setWhen] = React.useState('range');
  const day = (s: OutcomeItem) => toUtcDayMs(s.keyDate);
  const reg = props.model.items.filter((s) => s.nature === 'regulatory'
    && (when === 'any' || (when === 'past' ? day(s) !== null && (day(s) as number) < props.todayMs : inOutcomeWindow(s, props.range, props.todayMs)))
    && (!jur || s.item.jurisdiction === jur) && (!sector || inRegulatorySector(s.item.sectors, sector)))
    .sort((a, b) => (when === 'past' ? (day(b) || 0) - (day(a) || 0) : (day(a) || 0) - (day(b) || 0)));
  const label = rangeLabel(props.range);
  return (
    <>
      <CountTiles tiles={RISK_AREAS.map((a) => ({ label: a, value: posture.filter((s) => getRiskArea(s) === a).length, sub: label }))} />
      <ViewSection title={'Changes to your risk posture (' + posture.length + ')'} note="Security, data and privacy, AI and governance changes, worked out from each change's theme and audience.">
        <OutcomeItemList items={posture} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
          extra={(s) => <Badge appearance="outline" color="informative">{getRiskArea(s)}</Badge>}
          empty={<EmptyState title={'No risk posture changes in ' + label + '.'}>Try a longer range.</EmptyState>} />
      </ViewSection>
      <ViewSection title={'Regulatory change (' + reg.length + ')'} note="Regulatory change, for awareness. This is not legal advice and does not say whether a law applies to you.">
        <div className={v.chips} role="group" aria-label="Regulatory change filters">
          <Select aria-label="Jurisdiction" value={jur} onChange={(_e, d) => setJur(d.value)}>
            <option value="">Every jurisdiction</option>
            {props.jurisdictions.map((j) => <option key={j} value={j}>{j}</option>)}
          </Select>
          {props.sectors.length > 0 && (
            <Select aria-label="Sector" value={sector} onChange={(_e, d) => setSector(d.value)}>
              <option value="">Every sector</option>
              {props.sectors.map((c) => <option key={c} value={c}>{sectorLabel(c)}</option>)}
            </Select>
          )}
          <Select aria-label="Regulatory dates" value={when} onChange={(_e, d) => setWhen(d.value)}>
            <option value="range">{'This range (' + rangeLabel(props.range) + ')'}</option>
            <option value="past">Past dates</option>
            <option value="any">Any date</option>
          </Select>
        </div>
        {sector && <Caption1>A sector keeps its own items and the items with no sector, which apply to every sector.</Caption1>}
        <OutcomeItemList items={reg} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
          extra={(s) => (s.item.jurisdiction ? <Badge appearance="outline">{s.item.jurisdiction}</Badge> : null)}
          empty={<EmptyState title={'No regulatory change dated in ' + label + '.'}>Choose Past dates or Any date above to see the rest.</EmptyState>} />
      </ViewSection>
      <ChartAgenda items={all} range={props.range} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} idPrefix="agenda-obl" />
      <ViewSection title="Evidence of response">
        <DecisionLogSection />
      </ViewSection>
    </>
  );
}

function EstateView(props: ViewProps) {
  const m = props.model, label = rangeLabel(props.range);
  const day = (s: OutcomeItem) => toUtcDayMs(getSignalPlacementDate(s, props.todayMs)) || 0;
  const debt = m.items.filter((s) => s.outcomes.indexOf('est') >= 0 && s.openExposures > 0).sort((a, b) => day(a) - day(b));
  const coming = inRangeFor(m, 'est', props.range, props.todayMs);
  const bySol: Record<string, { name: string; changes: number; exposures: number; review: number }> = {};
  m.items.filter((s) => s.openExposures > 0).forEach((s) => s.item.solutionKeys.forEach((k) => {
    const name = props.solutionLabel[k];
    if (!name) return;
    const r = bySol[k] || (bySol[k] = { name, changes: 0, exposures: 0, review: 0 });
    r.changes += 1; r.exposures += s.openExposures; r.review += s.newExposures > 0 ? 1 : 0;
  }));
  const sols = Object.keys(bySol).map((k) => bySol[k]).sort((a, b) => b.review - a.review || b.changes - a.changes || a.name.localeCompare(b.name));
  return (
    <>
      <CountTiles tiles={[
        { label: 'Exposures on a retirement path', value: debt.reduce((a, s) => a + s.openExposures, 0), sub: 'open, whatever the date' },
        { label: 'Breaking or retiring', value: coming.length, sub: label },
        { label: 'Solutions touched', value: sols.length, sub: 'by changes with open exposures' },
      ]} />
      <ViewSection title={'Technical debt (' + debt.length + ')'} note="Breaking and retiring changes that touch your estate, shown while their exposures are open. Retiring, updating or merging a solution waits for the tenant registry (ADR 0032).">
        <OutcomeItemList items={debt} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
          extra={(s) => <Badge appearance="outline">{s.openExposures + ' exposure' + (s.openExposures === 1 ? '' : 's')}</Badge>}
          empty={<EmptyState title="Nothing on a retirement path touches your estate.">Change Radar matches the estate again tonight.</EmptyState>} />
      </ViewSection>
      <ViewSection title={'Breaking or retiring (' + coming.length + ')'}>
        <OutcomeItemList items={coming} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
          empty={<EmptyState title={'Nothing breaking or retiring in ' + label + '.'}>Try a longer range.</EmptyState>} />
      </ViewSection>
      <ChartAgenda items={coming} range={props.range} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} idPrefix="agenda-est" />
      <ViewSection title={'By solution (' + sols.length + ')'}>
        {sols.length ? (
          <Table size="small" aria-label="Solutions touched by changes with open exposures">
            <TableHeader><TableRow><TableHeaderCell>Solution</TableHeaderCell><TableHeaderCell>Changes</TableHeaderCell><TableHeaderCell>Open exposures</TableHeaderCell><TableHeaderCell>Changes with exposures to review</TableHeaderCell></TableRow></TableHeader>
            <TableBody>{sols.map((r) => <TableRow key={r.name}><TableCell>{r.name}</TableCell><TableCell>{r.changes}</TableCell><TableCell>{r.exposures}</TableCell><TableCell>{r.review}</TableCell></TableRow>)}</TableBody>
          </Table>
        ) : <EmptyState title="No open exposure is in a named solution.">Assets outside a solution count in the lists above.</EmptyState>}
      </ViewSection>
    </>
  );
}

function ValueView(props: ViewProps & { costFirst: boolean }) {
  const v = useViewStyles();
  const all = inRangeFor(props.model, 'val', props.range, props.todayMs), label = rangeLabel(props.range);
  const opp = all.filter((s) => s.nature === 'new_capability');
  const cost = props.model.items.filter((s) => (s.nature === 'licensing' || s.theme === 'Copilot Credits and consumption') && inOutcomeWindow(s, props.range, props.todayMs))
    .sort((a, b) => (toUtcDayMs(getSignalPlacementDate(a, props.todayMs)) || 0) - (toUtcDayMs(getSignalPlacementDate(b, props.todayMs)) || 0));
  const themes: Record<string, OutcomeItem[]> = {};
  opp.forEach((s) => { const k = s.theme || 'Not themed'; (themes[k] = themes[k] || []).push(s); });
  const order = Object.keys(themes).sort((a, b) => themes[b].length - themes[a].length || a.localeCompare(b));
  const oppBlock = (
    <ViewSection key="opp" title={'Opportunities (' + opp.length + ')'} note="New capabilities rated as an opportunity, grouped by theme. The opportunity text on each change is an AI assessment, not fact. Figures belong to the value and FinOps modules, not to Change Radar.">
      {order.length ? order.map((th) => (
        <div key={th} className={v.list}>
          <Text weight="semibold">{th + ' (' + themes[th].length + ')'}</Text>
          <OutcomeItemList items={themes[th]} limit={4} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} empty={null} />
        </div>
      )) : <EmptyState title={'No opportunities in ' + label + '.'}>Try 12 months.</EmptyState>}
    </ViewSection>
  );
  const costBlock = (
    <ViewSection key="cost" title={'Cost watch (' + cost.length + ')'} note="Licensing, credits and capacity changes. Whether a cost rises or falls needs a rating change, planned for later.">
      <OutcomeItemList items={cost} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
        empty={<EmptyState title={'No licensing or credit changes in ' + label + '.'}>Try 12 months.</EmptyState>} />
    </ViewSection>
  );
  return <>{props.costFirst ? [costBlock, oppBlock] : [oppBlock, costBlock]}<ChartAgenda items={all} range={props.range} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} idPrefix="agenda-val" /></>;
}

const RESOURCING: Array<[string, string]> = [['Build', 'grow our own people'], ['Buy', 'hire, or buy a product'], ['Borrow', 'a partner or contractor'], ['Bot', 'automate it'], ['Defer', 'accept the risk for now']];
function CapabilityView(props: ViewProps) {
  const v = useViewStyles();
  const m = props.model, label = rangeLabel(props.range);
  const inRange = m.items.filter((s) => inOutcomeWindow(s, props.range, props.todayMs));
  const names: string[] = [];
  m.map.forEach((r) => { if (names.indexOf(r.capability) < 0) names.push(r.capability); });
  const needs = names.map((c) => {
    const rows = m.map.filter((r) => r.capability === c);
    const its = inRange.filter((s) => getCapabilityNeeds(s, rows).length > 0).sort((a, b) => (toUtcDayMs(getSignalPlacementDate(a, props.todayMs)) || 0) - (toUtcDayMs(getSignalPlacementDate(b, props.todayMs)) || 0));
    return { c, kind: rows[0].kind, why: rows.map((r) => r.description).filter((x) => !!x)[0] || '', its };
  }).filter((n) => n.its.length > 0).sort((a, b) => b.its.length - a.its.length);
  const capItems = inRange.filter((s) => getCapabilityNeeds(s, m.map).length > 0).sort((a, b) => (toUtcDayMs(getSignalPlacementDate(a, props.todayMs)) || 0) - (toUtcDayMs(getSignalPlacementDate(b, props.todayMs)) || 0));
  return (
    <>
    <ViewSection title={'Capability needs (' + needs.length + ')'} note={'Suggested by the changes coming in ' + label + ', from the capability map (an editable setting): which changes point at a capability, not a finding that you lack it.'}>
      {needs.length ? needs.map((n) => (
        <Card key={n.c} appearance="outline">
          <div className={v.sectionHead}>
            <Text weight="semibold">{n.c}</Text>
            <Badge appearance="outline" color={n.kind === 'benefit' ? 'success' : 'warning'}>{n.kind === 'benefit' ? 'To benefit' : 'To cope'}</Badge>
            <Caption1>{n.its.length + ' change' + (n.its.length === 1 ? '' : 's') + ' point here · next ' + dayCounter(getSignalPlacementDate(n.its[0], props.todayMs), props.todayMs).text}</Caption1>
          </div>
          {n.why && <Caption1>{n.why}</Caption1>}
          <ul className={v.list} style={{ margin: 0, paddingLeft: tokens.spacingHorizontalL }}>
            {n.its.slice(0, 3).map((s) => <li key={s.id}><Link as="button" className={v.title} onClick={() => props.onOpen(s.id)}>{cut(s.title, 120)}</Link></li>)}
          </ul>
          <div className={v.chips} role="group" aria-label={'Resourcing for ' + n.c + ', not recorded yet'}>
            <Caption1>Resourcing:</Caption1>
            {RESOURCING.map(([r, why]) => <Button key={r} size="small" disabled title={why}>{r}</Button>)}
            <Caption1>not recorded yet</Caption1>
          </div>
        </Card>
      )) : <EmptyState title={'No capability needs in ' + label + '.'}>Try 12 months.</EmptyState>}
    </ViewSection>
    <ChartAgenda items={capItems} range={props.range} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} idPrefix="agenda-cap" />
    </>
  );
}

const AUDIENCE_GROUPS = ['End users', 'Makers', 'Admins and others'];
function AdoptionView(props: ViewProps) {
  const all = inRangeFor(props.model, 'ado', props.range, props.todayMs), label = rangeLabel(props.range);
  return (
    <>
      <CountTiles tiles={AUDIENCE_GROUPS.map((g) => ({ label: g, value: all.filter((s) => getAudienceGroup(s) === g).length, sub: label }))} />
      <ViewSection title={'New capabilities reaching people (' + all.length + ')'} note="Enablement (comms, training, champions) is owned by people. Change Radar doesn't record its status yet.">
        <OutcomeItemList items={all} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
          extra={(s) => <Badge appearance="outline" color="informative">{getAudienceGroup(s)}</Badge>}
          empty={<EmptyState title={'Nothing new reaches people in ' + label + '.'}>Try a longer range.</EmptyState>} />
      </ViewSection>
      <ChartAgenda items={all} range={props.range} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} idPrefix="agenda-ado" />
      <ViewSection title="Are people using it?">
        <EmptyState title="Needs usage data.">Adoption after release needs telemetry Change Radar doesn't read today, such as maker and agent usage from the admin centre. Once connected, each capability can show its use 30 and 90 days after release.</EmptyState>
      </ViewSection>
    </>
  );
}

// ADR 0029 patterns in the outcome views: M1 (cards or a table, one switch for every list, remembered per browser) and M3
// (Chart + agenda: a column per week or month, stacked by rating, selecting a column lists its changes).

const LIST_MODE_STORE = 'crdr.radarHome.listMode';
const ListModeContext = React.createContext<'cards' | 'table'>('cards');
function readListMode(): 'cards' | 'table' {
  try { return window.localStorage.getItem(LIST_MODE_STORE) === 'table' ? 'table' : 'cards'; } catch (_e) { return 'cards'; }
}
function writeListMode(value: 'cards' | 'table') {
  try { window.localStorage.setItem(LIST_MODE_STORE, value); } catch (_e) { /* storage unavailable: the choice lasts this visit only */ }
}

function ItemTable(props: { items: OutcomeItem[]; todayMs: number; solutionLabel: Record<string, string>; onOpen: (id: string) => void; extra?: (s: OutcomeItem) => React.ReactNode }) {
  const v = useViewStyles();
  return (
    <Table size="small" aria-label="Changes">
      <TableHeader>
        <TableRow>
          <TableHeaderCell>When</TableHeaderCell>
          <TableHeaderCell>Change</TableHeaderCell>
          <TableHeaderCell>Rating</TableHeaderCell>
          <TableHeaderCell>Notes</TableHeaderCell>
        </TableRow>
      </TableHeader>
      <TableBody>
        {props.items.map((s) => {
          const regulatory = s.nature === 'regulatory', rating = regulatory ? '' : s.item.impact.impact, when = dayCounter(getSignalPlacementDate(s, props.todayMs), props.todayMs);
          const sols = s.item.solutionKeys.map((k) => props.solutionLabel[k]).filter((x) => !!x);
          return (
            <TableRow key={s.id}>
              <TableCell style={{ borderLeft: '4px solid ' + (RATING_EDGE[rating] || tokens.colorNeutralStroke1) }}>
                <div className={v.when}><span>{getSignalPlacementDate(s, props.todayMs) ? formatDisplayDate(getSignalPlacementDate(s, props.todayMs)) : 'No date'}</span><span className={when.soon ? v.soon : v.later}>{when.text}</span></div>
              </TableCell>
              <TableCell>
                <div className={v.body}>
                  <Link as="button" className={v.title} onClick={() => props.onOpen(s.id)}>{cut(s.title, 160)}</Link>
                  <span className={v.meta}>{[s.item.ref, sols.slice(0, 3).join(', ')].filter((x) => !!x).join(' · ')}</span>
                  {s.sameAs.map((line) => <span key={line} className={v.meta}>{'⧉ ' + line}</span>)}
                </div>
              </TableCell>
              <TableCell>{regulatory ? 'For awareness' : (RATING_LABEL[rating] || 'Not rated') + (BASIS_LABEL[s.item.impact.basis] ? ' · ' + BASIS_LABEL[s.item.impact.basis] : '')}</TableCell>
              <TableCell>
                <div className={v.chips}>
                  {s.newExposures > 0 && <Badge appearance="outline" color="warning">{s.newExposures + ' to review'}</Badge>}
                  {s.actionRequired && <Badge appearance="filled" color="danger">Action</Badge>}
                  <WhoActsChips i={s.item} />
                  {props.extra ? props.extra(s) : null}
                </div>
                <ReviewLine s={s} />
                <ReviewActions s={s} />
              </TableCell>
            </TableRow>
          );
        })}
      </TableBody>
    </Table>
  );
}

const AGENDA_MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
function agendaLabel(binMs: number, granularity: TimelineGranularity, long: boolean): string {
  const d = new Date(binMs);
  if (granularity === 'month') return (long ? ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][d.getUTCMonth()] : AGENDA_MONTHS[d.getUTCMonth()]) + ' ' + d.getUTCFullYear();
  return (long ? 'Week of ' : '') + d.getUTCDate() + ' ' + AGENDA_MONTHS[d.getUTCMonth()];
}
const STACK_ORDER = ['critical', 'high', 'medium', 'low', 'other'];
const STACK_LABEL: Record<string, string> = { critical: 'Critical', high: 'High', medium: 'Medium', low: 'Low', other: 'No impact, not rated or for awareness' };
function stackKey(s: OutcomeItem): string {
  const r = s.nature === 'regulatory' ? '' : s.item.impact.impact;
  return RATING_EDGE[r] ? r : 'other';
}

function ChartAgenda(props: { items: OutcomeItem[]; range: string; todayMs: number; solutionLabel: Record<string, string>; onOpen: (id: string) => void; idPrefix: string }) {
  const v = useViewStyles();
  const [selected, setSelected] = React.useState<number | null>(null);
  const [all, setAll] = React.useState(false);
  const [asMatrix, setAsMatrix] = React.useState(false);
  const [cell, setCell] = React.useState<MatrixCell | null>(null);
  const { granularity, bins } = getAgendaBins(props.range, props.todayMs);
  // The priority matrix (ADR 0030: kept as an option under Chart + agenda): rating by time to land, the classic grid.
  const matrixCells: Record<string, Item[]> = {};
  const byId: Record<string, OutcomeItem> = {};
  props.items.forEach((s) => {
    byId[s.id] = s;
    const key = impactRow(s.item.impact.impact) + '|' + getTimeBucket(getSignalPlacementDate(s, props.todayMs), props.todayMs);
    (matrixCells[key] = matrixCells[key] || []).push(s.item);
  });
  const cellItems = cell ? (matrixCells[cell.row + '|' + cell.col] || []).map((i) => byId[i.id]).filter((s) => !!s) : [];
  const groups: Record<number, OutcomeItem[]> = {};
  bins.forEach((b) => { groups[b] = []; });
  props.items.forEach((s) => {
    const d = toUtcDayMs(getSignalPlacementDate(s, props.todayMs));
    if (d === null) return;
    const b = getAgendaItemBin(d, props.range, props.todayMs);
    if (groups[b]) groups[b].push(s);
  });
  const max = Math.max(1, ...bins.map((b) => groups[b].length));
  const W = 640, H = 150, top = 16, bottom = 22, gap = 4, colW = (W - gap * (bins.length - 1)) / bins.length;
  const colour = (k: string) => RATING_EDGE[k] || tokens.colorNeutralStroke1;
  const mix = (its: OutcomeItem[]) => STACK_ORDER.map((k) => [k, its.filter((s) => stackKey(s) === k).length] as [string, number]).filter(([, n]) => n > 0)
    .map(([k, n]) => n + ' ' + (k === 'other' ? 'other' : STACK_LABEL[k])).join(' · ');
  const shown = all ? bins.filter((b) => groups[b].length) : selected !== null ? [selected] : [];
  return (
    <ViewSection title={'What lands when (' + props.items.length + ')'} note={'This outcome’s changes ' + rangeLabel(props.range) + (asMatrix ? ', by rating and time to land. Select a count to list its changes.' : ', by ' + granularity + ', stacked by rating. Select a column to list its changes.')}>
      <div className={v.chips} role="group" aria-label="Show what lands when as">
        <ToggleButton size="small" checked={!asMatrix} aria-pressed={!asMatrix} onClick={() => { setAsMatrix(false); setCell(null); }}>Chart</ToggleButton>
        <ToggleButton size="small" checked={asMatrix} aria-pressed={asMatrix} onClick={() => { setAsMatrix(true); setSelected(null); setAll(false); }}>Matrix</ToggleButton>
      </div>
      {asMatrix && (
        <>
          <MatrixGrid cells={matrixCells} selected={cell} onSelect={setCell} />
          {cell && (
            <div className={v.list}>
              <Text weight="semibold">{(MATRIX_ROWS.filter((r) => r.key === cell.row)[0] || { label: cell.row }).label + ', ' + (BUCKETS.filter((b) => b.key === cell.col)[0] || { label: cell.col }).label.toLowerCase() + ' (' + cellItems.length + ')'}</Text>
              <OutcomeItemList items={cellItems} limit={8} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen} empty={<EmptyState title="Nothing in this cell.">Select another count.</EmptyState>} />
            </div>
          )}
        </>
      )}
      {!asMatrix && <>
      <svg viewBox={'0 0 ' + W + ' ' + H} style={{ width: '100%', height: 'auto', display: 'block' }} role="group" aria-label={'Changes by ' + granularity}>
        {bins.map((b, i) => {
          const x = i * (colW + gap), its = groups[b];
          let y = H - bottom;
          const label = agendaLabel(b, granularity, true) + ': ' + its.length + ' change' + (its.length === 1 ? '' : 's') + (its.length ? ' (' + mix(its) + ')' : '');
          return (
            <g key={b} role="button" tabIndex={0} aria-label={label} aria-pressed={selected === b} style={{ cursor: 'pointer' }}
              onClick={() => { setAll(false); setSelected(selected === b ? null : b); }}
              onKeyDown={(e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); setAll(false); setSelected(selected === b ? null : b); } }}>
              <title>{label}</title>
              <rect x={x} y={top} width={colW} height={H - top - bottom} fill={selected === b ? tokens.colorBrandBackground2 : 'transparent'} />
              {STACK_ORDER.map((k) => {
                const n = its.filter((s) => stackKey(s) === k).length;
                if (!n) return null;
                const h = ((H - top - bottom) * n) / max;
                y -= h;
                return <rect key={k} x={x + 2} y={y} width={Math.max(1, colW - 4)} height={Math.max(1, h - 1)} rx={2} fill={colour(k)} />;
              })}
              {its.length > 0 && <text x={x + colW / 2} y={y - 3} textAnchor="middle" fontSize={11} fontWeight={600} fill={tokens.colorNeutralForeground1}>{its.length}</text>}
              {(bins.length <= 14 || i % 2 === 0) && <text x={x + colW / 2} y={H - 6} textAnchor="middle" fontSize={10.5} fill={tokens.colorNeutralForeground3}>{agendaLabel(b, granularity, false)}</text>}
            </g>
          );
        })}
      </svg>
      <div className={v.chips}>
        {STACK_ORDER.map((k) => <Caption1 key={k}><span style={{ display: 'inline-block', width: 10, height: 10, borderRadius: 2, marginRight: 4, backgroundColor: colour(k) }} />{STACK_LABEL[k]}</Caption1>)}
        <Button size="small" appearance="subtle" onClick={() => { setSelected(null); setAll(!all); }}>{all ? 'Hide the list' : 'Show every ' + granularity}</Button>
      </div>
      </>}
      {!asMatrix && shown.map((b) => (
        <div key={b} id={props.idPrefix + '-' + b} className={v.list}>
          <Text weight="semibold">{agendaLabel(b, granularity, true) + ' (' + groups[b].length + ')'}</Text>
          {groups[b].length > 0 && <Caption1>{mix(groups[b])}</Caption1>}
          <OutcomeItemList items={groups[b]} limit={5} todayMs={props.todayMs} solutionLabel={props.solutionLabel} onOpen={props.onOpen}
            empty={<EmptyState title={'Nothing lands in this ' + granularity + '.'}>Select another column.</EmptyState>} />
        </div>
      ))}
    </ViewSection>
  );
}

function PageBody(props: GeneratedComponentProps) {
  const { dataApi } = props;
  const styles = useStyles();
  const dataReady = !!dataApi;
  const [reloadKey, setReloadKey] = React.useState(0);
  const [{ bundle, loading, error }, setData] = React.useState<{ bundle: RawBundle | null; loading: boolean; error: PageErrorView | null }>(() => {
    const cached = winAny[CACHE_KEY] as RawBundle | undefined;
    return { bundle: cached ?? null, loading: cached === undefined, error: null };
  });
  const [navError, setNavError] = React.useState<PageErrorView | null>(null);
  const [filters, setFilters] = React.useState<Filters>(EMPTY_FILTERS);
  const [expanded, setExpanded] = React.useState<Record<string, boolean>>({});
  const [timelineAsList, setTimelineAsList] = React.useState(false);
  const [estateBySolution, setEstateBySolution] = React.useState(false);
  const [patternsShowOlder, setPatternsShowOlder] = React.useState(false);
  const [regulatoryShowOlder, setRegulatoryShowOlder] = React.useState(false);
  const [regulatoryJurisdiction, setRegulatoryJurisdiction] = React.useState('');
  const [regulatoryTimeFrame, setRegulatoryTimeFrame] = React.useState('');
  const [regulatorySector, setRegulatorySector] = React.useState('');
  const [collapsed, setCollapsed] = React.useState<Record<string, boolean>>(() => readCollapsed());
  const toggleSection = (id: string) => setCollapsed((prev) => { const next = { ...prev, [id]: !prev[id] }; writeCollapsed(next); return next; });
  const setAllSections = (value: boolean) => {
    const next: Record<string, boolean> = {};
    SECTION_IDS.forEach((id) => { next[id] = value; });
    writeCollapsed(next);
    setCollapsed(next);
  };
  const [timelinePreset, setTimelinePreset] = React.useState<TimelinePreset>('next90');
  const [timelineCell, setTimelineCell] = React.useState<TimelineCell | null>(null);
  const [matrixCell, setMatrixCell] = React.useState<MatrixCell | null>(null);
  const todayMs = React.useMemo(() => utcTodayMs(), [reloadKey]);

  function reload() {
    delete winAny[CACHE_KEY];
    delete winAny[INFLIGHT_KEY];
    setData({ bundle: null, loading: true, error: null });
    setReloadKey((k) => k + 1);
  }

  // Demo data switch (Simon 2026-11-24): writes crdr_config demo_data after a confirmation. Dataverse decides who may:
  // the Change Radar Admin role (and System Administrator) can write settings, the User role can't (install test,
  // Test-UserRole), so a refused write is explained rather than guessed from roles in the page.
  const [demoAsk, setDemoAsk] = React.useState<boolean | null>(null); // the state the person asked for, awaiting confirmation
  const [demoSaving, setDemoSaving] = React.useState(false);
  const [demoNote, setDemoNote] = React.useState<{ intent: 'success' | 'warning' | 'error'; text: string } | null>(null);
  // Outcome views (release plan 0.5.0): the persona is remembered per browser and sets the landing view and time range.
  const [persona, setPersona] = React.useState<string>(() => readPersona());
  const [view, setView] = React.useState<string>(() => getPersonaDefaults(readPersona()).lands);
  const [range, setRange] = React.useState<string>(() => getPersonaDefaults(readPersona()).time);
  const choosePersona = (p: string) => { const d = getPersonaDefaults(p); writePersona(p); setPersona(p); setRange(d.time); setView(d.lands); };
  const o = useOutcomeStyles();
  const [listMode, setListMode] = React.useState<'cards' | 'table'>(() => readListMode());
  const chooseListMode = (m: 'cards' | 'table') => { writeListMode(m); setListMode(m); };
  async function saveDemo(on: boolean) {
    if (!bundle) return;
    const value = demoDataValue(on);
    setDemoSaving(true);
    setDemoNote(null);
    try {
      let id = bundle.demoConfigId;
      if (id) {
        // WritableTableRow lists every writable column as required; a partial row still checks names and types.
        const patch: Partial<WritableTableRow<crdr_config>> = { crdr_value: value };
        await dataApi.updateRow('crdr_config', id, patch as WritableTableRow<crdr_config>);
      } else {
        const row: Partial<WritableTableRow<crdr_config>> = { crdr_key: 'demo_data', crdr_value: value };
        const created = await dataApi.createRow('crdr_config', row as WritableTableRow<crdr_config>);
        id = String(created);
      }
      const next: RawBundle = { ...bundle, demoData: value, demoConfigId: id };
      winAny[CACHE_KEY] = next;
      setData({ bundle: next, loading: false, error: null });
      setDemoNote({ intent: 'success', text: on
        ? 'Demo data is on: this page now shows the demo organisation instead of your live estate. The nightly runs include it again.'
        : 'Demo data is off: this page shows your live estate, and the nightly runs leave the demo organisation out. Nothing was deleted.' });
    } catch (reason) {
      const detail = (() => { try { return JSON.stringify(reason) + String(reason); } catch (_e) { return String(reason); } })().toLowerCase();
      const refused = detail.indexOf('privilege') >= 0 || detail.indexOf('403') >= 0 || detail.indexOf('0x80040220') >= 0 || detail.indexOf('access') >= 0;
      setDemoNote(refused
        ? { intent: 'error', text: 'Only Change Radar admins can switch demo data. Nothing was changed.' }
        : { intent: 'error', text: 'Demo data could not be switched. Nothing was changed; refresh and try again.' });
    } finally {
      setDemoSaving(false);
      setDemoAsk(null);
    }
  }

  React.useEffect(() => {
    if (!dataReady) return;
    const cached = winAny[CACHE_KEY] as RawBundle | undefined;
    if (cached !== undefined) {
      if (bundle !== cached) setData({ bundle: cached, loading: false, error: null });
      return;
    }
    let cancelled = false;
    let inflight = winAny[INFLIGHT_KEY] as Promise<RawBundle> | undefined;
    if (!inflight) {
      inflight = loadBundle(dataApi)
        .then((b) => {
          winAny[CACHE_KEY] = b;
          return b;
        })
        .finally(() => { if (winAny[INFLIGHT_KEY] === inflight) delete winAny[INFLIGHT_KEY]; });
      winAny[INFLIGHT_KEY] = inflight;
    }
    inflight
      .then((b) => { if (!cancelled) setData({ bundle: b, loading: false, error: null }); })
      .catch((failure: { operation?: string; reason?: unknown }) => {
        if (cancelled) return;
        const operation = failure && failure.operation ? failure.operation : 'loadRadar';
        const reason = failure && 'reason' in failure ? failure.reason : failure;
        setData({ bundle: null, loading: false, error: reportPageError(PAGE_NAME, operation, undefined, reason, 'read', reload) });
      });
    return () => { cancelled = true; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [dataReady, reloadKey]);

  // Signals with their live assessment and effective impact.
  const model = React.useMemo(() => {
    const empty = { items: [] as Item[], regulatory: [] as Item[], jurisdictions: [] as string[], sectors: [] as string[], feedInfo: {} as Record<string, FeedInfo>, incidents: [] as Item[], all: [] as Item[], estateLive: [] as EstateEntry[], estateDemo: [] as EstateEntry[], tier: '', tierNote: '', products: [] as string[], solutionOptions: [] as SolutionOption[], assetGroups: {} as Record<string, string[]>, demoOn: true, showingDemo: false };
    if (!bundle) return empty;
    const assessmentsBySignal: Record<string, AssessmentView[]> = {};
    bundle.assessments.forEach((row) => {
      const sid = lookupId(row, '_crdr_signal_value', 'crdr_signal');
      if (!sid) return;
      (assessmentsBySignal[sid] = assessmentsBySignal[sid] || []).push(toAssessmentView(row));
    });
    const latestFor = (sid: string, source: number): AssessmentView | null => {
      const list = (assessmentsBySignal[sid] || []).filter((a) => a.source === source);
      if (list.length === 0) return null;
      return list.slice().sort((a, b) => b.assessedOn - a.assessedOn)[0];
    };
    // Solutions (ADR 0020): each exposed asset's group keys (source|unique name, or source|catch-all), then each
    // signal's keys from its open exposures. An environment has Dataverse detail when it has any solution row.
    const solutionInfo: Record<string, { source: number; uniquename: string; label: string; microsoft: boolean }> = {};
    const detailEnvs: string[] = [];
    // demo_data off (ADR 0022): synthetic exposures and solutions are left out of every section; nothing is deleted.
    const demoOn = isDemoDataOn(bundle.demoData);
    // One estate at a time (Simon 2026-11-24, 'Demo replaces live'): the demo organisation while demo data is on, the live
    // estate while it's off. Every rating, exposure, solution and asset below is that estate's, so the tiles, headline,
    // matrix, timeline and lists all follow the switch, and live and synthetic are never mixed (CLAUDE.md).
    const shownSource = estateShown(bundle.demoData, bundle.hasDemoData) === 'synthetic' ? ASSET_SOURCE_SYNTHETIC : ASSET_SOURCE_LIVE;
    const sourceOfRow = (row: unknown): number => { const v = Number((row as Record<string, unknown>).crdr_source); return isNaN(v) ? ASSET_SOURCE_LIVE : v; };
    // The live view keeps fixture (test) assets in their own table, as before; the demo view is the demo organisation only.
    const visible = (src: number): boolean => (shownSource === ASSET_SOURCE_SYNTHETIC ? src === ASSET_SOURCE_SYNTHETIC : src !== ASSET_SOURCE_SYNTHETIC);
    const exposures = bundle.exposures.filter((e) => visible(sourceOfRow(e)));
    (bundle.solutions || []).filter((row) => visible(sourceOfRow(row))).forEach((row) => {
      const r = row as unknown as Record<string, unknown>;
      const src = Number(r.crdr_source);
      const source = isNaN(src) ? ASSET_SOURCE_LIVE : src;
      const key = source + '|' + textOf(r.crdr_uniquename);
      solutionInfo[textOf(r.crdr_solutionid).toLowerCase()] = { source, uniquename: key, label: textOf(r.crdr_name) || textOf(r.crdr_uniquename), microsoft: isTrue(r.crdr_microsoft) };
      const env = textOf(r.crdr_environmentid).toLowerCase();
      if (env && detailEnvs.indexOf(env) < 0) detailEnvs.push(env);
    });
    const memberships: SolMember[] = [];
    (bundle.members || []).forEach((row) => {
      const aid = lookupId(row, '_crdr_asset_value', 'crdr_asset');
      const s = solutionInfo[lookupId(row, '_crdr_solution_value', 'crdr_solution') || ''];
      if (aid && s) memberships.push({ assetid: aid, uniquename: s.uniquename, displayname: s.label, microsoft: s.microsoft });
    });
    const exposedAssets = bundle.assets.map((a) => {
      const r = a as unknown as Record<string, unknown>;
      const src = Number(r.crdr_source);
      return { assetid: textOf(r.crdr_assetid).toLowerCase(), environmentid: textOf(r.crdr_environmentid).toLowerCase(), source: isNaN(src) ? ASSET_SOURCE_LIVE : src };
    }).filter((a) => visible(a.source));
    // Demo data is generated with its solutions, so a demo environment is always known: an asset there with none is
    // "not in a solution", never "not known".
    exposedAssets.forEach((a) => { if (a.source !== ASSET_SOURCE_LIVE && a.environmentid && detailEnvs.indexOf(a.environmentid) < 0) detailEnvs.push(a.environmentid); });
    const rawGroups = getSolutionGroups(exposedAssets, memberships, detailEnvs);
    const assetSource: Record<string, number> = {};
    exposedAssets.forEach((a) => { assetSource[a.assetid] = a.source; });
    const assetGroups: Record<string, string[]> = {};
    Object.keys(rawGroups).forEach((aid) => {
      assetGroups[aid] = rawGroups[aid].map((g) => (g === NOT_IN_SOLUTION || g === SOLUTION_NOT_KNOWN ? assetSource[aid] + '|' + g : g));
    });
    const signalSolutions: Record<string, Record<string, true>> = {};
    exposures.forEach((e) => {
      const sid = lookupId(e, '_crdr_signal_value', 'crdr_signal');
      const aid = lookupId(e, '_crdr_asset_value', 'crdr_asset');
      if (!sid || !aid || !assetGroups[aid]) return;
      const set = (signalSolutions[sid] = signalSolutions[sid] || {});
      assetGroups[aid].forEach((k) => { set[k] = true; });
    });
    const optionByKey: Record<string, SolutionOption> = {};
    Object.keys(solutionInfo).forEach((id) => {
      const s = solutionInfo[id];
      if (!optionByKey[s.uniquename]) optionByKey[s.uniquename] = { key: s.uniquename, source: s.source, uniquename: s.uniquename.slice(s.uniquename.indexOf('|') + 1), label: s.label, microsoft: s.microsoft, catchAll: false };
    });
    Object.keys(assetGroups).forEach((aid) => assetGroups[aid].forEach((k) => {
      const name = k.slice(k.indexOf('|') + 1);
      if (!optionByKey[k] && (name === NOT_IN_SOLUTION || name === SOLUTION_NOT_KNOWN)) {
        optionByKey[k] = { key: k, source: assetSource[aid], uniquename: name, label: name === NOT_IN_SOLUTION ? 'Not in a solution' : 'Solution not known', microsoft: false, catchAll: true };
      }
    }));
    const solutionOptions = Object.keys(optionByKey).map((k) => optionByKey[k]).sort((a, b) =>
      (a.source === ASSET_SOURCE_LIVE ? 0 : 1) - (b.source === ASSET_SOURCE_LIVE ? 0 : 1) || a.source - b.source
      || (a.catchAll ? 2 : a.microsoft ? 1 : 0) - (b.catchAll ? 2 : b.microsoft ? 1 : 0) || a.label.localeCompare(b.label));
    // Related signals per solution (Simon, 2026-11-24): shares a connector, capability, model, setting, harness or
    // authentication mode with any component of the solution, and doesn't already affect it.
    const assetFpRows = (bundle.assetFps || []).map((row) => {
      const r = row as unknown as Record<string, unknown>;
      return { assetid: lookupId(row, '_crdr_asset_value', 'crdr_asset') || '', facet: FACET_CODES[Number(r.crdr_facet)] || '', value: textOf(r.crdr_value) };
    });
    const signalFpRows = (bundle.signalFps || []).map((row) => {
      const r = row as unknown as Record<string, unknown>;
      return { signal: lookupId(row, '_crdr_signal_value', 'crdr_signal') || '', facet: FACET_CODES[Number(r.crdr_facet)] || '', value: textOf(r.crdr_value), status: 'accepted' };
    });
    const relatedBySignal: Record<string, Record<string, string[]>> = {};
    solutionOptions.filter((o) => !o.catchAll).forEach((o) => {
      const solAssets = memberships.filter((m) => m.uniquename === o.key).map((m) => m.assetid);
      if (solAssets.length === 0) return;
      const affects = Object.keys(signalSolutions).filter((sid) => signalSolutions[sid][o.key]);
      getRelatedSignals(solAssets, assetFpRows, signalFpRows, affects, RELATED_FACETS).forEach((rel) => {
        (relatedBySignal[rel.signal] = relatedBySignal[rel.signal] || {})[o.key] = rel.links;
      });
    });

    const all: Item[] = bundle.signals.map((row) => {
      const r = row as unknown as Record<string, unknown>;
      const id = textOf(r.crdr_signalid).toLowerCase();
      const live = latestFor(id, shownSource); // the shown estate's rating (live, or the demo organisation's)
      const productsText = textOf(r.crdr_products);
      const base = {
        id,
        ref: textOf(r.crdr_externalid),
        title: textOf(r.crdr_title),
        summary: stripHtml(textOf(r.crdr_summary)),
        products: splitProducts(productsText),
        productsText,
        source: codeOf(r.crdr_source, SOURCE_CODES) || 'manual',
        horizon: codeOf(r.crdr_horizon, HORIZON_CODES),
        keyDate: toDayString(r.crdr_keydate),
        textDate: toDayString(r.crdr_textdate),
        dateLabel: textOf(r.crdr_datelabel),
        actionRequired: isTrue(r.crdr_actionrequired),
        genericImpact: codeOf(r.crdr_genericimpact, IMPACT_CODES),
        nature: codeOf(r.crdr_nature, NATURE_CODES),
        jurisdiction: textOf(r.crdr_jurisdiction),
        sectors: textOf(r.crdr_sectors),
        feedId: lookupId(row, '_crdr_feed_value', 'crdr_feed'),
        impactType: codeOf(r.crdr_impacttype, IMPACT_TYPE_CODES),
        risk: textOf(r.crdr_risk),
        opportunity: textOf(r.crdr_opportunity),
        audience: textOf(r.crdr_audience),
        whoActs: textOf(r.crdr_whoacts),
        plannerTaskId: textOf(r.crdr_plannertaskid),
        theme: textOf(r.crdr_theme) || null,
        watched: isTrue(r.crdr_watched),
        confidence: textOf(r.crdr_ratingconfidence),
        url: textOf(r.crdr_url),
        live,
      };
      return { ...base, impact: getItemImpact(base, live), solutionKeys: Object.keys(signalSolutions[id] || {}), related: relatedBySignal[id] || {} };
    });
    // Regulatory signals (ADR 0028) are unrated and say nothing about the estate: only the Regulatory change section shows them.
    const items = all.filter((i) => i.source !== 'graph_health' && !isRegulatory(i));
    const regulatory = all.filter((i) => isRegulatory(i));
    const jurisdictions = Array.from(new Set(regulatory.map((i) => i.jurisdiction).filter((j) => !!j))).sort((a, b) => a.localeCompare(b));
    // Sector options come from the data, so a new register sector shows up without a page change.
    const sectors = Array.from(new Set(regulatory.flatMap((i) => i.sectors.split(',').map((c) => c.trim())).filter((c) => !!c))).sort((a, b) => sectorLabel(a).localeCompare(sectorLabel(b)));
    const feedInfo: Record<string, FeedInfo> = {};
    bundle.feeds.forEach((f) => {
      const r = f as unknown as Record<string, unknown>;
      let profile: Record<string, unknown> = {};
      try { profile = JSON.parse(textOf(r.crdr_profile) || '{}') as Record<string, unknown>; } catch (_e) { /* a profile that isn't JSON shows the feed name only */ }
      feedInfo[textOf(r.crdr_feedid).toLowerCase()] = { name: textOf(r.crdr_name), label: textOf(profile.label), attribution: textOf(profile.attribution) };
    });
    const incidents = all.filter((i) => i.source === 'graph_health' && i.horizon === 'now').sort(byDateThenTitle);
    const byId: Record<string, Item> = {};
    all.forEach((i) => { byId[i.id] = i; });

    // Estate: open exposures, grouped per signal (live) and per signal and source (demo); never mixed.
    const assetById: Record<string, AssetRow> = {};
    bundle.assets.forEach((a) => { assetById[textOf((a as unknown as Record<string, unknown>).crdr_assetid).toLowerCase()] = a; });
    const groups: Record<string, { item: Item; source: number; assets: Record<string, true> }> = {};
    exposures.forEach((e) => {
      const sid = lookupId(e, '_crdr_signal_value', 'crdr_signal');
      const item = sid ? byId[sid] : undefined;
      if (!item || item.source === 'graph_health' || isRegulatory(item)) return;
      const src = Number((e as unknown as Record<string, unknown>).crdr_source);
      const source = isNaN(src) ? ASSET_SOURCE_LIVE : src;
      const key = item.id + '|' + source;
      const g = (groups[key] = groups[key] || { item, source, assets: {} });
      const aid = lookupId(e, '_crdr_asset_value', 'crdr_asset');
      g.assets[aid || 'unknown:' + textOf((e as unknown as Record<string, unknown>).crdr_exposureid)] = true;
    });
    const toEntry = (key: string): EstateEntry => {
      const g = groups[key];
      const ids = Object.keys(g.assets);
      const types = ids.map((aid) => {
        const a = assetById[aid] as unknown as Record<string, unknown> | undefined;
        return a && textOf(a.crdr_resourcetype) ? textOf(a.crdr_resourcetype) : 'Unknown';
      });
      const envs = ids.map((aid) => {
        const a = assetById[aid] as unknown as Record<string, unknown> | undefined;
        const v = a ? Number(a.crdr_environmenttype) : NaN;
        return ENV_TYPE_LABELS[v] || 'Unknown';
      });
      const live = g.source === ASSET_SOURCE_LIVE;
      const assessment = live ? g.item.live : latestFor(g.item.id, g.source);
      const impact = live ? g.item.impact.impact : getItemImpact(g.item, assessment).impact;
      return {
        key,
        item: g.item,
        sourceLabel: ASSET_SOURCE_LABELS[g.source] || 'Unknown source',
        assetCount: ids.length,
        byType: countBy(types),
        byEnv: countBy(envs),
        assessment,
        impact,
        assetIds: ids,
        source: g.source,
      };
    };
    const byImpactThenDate = (a: EstateEntry, b: EstateEntry) => (IMPACT_RANK[b.impact] || 0) - (IMPACT_RANK[a.impact] || 0) || byDateThenTitle(a.item, b.item);
    const keys = Object.keys(groups);
    const estateLive = keys.filter((k) => groups[k].source === ASSET_SOURCE_LIVE).map(toEntry).sort(byImpactThenDate);
    const estateDemo = keys.filter((k) => groups[k].source !== ASSET_SOURCE_LIVE).map(toEntry).sort(byImpactThenDate);

    // Access tier: the latest run of each collector; the most limited first.
    const latestRun: Record<string, RunRow> = {};
    bundle.runs.forEach((run) => {
      const r = run as unknown as Record<string, unknown>;
      const c = textOf(r.crdr_collector) || 'unnamed collector';
      const prev = latestRun[c] as unknown as Record<string, unknown> | undefined;
      if (!prev || timeOf(r.crdr_startedon) > timeOf(prev.crdr_startedon)) latestRun[c] = run;
    });
    const tiers = Object.keys(latestRun).map((c) => ({ collector: c, tier: Number((latestRun[c] as unknown as Record<string, unknown>).crdr_accesstier) }));
    let tier = 'Access tier: unknown (no collection runs yet)';
    let tierNote = 'No collection has run yet, so coverage is unknown.';
    if (tiers.length > 0) {
      const distinct = Array.from(new Set(tiers.map((t) => t.tier)));
      if (distinct.length === 1) {
        tier = 'Access tier: ' + (TIER_LABELS[distinct[0]] || 'unknown');
        tierNote = TIER_MEANING[distinct[0]] || 'Coverage is unknown.';
      } else {
        tierNote = 'Coverage differs by collector, so some sources or parts of the estate are missing; the most limited is listed first.';
        tier = 'Access tiers: ' + tiers
          .slice()
          .sort((a, b) => (TIER_LIMIT_ORDER[a.tier] ?? 9) - (TIER_LIMIT_ORDER[b.tier] ?? 9) || a.collector.localeCompare(b.collector))
          .map((t) => t.collector + ' ' + (TIER_LABELS[t.tier] || 'unknown'))
          .join('; ');
      }
    }
    const products = Array.from(new Set(items.reduce((acc: string[], i) => acc.concat(i.products), []))).sort((a, b) => a.localeCompare(b));
    return { items, regulatory, jurisdictions, sectors, feedInfo, incidents, all, estateLive, estateDemo, tier, tierNote, products, solutionOptions, assetGroups, demoOn, showingDemo: shownSource === ASSET_SOURCE_SYNTHETIC };
  }, [bundle]);

  const summary = React.useMemo(() => getRadarSummary(model.all, todayMs), [model, todayMs]);

  const filtered = React.useMemo(
    () => model.items.filter((i) => passesTile(i, filters.tile, todayMs) && passesBar(i, filters)).sort(byDateThenTitle),
    [model, filters, todayMs],
  );
  const filteredIds = React.useMemo(() => {
    const ids: Record<string, true> = {};
    filtered.forEach((i) => { ids[i.id] = true; });
    return ids;
  }, [filtered]);

  const matrix = React.useMemo(() => {
    const cells: Record<string, Item[]> = {};
    filtered.forEach((i) => {
      const key = impactRow(i.impact.impact) + '|' + getTimeBucket(getSignalPlacementDate(i, todayMs), todayMs);
      (cells[key] = cells[key] || []).push(i);
    });
    return cells;
  }, [filtered, todayMs]);
  const matrixUndated = (matrix['high|nodate'] || []).length + (matrix['medium|nodate'] || []).length + (matrix['low|nodate'] || []).length + (matrix['none|nodate'] || []).length + (matrix['unrated|nodate'] || []).length;
  const matrixSelection = React.useMemo(() => {
    if (!matrixCell) return null;
    const list = (matrix[matrixCell.row + '|' + matrixCell.col] || []).slice()
      .sort((a, b) => (a.actionRequired === b.actionRequired ? byDateThenTitle(a, b) : a.actionRequired ? -1 : 1));
    if (list.length === 0) return null;
    const row = MATRIX_ROWS.filter((r) => r.key === matrixCell.row)[0];
    const col = BUCKETS.filter((b) => b.key === matrixCell.col)[0];
    return { label: (row ? row.label : matrixCell.row) + ' impact, ' + (col ? col.label : matrixCell.col), list };
  }, [matrixCell, matrix]);

  const patternItems = React.useMemo(() => filtered.filter((i) => inPatternWindow(getSignalPlacementDate(i, todayMs), todayMs, patternsShowOlder)), [filtered, todayMs, patternsShowOlder]);
  const patterns = React.useMemo(() => {
    const groups: Record<string, Item[]> = {};
    patternItems.forEach((i) => {
      const k = themeKey(i);
      (groups[k] = groups[k] || []).push(i);
    });
    return THEMES.concat([NOT_THEMED]).map((t) => ({ key: t, label: t === NOT_THEMED ? 'Not yet themed' : t, items: groups[t] || [] }));
  }, [patternItems]);

  const timeline = React.useMemo(() => {
    const w = getTimelineWindow(timelinePreset, todayMs);
    const bins = getTimelineBins(w);
    const shipped90From = todayMs - 90 * DAY_MS;
    let earlier = 0;
    let later = 0;
    let undated = 0;
    let shipped90 = 0;
    const points: TimelinePoint[] = [];
    filtered.forEach((i) => {
      const row = getTimelineRow(i, todayMs);
      if (row === 'none') return;
      const day = toUtcDayMs(getSignalPlacementDate(i, todayMs));
      if (day === null) { undated += 1; return; }
      if (row === 'shipped' && day >= shipped90From && day <= todayMs) shipped90 += 1;
      if (row === 'shipped' && timelinePreset !== 'past90') return;
      if (day < w.from) { earlier += 1; return; }
      if (day > w.to) { later += 1; return; }
      points.push({ id: i.id, title: i.title, ref: i.ref, row, day, action: i.actionRequired, impact: i.impact.impact });
    });
    const rows = (timelinePreset === 'past90' ? ['shipped', 'retiring', 'imminent'] : ['retiring', 'imminent', 'future'])
      .map((k) => TIMELINE_ROWS.filter((r) => r.key === k)[0]);
    return { points, bins, granularity: w.granularity, rows, earlier, later, undated, shipped90 };
  }, [filtered, todayMs, timelinePreset]);

  const timelineSelection = React.useMemo(() => {
    if (!timelineCell) return null;
    const list = timeline.points
      .filter((p) => p.row === timelineCell.row && getTimelineBin(p.day, timeline.granularity) === timelineCell.bin)
      .sort((a, b) => (a.action === b.action ? a.day - b.day || compareTitles(a.title, b.title) : a.action ? -1 : 1));
    if (list.length === 0) return null;
    const row = TIMELINE_ROWS.filter((r) => r.key === timelineCell.row)[0];
    return { label: (row ? row.label : timelineCell.row) + ', ' + binLongLabel(timelineCell.bin, timeline.granularity), list };
  }, [timelineCell, timeline]);

  const imminent = React.useMemo(() => filtered.filter((i) => i.horizon === 'now' || i.horizon === 'imminent'), [filtered]);
  // Regulatory change (ADR 0028): its own window and jurisdiction; the filter bar and tiles are about Microsoft's changes.
  const regulatoryItems = React.useMemo(
    () => getRegulatoryItems(model.regulatory, todayMs, regulatoryShowOlder, regulatoryJurisdiction, regulatoryTimeFrame, regulatorySector),
    [model, todayMs, regulatoryShowOlder, regulatoryJurisdiction, regulatoryTimeFrame, regulatorySector],
  );
  // The count the caption reads "N of" against: the jurisdiction and sector chosen, before the window and time frame.
  const regulatoryInJurisdiction = React.useMemo(
    () => model.regulatory.filter((i) => (!regulatoryJurisdiction || i.jurisdiction === regulatoryJurisdiction) && inRegulatorySector(i.sectors, regulatorySector)).length,
    [model, regulatoryJurisdiction, regulatorySector],
  );
  const estateLive = React.useMemo(() => model.estateLive.filter((e) => filteredIds[e.item.id]), [model, filteredIds]);
  const estateDemo = React.useMemo(() => model.estateDemo.filter((e) => filteredIds[e.item.id]), [model, filteredIds]);
  // By solution (ADR 0020): per-solution summary from the filtered estate, live and demo kept apart.
  const solutionView = React.useMemo(() => {
    const membership: SolMember[] = [];
    Object.keys(model.assetGroups).forEach((aid) => model.assetGroups[aid].forEach((k) => membership.push({ assetid: aid, uniquename: k })));
    const build = (live: boolean) => {
      const exposures: SolExposure[] = [];
      (live ? estateLive : estateDemo).forEach((e) => e.assetIds.forEach((aid) => {
        exposures.push({ assetid: aid, signal: e.item.id + '|' + e.source, impact: e.impact, keyDate: e.item.keyDate, actionRequired: e.item.actionRequired });
      }));
      const opts = model.solutionOptions.filter((o) => (o.source === ASSET_SOURCE_LIVE) === live);
      return getSolutionSummary(opts.map((o) => ({ uniquename: o.key, displayname: o.label, microsoft: o.microsoft })), membership, exposures, todayMs);
    };
    return { live: build(true), demo: build(false) };
  }, [model, estateLive, estateDemo, todayMs]);
  const solutionLabel = (key: string) => { const o = model.solutionOptions.filter((x) => x.key === key)[0]; return o ? o.label : key; };
  const itemById = React.useMemo(() => {
    const m: Record<string, Item> = {};
    model.all.forEach((i) => { m[i.id] = i; });
    return m;
  }, [model]);
  // How an item relates to the chosen solution: it affects it (an exposure) or is related (shares a facet).
  const relationOf = (item: Item | undefined): React.ReactNode => {
    if (!filters.solution || !item) return null;
    if (item.solutionKeys.indexOf(filters.solution) >= 0) return <Badge appearance="tint" color="informative">Affects this solution</Badge>;
    const links = item.related[filters.solution];
    return links ? <Badge appearance="outline" color="informative">{'Related: ' + links.join(', ')}</Badge> : null;
  };
  const solutionScope = React.useMemo(() => {
    if (!filters.solution) return null;
    const affects = model.items.filter((i) => i.solutionKeys.indexOf(filters.solution) >= 0).length;
    const related = model.items.filter((i) => i.solutionKeys.indexOf(filters.solution) < 0 && !!i.related[filters.solution]).length;
    return { affects, related };
  }, [model, filters.solution]);
  const relatedCountBySolution = React.useMemo(() => {
    const counts: Record<string, number> = {};
    filtered.forEach((i) => Object.keys(i.related).forEach((k) => { counts[k] = (counts[k] || 0) + 1; }));
    return counts;
  }, [filtered]);
  const renderSolutionTable = (rows: SolSummaryRow[], caption: string) => {
    const rel = (r: SolSummaryRow) => relatedCountBySolution[r.uniquename] || 0;
    const busy = rows.filter((r) => r.items > 0 || rel(r) > 0);
    const quiet = rows.filter((r) => r.items === 0 && rel(r) === 0);
    return (
      <>
        {busy.length === 0 ? <Text>No solution has an open exposure or a related signal that matches the filters.</Text> : (
          <div className={styles.scrollX}>
            <Table className={styles.solTable} size="small" aria-label={caption}>
              <TableHeader>
                <TableRow>
                  <TableHeaderCell style={{ width: '28%' }}>Solution</TableHeaderCell>
                  <TableHeaderCell style={{ width: '12%' }}>Exposed assets</TableHeaderCell>
                  <TableHeaderCell style={{ width: '9%' }}>Affects</TableHeaderCell>
                  <TableHeaderCell style={{ width: '9%' }}>Related</TableHeaderCell>
                  <TableHeaderCell style={{ width: '15%' }}>Highest impact</TableHeaderCell>
                  <TableHeaderCell style={{ width: '15%' }}>Next deadline</TableHeaderCell>
                  <TableHeaderCell style={{ width: '13%' }}>Need action</TableHeaderCell>
                </TableRow>
              </TableHeader>
              <TableBody>
                {busy.map((r) => (
                  <TableRow key={r.uniquename}>
                    <TableCell>
                      <button type="button" className={styles.linkButton} aria-pressed={filters.solution === r.uniquename}
                        onClick={() => setFilter('solution', filters.solution === r.uniquename ? '' : r.uniquename)}
                        aria-label={r.displayname + ': ' + (filters.solution === r.uniquename ? 'clear the solution filter' : 'show only this solution in every section')}>
                        {r.displayname}
                      </button>
                      {r.microsoft && <Caption1 className={styles.muted}>{' · Microsoft'}</Caption1>}
                    </TableCell>
                    <TableCell>{r.assets}</TableCell>
                    <TableCell>{r.items}</TableCell>
                    <TableCell>{rel(r)}</TableCell>
                    <TableCell>{r.highest ? <ImpactBadge impact={r.highest} /> : <Caption1 className={styles.muted}>Not rated</Caption1>}</TableCell>
                    <TableCell>{r.nextDeadline ? formatDisplayDate(r.nextDeadline) : '—'}</TableCell>
                    <TableCell>{r.action > 0 ? <span className={styles.actionMark}>{r.action}</span> : 0}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        )}
        {quiet.length > 0 && <Caption1 className={styles.muted}>{'No open exposures or related signals: ' + quiet.map((r) => r.displayname).join(', ') + '.'}</Caption1>}
      </>
    );
  };
  const renderEstateBySolution = (entries: EstateEntry[], live: boolean) => {
    const opts = model.solutionOptions.filter((o) => (o.source === ASSET_SOURCE_LIVE) === live);
    const blocks = opts.map((o) => {
      const rows = entries
        .map((e) => ({ e, inSol: e.assetIds.filter((aid) => (model.assetGroups[aid] || []).indexOf(o.key) >= 0).length }))
        .filter((x) => x.inSol > 0);
      return { o, rows };
    }).filter((b) => b.rows.length > 0);
    if (blocks.length === 0) return <Text>No exposures match the filters.</Text>;
    return blocks.map((b) => (
      <section key={b.o.key} className={styles.solBlock} aria-label={b.o.label + ': ' + b.rows.length + ' signals'}>
        <Text weight="semibold">{b.o.label + (b.o.microsoft ? ' (Microsoft)' : '') + ' · ' + b.rows.length + (b.rows.length === 1 ? ' signal' : ' signals')}</Text>
        <ul className={styles.list}>
          {b.rows.map(({ e, inSol }) => (
            <li key={e.key} className={styles.tlPanelItem}>
              <button type="button" className={styles.linkButton} onClick={() => open(e.item.id)}>{e.item.title}</button>
              <ImpactBadge impact={e.impact} prefix={live ? 'Impact' : 'Demo estate'} />
              <Caption1 className={styles.muted}>{e.item.ref + ' · ' + formatDisplayDate(e.item.keyDate) + ' · ' + inSol + ' of ' + e.assetCount + (e.assetCount === 1 ? ' exposed asset' : ' exposed assets') + ' in this solution'}</Caption1>
              {e.item.actionRequired && <span className={styles.actionMark}>Action required</span>}
            </li>
          ))}
        </ul>
      </section>
    ));
  };

  const filtersActive = filters.tile !== '' || filters.horizon !== '' || filters.source !== '' || filters.product !== '' || filters.theme !== '' || filters.impactType !== '' || filters.watched !== '' || filters.solution !== '';
  const open = (id: string) => openSignalForm(id, setNavError);
  const toggleCell = (key: string) => setExpanded((prev) => ({ ...prev, [key]: !prev[key] }));
  const setFilter = (name: keyof Filters, value: string) => setFilters((prev) => ({ ...prev, [name]: value }));
  const toggleTile = (tile: string) => setFilters((prev) => ({ ...prev, tile: prev.tile === tile ? '' : tile }));

  const tiles: Array<{ key: string; label: string; count: number; hint: string }> = [
    { key: 'now', label: 'Now', count: summary.incidentsActive, hint: 'Active service incidents' },
    { key: 'action', label: 'Action required', count: summary.actionRequired, hint: 'Items that need someone to act' },
    { key: 'high', label: 'High impact', count: summary.highImpact, hint: 'Rated high or critical' },
    { key: 'retiring', label: 'Retiring', count: summary.retiring, hint: 'Deprecations and breaking changes' },
    { key: 'future', label: 'Future', count: summary.futureRoadmap, hint: 'Roadmap items further out' },
  ];
  const resultText = filters.tile === 'now'
    ? summary.incidentsActive + ' active incidents shown'
    : filtered.length + ' of ' + model.items.length + ' items match the filters';

  const renderEstate = (entries: EstateEntry[], demo: boolean) => (
    <div className={styles.estateGrid}>
      {entries.map((e) => (
        <div key={e.key} className={styles.estateCard}>
          <button type="button" className={styles.linkButton} onClick={() => open(e.item.id)} aria-label={e.item.ref + ': ' + e.item.title + '. Opens the signal.'}>
            {e.item.title}
          </button>
          <div className={styles.badges}>
            <ImpactBadge impact={e.impact} prefix={demo ? 'Demo estate' : 'Impact'} />
            {demo && <Badge appearance="outline" color="warning">{'Demo data: ' + e.sourceLabel}</Badge>}
            <Caption1 className={styles.muted}>{e.item.ref + ' · ' + formatDisplayDate(e.item.keyDate)}</Caption1>
          </div>
          <Text size={200}>
            {e.assetCount + (e.assetCount === 1 ? ' asset: ' : ' assets: ') + e.byType.map((t) => t.label + ' ' + t.count).join(', ')}
          </Text>
          <Text size={200} className={styles.muted}>{'Environments: ' + e.byEnv.map((t) => t.label + ' ' + t.count).join(', ')}</Text>
          {e.assessment && (e.assessment.rationale || e.assessment.action) ? (
            <>
              <Caption1 className={styles.muted}>LLM assessment (in-tenant)</Caption1>
              {e.assessment.rationale && <Text size={200}>{e.assessment.rationale}</Text>}
              {e.assessment.action && <Text size={200}><strong>Recommended action: </strong>{e.assessment.action}</Text>}
            </>
          ) : (
            <Caption1 className={styles.muted}>No estate assessment yet.</Caption1>
          )}
        </div>
      ))}
    </div>
  );

  // The shown estate only (live, or the demo organisation when demo data is on), so the two are never mixed.
  const outcomeModel = React.useMemo<OutcomeModel | null>(() => {
    if (!bundle) return null;
    const rows = (bundle.outcomeConfig || []).map((r) => {
      const x = r as unknown as Record<string, unknown>;
      return { key: textOf(x.crdr_key), value: textOf(x.crdr_value), description: textOf(x.crdr_description) };
    });
    const cfg = outcomeConfigFromRows(rows);
    const settings: Record<string, string> = {};
    rows.forEach((r) => { settings[r.key] = r.value; });
    const targets = getTriageTargets(settings);
    const shown = model.showingDemo ? ASSET_SOURCE_SYNTHETIC : ASSET_SOURCE_LIVE;
    const bySignal: Record<string, TriageExposure[]> = {};
    const reviewBySignal: Record<string, ReviewExposure[]> = {};
    // ADR 0040: the assets behind each change's open exposures, and where each is (in the tenant, gone, or last seen).
    const assetRows: Record<string, Record<string, unknown>> = {};
    bundle.assets.forEach((a) => { const r = a as unknown as Record<string, unknown>; assetRows[textOf(r.crdr_assetid).toLowerCase()] = r; });
    const touchedBySignal: Record<string, Record<string, TouchedAsset>> = {};
    bundle.exposures.forEach((e) => {
      const x = e as unknown as Record<string, unknown>;
      if (Number(x.crdr_source) !== shown) return;
      const sid = lookupId(e, '_crdr_signal_value', 'crdr_signal');
      if (!sid) return;
      const aid = lookupId(e, '_crdr_asset_value', 'crdr_asset');
      const a = aid ? assetRows[aid] : undefined;
      if (aid && a) {
        const type = textOf(a.crdr_resourcetype);
        const where = formatAssetPresence({ type, source: ASSET_SOURCE_CODES[Number(a.crdr_source)] || 'live', sourceId: textOf(a.crdr_sourceid), goneSince: isoOf(a.crdr_gonesince), lastSeen: isoOf(a.crdr_lastseen) });
        (touchedBySignal[sid] = touchedBySignal[sid] || {})[aid] = { id: aid, name: textOf(a.crdr_name) || 'Unnamed', kind: KIND_LABELS[type.toLowerCase()] || type || 'Unknown', environment: textOf(a.crdr_environmentname) || 'Unknown', where: where.text, counted: where.counted };
      }
      (bySignal[sid] = bySignal[sid] || []).push({ status: Number(x.crdr_status) === EXPOSURE_NEW ? 'new' : 'confirmed', source: 'live', createdOn: toDayString(x.createdon) || '' });
      // An exposure's name is '<signal reference> | <asset or setting>'; the decision log names the asset or setting.
      const named = textOf(x.crdr_name), bar = named.indexOf(' | ');
      (reviewBySignal[sid] = reviewBySignal[sid] || []).push({ id: textOf(x.crdr_exposureid).toLowerCase(), label: bar >= 0 ? named.slice(bar + 3) : named, status: Number(x.crdr_status) === EXPOSURE_NEW ? 'new' : 'confirmed', source: shown === ASSET_SOURCE_SYNTHETIC ? 'synthetic' : 'live' });
    });
    const triageAll: TriageExposure[] = [];
    // The same document from a feed and from the EYW register (backlog B4): both stay, each says where else it comes from.
    const byRef: Record<string, Item> = {};
    model.all.forEach((i) => { if (i.ref) byRef[i.ref] = i; });
    const same = getSameDocument(model.all.filter((i) => !!i.ref).map((i) => ({ id: i.ref, url: i.url })));
    const sameLine = (ref: string) => {
      if (ref.indexOf('REG-') === 0) return 'Also in the EYW register (' + ref + ')';
      const p = byRef[ref], feed = p && p.feedId ? model.feedInfo[p.feedId] : undefined;
      return 'Also from ' + (feed && (feed.label || feed.name) ? 'the ' + (feed.label || feed.name) + ' feed' : 'a feed') + ' (' + ref + ')';
    };
    const items: OutcomeItem[] = model.all.map((i) => {
      const ex = bySignal[i.id] || [];
      const rating = i.live ? i.live.overrideImpact || i.live.estateImpact : null;
      ex.forEach((x) => { x.rating = rating; triageAll.push(x); });
      const s: OutcomeSignal = { id: i.id, title: i.title, nature: i.nature, impactType: i.impactType, theme: i.theme, audience: i.audience, products: i.productsText, actionRequired: i.actionRequired, keyDate: i.keyDate, textDate: i.textDate, liveExposures: ex.length, horizon: i.horizon, source: i.source };
      return { ...s, id: i.id, title: i.title, item: i, outcomes: getSignalOutcomes(s, cfg.rules, cfg.map), sector: getOverviewSector(s, cfg.rules), force: getSignalForce(s), openExposures: ex.length, newExposures: ex.filter((x) => x.status === 'new').length, exposures: ex, reviewExposures: reviewBySignal[i.id] || [], sameAs: (same[i.ref] || []).map(sameLine),
        touches: Object.keys(touchedBySignal[i.id] || {}).map((k) => touchedBySignal[i.id][k]).sort((a, b) => Number(b.counted) - Number(a.counted) || a.kind.localeCompare(b.kind) || a.name.localeCompare(b.name)) };
    });
    return { items, map: cfg.map, problems: cfg.problems, targets, triage: getTriageStatus(triageAll, targets, todayMs), hasRules: cfg.rules.length > 0 };
  }, [bundle, model, todayMs]);
  // ADR 0040: say so while the live estate is still loading. Not shown with the demo organisation, which isn't collected.
  const estateLoading = React.useMemo<EstateLoading | null>(() => {
    if (!bundle || model.showingDemo) return null;
    return getEstateLoading(bundle.runs.map((run) => {
      const r = run as unknown as Record<string, unknown>;
      return { collector: textOf(r.crdr_collector), name: textOf(r.crdr_name), startedOn: isoOf(r.crdr_startedon) };
    }));
  }, [bundle, model]);
  const isOutcomeView = OUTCOME_IDS.indexOf(view as OutcomeId) >= 0;
  // The filters and the Solution lens apply to every view (ADR 0030); the review queue follows them.
  const shownModel = React.useMemo<OutcomeModel | null>(() => {
    if (!outcomeModel) return null;
    const items = outcomeModel.items.filter((s) => passesBar(s.item, filters));
    const ex: TriageExposure[] = [];
    items.forEach((s) => s.exposures.forEach((x) => ex.push(x)));
    return { ...outcomeModel, items, triage: getTriageStatus(ex, outcomeModel.targets, todayMs) };
  }, [outcomeModel, filters, todayMs]);
  const filterStatus = shownModel && outcomeModel ? (shownModel.items.length === outcomeModel.items.length ? 'No filters: every change is shown.' : shownModel.items.length + ' of ' + outcomeModel.items.length + ' changes match the filters.') : '';
  const filterBar = (
    <section aria-label="Filters" className={styles.filters}>
      <div className={styles.filter}>
        <Label htmlFor="flt-horizon">Horizon</Label>
        <Select id="flt-horizon" value={filters.horizon} onChange={(_, d) => setFilter('horizon', d.value)}>
          <option value="">All horizons</option>
          {HORIZON_OPTIONS.map((h) => <option key={h.value} value={h.value}>{h.label}</option>)}
        </Select>
      </div>
      <div className={styles.filter}>
        <Label htmlFor="flt-source">Source</Label>
        <Select id="flt-source" value={filters.source} onChange={(_, d) => setFilter('source', d.value)}>
          <option value="">All sources</option>
          {SOURCE_ORDER.filter((s) => s !== 'graph_health' && model.items.some((i) => i.source === s)).map((s) => <option key={s} value={s}>{SOURCE_LABELS[s]}</option>)}
        </Select>
      </div>
      <div className={styles.filter}>
        <Label htmlFor="flt-product">Product</Label>
        <Select id="flt-product" value={filters.product} onChange={(_, d) => setFilter('product', d.value)}>
          <option value="">All products</option>
          {model.products.map((p) => <option key={p} value={p}>{p}</option>)}
        </Select>
      </div>
      <div className={styles.filter}>
        <Label htmlFor="flt-theme">Theme</Label>
        <Select id="flt-theme" value={filters.theme} onChange={(_, d) => setFilter('theme', d.value)}>
          <option value="">All themes</option>
          {THEMES.map((t) => <option key={t} value={t}>{t}</option>)}
          <option value={NOT_THEMED}>Not yet themed</option>
        </Select>
      </div>
      <div className={styles.filter}>
        <Label htmlFor="flt-type">Impact type</Label>
        <Select id="flt-type" value={filters.impactType} onChange={(_, d) => setFilter('impactType', d.value)}>
          <option value="">All types</option>
          <option value="risk">Risk</option>
          <option value="opportunity">Opportunity</option>
          <option value="risk_and_opportunity">Risk and opportunity</option>
          <option value={NOT_RATED}>Not rated</option>
        </Select>
      </div>
      <div className={styles.filter}>
        <Label htmlFor="flt-watched">Watch list</Label>
        <Select id="flt-watched" value={filters.watched} onChange={(_, d) => setFilter('watched', d.value)}>
          <option value="">All items</option>
          <option value="watched">{'Watched only (' + model.items.filter((i) => i.watched).length + ')'}</option>
        </Select>
      </div>
      <div className={styles.filter}>
        <Label htmlFor="flt-solution">Solution</Label>
        <Select id="flt-solution" value={filters.solution} onChange={(_, d) => setFilter('solution', d.value)}>
          <option value="">All solutions</option>
          {!model.showingDemo && (
            <optgroup label="Your estate">
              {model.solutionOptions.filter((o) => o.source === ASSET_SOURCE_LIVE).map((o) => <option key={o.key} value={o.key}>{o.label + (o.microsoft ? ' (Microsoft)' : '')}</option>)}
            </optgroup>
          )}
          {model.solutionOptions.some((o) => o.source !== ASSET_SOURCE_LIVE) && (
            <optgroup label={model.showingDemo ? 'Demo organisation' : 'Test fixtures'}>
              {model.solutionOptions.filter((o) => o.source !== ASSET_SOURCE_LIVE).map((o) => <option key={o.key} value={o.key}>{o.label}</option>)}
            </optgroup>
          )}
        </Select>
      </div>
      <Button appearance="secondary" disabled={!filtersActive} onClick={() => setFilters(EMPTY_FILTERS)}>Clear filters</Button>
      <Text role="status" aria-live="polite">{filterStatus}</Text>
    </section>
  );
  // Outcome views built so far (release plan 0.5.0, step 3c); the others still show the full Radar page below their heading.
  const builtViews = ['run', 'obl', 'est', 'val', 'cap', 'ado'];
  const isBuiltView = builtViews.indexOf(view) >= 0;
  const solutionNames = React.useMemo(() => {
    const out: Record<string, string> = {};
    model.solutionOptions.forEach((o) => { out[o.key] = o.label; });
    return out;
  }, [model]);

  return (
    <div className={styles.root}>
      <header className={styles.header}>
        <Title2 as="h1" className={styles.headerTitle}>Change Radar</Title2>
        <Badge appearance="tint" color="brand">{model.tier || 'Access tier: loading'}</Badge>
        {bundle && bundle.hasDemoData && (
          <Switch
            label={model.demoOn ? 'Demo data on' : 'Demo data off'}
            checked={model.demoOn}
            disabled={demoSaving || loading}
            onChange={(_e, d) => setDemoAsk(!!d.checked)}
            aria-describedby="demo-data-hint"
          />
        )}
        <span id="demo-data-hint" hidden>On: this page shows the synthetic demo organisation instead of your live estate, and the nightly runs include it. Off: your live estate. Change Radar admins only.</span>
        <Button appearance="subtle" icon={<ArrowClockwiseRegular />} onClick={reload} disabled={loading}>Refresh</Button>
      </header>
      <Dialog open={demoAsk !== null} onOpenChange={(_e, d) => { if (!d.open && !demoSaving) setDemoAsk(null); }}>
        <DialogSurface>
          <DialogBody>
            <DialogTitle>{demoAsk ? 'Turn demo data on?' : 'Turn demo data off?'}</DialogTitle>
            <DialogContent>
              {demoAsk ? (
                <Text>This page shows the synthetic demo organisation instead of your live estate: every count, chart and list becomes the demo estate's. The next nightly runs also match and rate it, which uses AI Builder or Copilot Credits. For evaluation, training and screenshots only, never production.</Text>
              ) : (
                <Text>This page shows your live estate again, and the nightly runs leave the demo organisation out of matching and rating, so no credits are spent on it. Nothing is deleted: you can turn it back on, or remove it with setup/Remove-DemoData.ps1.</Text>
              )}
            </DialogContent>
            <DialogActions>
              <Button appearance="secondary" onClick={() => setDemoAsk(null)} disabled={demoSaving}>Cancel</Button>
              <Button appearance="primary" onClick={() => { if (demoAsk !== null) void saveDemo(demoAsk); }} disabled={demoSaving}>
                {demoSaving ? 'Saving…' : demoAsk ? 'Turn on' : 'Turn off'}
              </Button>
            </DialogActions>
          </DialogBody>
        </DialogSurface>
      </Dialog>
      {demoNote && (
        <MessageBar intent={demoNote.intent} aria-live="polite">
          <MessageBarBody>{demoNote.text}</MessageBarBody>
          <MessageBarActions containerAction={<Button appearance="transparent" icon={<DismissRegular />} aria-label="Dismiss" onClick={() => setDemoNote(null)} />} />
        </MessageBar>
      )}
      <Caption1 className={styles.note}>
        {(model.tierNote ? model.tierNote + ' ' : '') + 'Ratings are LLM assessments (in-tenant), not fact. Dates are UTC days. Today: ' + formatDisplayDate(formatUtcDay(todayMs)) + '.'}
      </Caption1>
      <PageErrorBar error={error} />
      <PageErrorBar error={navError} />
      {bundle && model.showingDemo && (
        <MessageBar intent="warning">
          <MessageBarBody>
            <strong>Showing the demo organisation.</strong> Every count, chart and list on this page is the synthetic demo estate's (its exposures, ratings and solutions), not your tenant's. Switch demo data off to see your live estate.
          </MessageBarBody>
        </MessageBar>
      )}
      {loading && <Spinner label="Loading the radar" />}
      {!loading && bundle && outcomeModel && shownModel && (
      <div className={o.shell}>
        <OutcomeRail persona={persona} view={view} onView={setView} />
        <div className={o.main}>
          <div className={o.topBar}>
            <div className={o.field}>
              <Label htmlFor="viewing-as">Viewing as</Label>
              <Select id="viewing-as" value={persona} onChange={(_e, d) => choosePersona(d.value)}>
                {Object.keys(PERSONAS).map((p) => <option key={p} value={p}>{PERSONA_NAMES[p]}</option>)}
              </Select>
            </div>
            <div className={o.field} role="group" aria-label="Time range">
              <Label>Time range</Label>
              <div>
                {TIME_RANGES.map((r) => (
                  <ToggleButton key={r.key} size="small" checked={range === r.key} aria-pressed={range === r.key} onClick={() => setRange(r.key)}>{r.label}</ToggleButton>
                ))}
              </div>
            </div>
            <div className={o.field} role="group" aria-label="Lists">
              <Label>Lists</Label>
              <div>
                <ToggleButton size="small" checked={listMode === 'cards'} aria-pressed={listMode === 'cards'} onClick={() => chooseListMode('cards')}>Cards</ToggleButton>
                <ToggleButton size="small" checked={listMode === 'table'} aria-pressed={listMode === 'table'} onClick={() => chooseListMode('table')}>Table</ToggleButton>
              </div>
            </div>
          </div>
          {filterBar}
          {!outcomeModel.hasRules && (
            <MessageBar intent="warning"><MessageBarBody>No outcome rules are loaded, so the outcome views are empty. Run setup/Import-Config.ps1 -Apply to load seed/outcome-rules.csv and seed/capability-map.csv.</MessageBarBody></MessageBar>
          )}
          {outcomeModel.problems.length > 0 && (
            <MessageBar intent="error"><MessageBarBody>{outcomeModel.problems.length + ' outcome rule setting(s) can\'t be read and are ignored: ' + outcomeModel.problems.map((p) => p.key).join(', ') + '. Fix them in Settings.'}</MessageBarBody></MessageBar>
          )}
          <ListModeContext.Provider value={listMode}>
          <DecisionsProvider dataApi={dataApi} source={model.showingDemo ? 'synthetic' : 'live'} todayMs={todayMs} reloadKey={reloadKey} onReload={reload}>
          {view === 'overview' && <OverviewView model={shownModel} persona={persona} todayMs={todayMs} onView={setView} onOpen={open} />}
          {view === 'home' && <HomeView model={shownModel} persona={persona} range={range} todayMs={todayMs} onView={setView} onOpen={open} />}
          {isOutcomeView && <OutcomeHead id={view as OutcomeId} />}
          {view === 'run' && <KeepRunningView model={shownModel} range={range} todayMs={todayMs} solutionLabel={solutionNames} onOpen={open} dataApi={props.dataApi} estateLoading={estateLoading} />}
          {view === 'obl' && <ObligationsView jurisdictions={model.jurisdictions} sectors={model.sectors} model={shownModel} range={range} todayMs={todayMs} solutionLabel={solutionNames} onOpen={open} />}
          {view === 'est' && <EstateView model={shownModel} range={range} todayMs={todayMs} solutionLabel={solutionNames} onOpen={open} />}
          {view === 'val' && <ValueView model={shownModel} range={range} todayMs={todayMs} solutionLabel={solutionNames} onOpen={open} costFirst={getPersonaDefaults(persona).costFirst} />}
          {view === 'cap' && <CapabilityView model={shownModel} range={range} todayMs={todayMs} solutionLabel={solutionNames} onOpen={open} />}
          {view === 'ado' && <AdoptionView model={shownModel} range={range} todayMs={todayMs} solutionLabel={solutionNames} onOpen={open} />}
          </DecisionsProvider>
          </ListModeContext.Provider>
        </div>
      </div>
      )}
    </div>
  );
}

const GeneratedComponent = (props: GeneratedComponentProps) => (
  <PageErrorBoundary>
    <PageBody {...props} />
  </PageErrorBoundary>
);

export default GeneratedComponent;

