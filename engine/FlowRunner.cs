// Runs a generated cloud flow design in memory, against made-up tables and a made-up inventory, so the flow itself can be
// checked against the reference engine's cases (engine/Invoke-EstateFlowTests.ps1; ADR 0040). It covers only what the
// estate flow uses. Anything it doesn't know is an error, never ignored. It isn't Power Automate: a live run in the
// development environment is still needed to show that Microsoft's connectors accept the design.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Xml.Linq;
using System.Xml.XPath;

namespace ChangeRadar.FlowTests
{
    public class FlowError : Exception { public FlowError(string m) : base(m) { } }          // an action fails, as it would in a run
    public class DesignError : Exception { public DesignError(string m) : base(m) { } }       // the design, or this runner, is wrong: stop

    // A JSON object that keeps its order. Values are never changed once made, so they can be shared.
    public class Obj
    {
        public readonly List<string> Keys = new(); readonly Dictionary<string, object> map = new(StringComparer.Ordinal);
        public object this[string k] { get => map.TryGetValue(k, out var v) ? v : null; set { if (!map.ContainsKey(k)) Keys.Add(k); map[k] = value; } }
        public bool Has(string k) => map.ContainsKey(k);
        public Obj Copy() { var o = new Obj(); foreach (var k in Keys) o[k] = map[k]; return o; }
    }

    public static class J
    {
        public static object Parse(string s) { using var d = JsonDocument.Parse(s, new JsonDocumentOptions { MaxDepth = 200 }); return From(d.RootElement); }
        static object From(JsonElement e)
        {
            switch (e.ValueKind)
            {
                case JsonValueKind.Object: var o = new Obj(); foreach (var p in e.EnumerateObject()) o[p.Name] = From(p.Value); return o;
                case JsonValueKind.Array: return e.EnumerateArray().Select(From).ToList();
                case JsonValueKind.String: return e.GetString();
                case JsonValueKind.Number: return e.TryGetInt64(out var l) ? l : (object)e.GetDouble();
                case JsonValueKind.True: return true;
                case JsonValueKind.False: return false;
                default: return null;
            }
        }
        public static string Text(object v) { var b = new StringBuilder(); Write(b, v); return b.ToString(); }
        // Text is written as Power Automate wrote it in pp-lab on 18 December 2026, for printable ASCII: a quotation mark as \",
        // not \u0022, and <, >, & and ' as they are. The estate flow's saved copies are compared as text, so a copy worked out
        // here must be the one a live run saves (setup/dev/load-test/Add-LoadTestRows.ps1). Other characters weren't tried.
        static readonly JsonSerializerOptions AsFlows = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
        static void Write(StringBuilder b, object v)
        {
            switch (v)
            {
                case null: b.Append("null"); break;
                case string s: b.Append(JsonSerializer.Serialize(s, AsFlows)); break;
                case bool t: b.Append(t ? "true" : "false"); break;
                case long l: b.Append(l.ToString(CultureInfo.InvariantCulture)); break;
                case double d: b.Append(d.ToString("R", CultureInfo.InvariantCulture)); break;
                case List<object> a: b.Append('['); for (var i = 0; i < a.Count; i++) { if (i > 0) b.Append(','); Write(b, a[i]); } b.Append(']'); break;
                case Obj o: b.Append('{'); for (var i = 0; i < o.Keys.Count; i++) { if (i > 0) b.Append(','); b.Append(JsonSerializer.Serialize(o.Keys[i], AsFlows)).Append(':'); Write(b, o[o.Keys[i]]); } b.Append('}'); break;
                default: throw new DesignError("can't write " + v.GetType().Name);
            }
        }
        // What two values are compared by: text as it is, marked so that '1' and 1 differ.
        public static string Key(object v) => v is string s ? "s" + s : "j" + Text(v);
    }

    public class Result { public string Status; public object Outputs; public string Error; }

    public class FlowRunner
    {
        readonly Obj definition; readonly World world; readonly Dictionary<string, object> variables = new(); readonly Dictionary<string, string> variableTypes = new();
        readonly Dictionary<string, Result> results = new(); readonly Dictionary<string, object> loopItems = new(); readonly Dictionary<string, Node> parsed = new();
        readonly Stack<object> itemStack = new();
        DateTime clock; readonly string start; string terminated;
        public int ActionsRun; public string RunStatus; public readonly List<string> Errors = new();
        public Obj TriggerBody;   // the row a Dataverse trigger hands the flow; read as triggerOutputs()?['body/<column>']

        public FlowRunner(Obj definition, World world, string startTime) { this.definition = definition; this.world = world; start = startTime; clock = Date(startTime); world.Clock = clock; }
        public object Variable(string n) => variables[n];
        public Result Action(string n) => results.TryGetValue(n, out var r) ? r : null;

        public void Run()
        {
            var s = RunActions((Obj)definition["actions"]);
            RunStatus = terminated ?? s;
        }

        // The value an action's 'select' gives one item, with earlier results supplied: lets a test make the copy the flow would.
        public object SelectOne(string select, object item, Dictionary<string, object> given)
        {
            foreach (var g in given) results[g.Key] = new Result { Status = "Succeeded", Outputs = g.Value };
            itemStack.Push(item); try { return Resolve(select); } finally { itemStack.Pop(); }
        }
        public object Evaluate(string text, Dictionary<string, object> given) => SelectOne(text, null, given);

        // ---------- running ----------
        static IEnumerable<string> Nested(Obj a)
        {
            foreach (var block in new[] { a["actions"] as Obj, (a["else"] as Obj)?["actions"] as Obj })
                if (block != null) foreach (var k in block.Keys) { yield return k; foreach (var n in Nested((Obj)block[k])) yield return n; }
        }
        string RunActions(Obj actions)
        {
            foreach (var k in actions.Keys) { results.Remove(k); foreach (var n in Nested((Obj)actions[k])) results.Remove(n); }
            var left = actions.Keys.ToList(); var used = new HashSet<string>();
            foreach (var k in actions.Keys) foreach (var d in (((Obj)actions[k])["runAfter"] as Obj ?? new Obj()).Keys) { if (!actions.Has(d)) throw new DesignError($"{k} runs after {d}, which isn't beside it"); used.Add(d); }
            while (left.Count > 0)
            {
                var ready = left.FirstOrDefault(k => (((Obj)actions[k])["runAfter"] as Obj ?? new Obj()).Keys.All(d => results.ContainsKey(d) && !left.Contains(d)));
                if (ready == null) throw new DesignError("actions wait for each other: " + string.Join(", ", left));
                left.Remove(ready);
                var a = (Obj)actions[ready]; var after = a["runAfter"] as Obj ?? new Obj();
                if (terminated != null || !after.Keys.All(d => ((List<object>)after[d]).Contains(results[d].Status))) { results[ready] = new Result { Status = "Skipped" }; continue; }
                results[ready] = RunAction(ready, a);
            }
            // A skipped last action passes the question on to what it ran after, as Power Automate does.
            bool Bad(string k) { var s = results[k].Status; if (s != "Skipped") return s != "Succeeded"; return (((Obj)actions[k])["runAfter"] as Obj ?? new Obj()).Keys.Any(Bad); }
            return actions.Keys.Where(k => !used.Contains(k)).Any(Bad) ? "Failed" : "Succeeded";
        }

        Result RunAction(string name, Obj a)
        {
            ActionsRun++;
            try
            {
                var type = (string)a["type"]; var inputs = a["inputs"];
                switch (type)
                {
                    case "Scope": return new Result { Status = RunActions((Obj)a["actions"]) };
                    case "If":
                        {
                            var yes = Condition((Obj)a["expression"]); var block = yes ? (Obj)a["actions"] : (a["else"] as Obj)?["actions"] as Obj;
                            foreach (var n in Nested(a)) results.Remove(n);
                            var s = block == null ? "Succeeded" : RunActions(block);
                            foreach (var n in Nested(a)) if (!results.ContainsKey(n)) results[n] = new Result { Status = "Skipped" };
                            return new Result { Status = s };
                        }
                    case "Foreach":
                        {
                            var list = List(Resolve(a["foreach"]), name); var bad = false;
                            foreach (var v in list) { loopItems[name] = v; if (RunActions((Obj)a["actions"]) != "Succeeded") bad = true; }
                            loopItems.Remove(name);
                            return new Result { Status = bad ? "Failed" : "Succeeded" };
                        }
                    case "Until":
                        {
                            var max = (long)((Obj)a["limit"])["count"];
                            for (var i = 0; i < max; i++) { RunActions((Obj)a["actions"]); if (terminated != null) break; if (Truth(Resolve(a["expression"]))) return Ok(null); }
                            return new Result { Status = "Failed", Error = "stopped at its limit" };
                        }
                    case "InitializeVariable": { var v = (Obj)((List<object>)((Obj)inputs)["variables"])[0]; variableTypes[(string)v["name"]] = (string)v["type"]; Store((string)v["name"], Resolve(v["value"])); return Ok(null); }
                    case "SetVariable":
                        {
                            var o = (Obj)inputs; var n = (string)o["name"];
                            if (J.Text(o["value"]).Contains($"variables('{n}')")) throw new DesignError($"{name} sets '{n}' from itself, which Power Automate refuses");
                            Store(n, Resolve(o["value"])); return Ok(null);
                        }
                    case "IncrementVariable": { var o = (Obj)inputs; var n = (string)o["name"]; Store(n, (long)variables[n] + Int(Resolve(o["value"]))); return Ok(null); }
                    case "AppendToArrayVariable": { var o = (Obj)inputs; var n = (string)o["name"]; Store(n, new List<object>(List(variables[n], n)) { Resolve(o["value"]) }); return Ok(null); }
                    case "AppendToStringVariable": { var o = (Obj)inputs; var n = (string)o["name"]; Store(n, Must(variables[n]) + Must(Resolve(o["value"]))); return Ok(null); }
                    case "Http":
                        {
                            // A page the test has given the world, by its address (the Learn tables flow's tests, ADR 0044). Only a GET
                            // that is answered 200 with text is modelled: any other address or method is the test's mistake, not a run's.
                            var o = (Obj)Resolve(inputs); if ((string)o["method"] != "GET") throw new DesignError($"{name}: only GET is modelled");
                            if (world.FailedActions.Contains(name)) throw new FlowError($"{name} was made to fail");
                            if (!world.Pages.TryGetValue(Must(o["uri"]), out var page)) throw new DesignError($"{name}: no page given for {o["uri"]}");
                            var w = new Obj(); w["statusCode"] = 200L; w["headers"] = new Obj(); w["body"] = page; return Ok(w);
                        }
                    case "Compose": return Ok(Resolve(inputs));
                    case "Select": { var o = (Obj)inputs; return Ok(Each(List(Resolve(o["from"]), name), o["select"])); }
                    case "Query":
                        {
                            var o = (Obj)inputs; var kept = new List<object>();
                            foreach (var v in List(Resolve(o["from"]), name)) { itemStack.Push(v); try { if (Truth(Resolve(o["where"]))) kept.Add(v); } finally { itemStack.Pop(); } }
                            return Ok(kept);
                        }
                    case "Wait":
                        {
                            var t = (Obj)((Obj)inputs)["interval"]; if ((string)t["unit"] != "Minute") throw new DesignError("unknown wait");
                            clock = clock.AddMinutes((long)t["count"]); world.Clock = clock; return Ok(null);
                        }
                    case "Terminate": terminated = (string)((Obj)inputs)["runStatus"]; return Ok(null);
                    case "OpenApiConnection":
                        {
                            var o = (Obj)inputs; var ps = (Obj)Resolve(o["parameters"]); var paged = (a["runtimeConfiguration"] as Obj)?["paginationPolicy"] != null;
                            var body = world.Call(name, (string)((Obj)o["host"])["operationId"], ps, paged);
                            var w = new Obj(); w["body"] = body; return Ok(w);
                        }
                    default: throw new DesignError($"{name}: unknown action type {type}");
                }
            }
            catch (FlowError e)
            {
                Errors.Add(name + ": " + e.Message);
                var o = new Obj(); var b = new Obj(); var er = new Obj(); er["message"] = e.Message; b["error"] = er; o["body"] = world.TextErrors ? e.Message : b;
                return new Result { Status = "Failed", Outputs = (string)a["type"] == "OpenApiConnection" ? o : null, Error = e.Message };
            }
        }
        static Result Ok(object v) => new() { Status = "Succeeded", Outputs = v };
        List<object> Each(List<object> from, object select) { var r = new List<object>(from.Count); foreach (var v in from) { itemStack.Push(v); try { r.Add(Resolve(select)); } finally { itemStack.Pop(); } } return r; }
        void Store(string n, object v)
        {
            if (!variableTypes.TryGetValue(n, out var t)) throw new DesignError($"no variable '{n}'");
            var ok = t switch { "string" => v is string, "array" => v is List<object>, "integer" => v is long, "boolean" => v is bool, _ => throw new DesignError("variable type " + t) };
            if (!ok) throw new FlowError($"variable '{n}' is {t}, given {J.Text(v)}");
            variables[n] = v;
        }
        bool Condition(Obj e)
        {
            var k = e.Keys.Single();
            if (k == "and") return ((List<object>)e[k]).All(x => Condition((Obj)x));
            if (k == "or") return ((List<object>)e[k]).Any(x => Condition((Obj)x));
            if (k == "not") return !Condition((Obj)e[k]);
            if (k == "equals") { var v = ((List<object>)e[k]).Select(Resolve).ToList(); return J.Key(v[0]) == J.Key(v[1]); }
            if (k == "greater") { var v = ((List<object>)e[k]).Select(Resolve).ToList(); return Num(v[0]) > Num(v[1]); }
            throw new DesignError("unknown condition " + k);
        }

        // ---------- expressions ----------
        object Resolve(object v)
        {
            switch (v)
            {
                case List<object> a: return a.Select(Resolve).ToList();
                case Obj o: var r = new Obj(); foreach (var k in o.Keys) r[k] = Resolve(o[k]); return r;
                case string s:
                    if (s.StartsWith("@@")) return s.Substring(1);
                    if (s.StartsWith("@") && !s.StartsWith("@{")) return Parse(s.Substring(1)).Eval(this);
                    if (!s.Contains("@{")) return s;
                    var b = new StringBuilder(); var at = 0;
                    while (at < s.Length)
                    {
                        var i = s.IndexOf("@{", at, StringComparison.Ordinal); if (i < 0) { b.Append(s, at, s.Length - at); break; }
                        b.Append(s, at, i - at); var end = i + 2; var quoted = false;
                        while (end < s.Length && (quoted || s[end] != '}')) { if (s[end] == '\'') quoted = !quoted; end++; }
                        b.Append(Str(Parse(s.Substring(i + 2, end - i - 2)).Eval(this))); at = end + 1;
                    }
                    return b.ToString();
                default: return v;
            }
        }
        Node Parse(string s) { if (!parsed.TryGetValue(s, out var n)) { if (s.Length > 8192) throw new DesignError($"an expression has {s.Length} characters; the limit is 8,192"); n = new Parser(s).All(); parsed[s] = n; } return n; }

        static bool Truth(object v) => v is bool b ? b : throw new FlowError("expected true or false, got " + J.Text(v));
        static long Int(object v) => v is long l ? l : v is string s && long.TryParse(s, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out var r) ? r : throw new FlowError("not a whole number: " + J.Text(v));
        static long Num(object v) => v is long l ? l : throw new FlowError("not a number: " + J.Text(v));
        static List<object> List(object v, string where) => v as List<object> ?? throw new FlowError($"{where}: expected a list, got {(v == null ? "null" : v.GetType().Name)}");
        static string Str(object v) => v switch { null => "", string s => s, bool b => b ? "True" : "False", XDocument => throw new DesignError("xml as text"), _ => J.Text(v) };
        static string Must(object v) => v as string ?? throw new FlowError("expected text, got " + J.Text(v));
        public static DateTime Date(string s) => DateTime.Parse(s, CultureInfo.InvariantCulture, DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal);
        static List<object> Distinct(IEnumerable<object> a) { var seen = new HashSet<string>(); return a.Where(x => seen.Add(J.Key(x))).ToList(); }
        static bool Empty(object v) => v switch { null => true, string s => s.Length == 0, List<object> a => a.Count == 0, Obj o => o.Keys.Count == 0, _ => throw new FlowError("empty() of " + J.Text(v)) };
        Obj ActionView(string n)
        {
            var o = new Obj(); if (!results.TryGetValue(n, out var r)) return o;
            o["status"] = r.Status; if (r.Outputs is List<object> rows) { var b = new Obj(); b["body"] = rows; o["outputs"] = b; }   // a Select's or a Filter array's rows are its outputs' body
            else if (r.Outputs != null) o["outputs"] = r.Outputs is XDocument ? null : r.Outputs; if (r.Error != null) { var e = new Obj(); e["message"] = r.Error; o["error"] = e; }
            return o;
        }
        Result Done(string n) { if (!results.TryGetValue(n, out var r)) throw new DesignError($"'{n}' is read before it has run"); return r; }

        internal object Call(string f, Node[] n)
        {
            // if() works out only the branch it uses: every deployed flow's cut-to-length expression relies on that.
            if (f == "if") return Truth(n[0].Eval(this)) ? n[1].Eval(this) : n[2].Eval(this);
            var a = n.Select(x => x.Eval(this)).ToArray();
            switch (f)
            {
                case "and": return a.All(Truth);
                case "or": return a.Any(Truth);
                case "not": return !Truth(a[0]);
                case "equals": return J.Key(a[0]) == J.Key(a[1]);
                case "greater": return Num(a[0]) > Num(a[1]);
                case "greaterorequals": return Num(a[0]) >= Num(a[1]);
                case "less": return Num(a[0]) < Num(a[1]);
                case "lessorequals": return Num(a[0]) <= Num(a[1]);
                case "add": return Num(a[0]) + Num(a[1]);
                case "sub": return Num(a[0]) - Num(a[1]);
                case "mul": return checked(Num(a[0]) * Num(a[1]));
                case "div": if (Num(a[1]) == 0) throw new FlowError("division by zero"); return Num(a[0]) / Num(a[1]);
                case "mod": if (Num(a[1]) == 0) throw new FlowError("division by zero"); return Num(a[0]) % Num(a[1]);
                case "min": return (a.Length == 1 ? List(a[0], f) : a.ToList()).Min(Num);
                case "max": return (a.Length == 1 ? List(a[0], f) : a.ToList()).Max(Num);
                case "concat": return string.Concat(a.Select(Str));
                case "coalesce": return a.FirstOrDefault(x => x != null);
                case "empty": return Empty(a[0]);
                case "length": return a[0] is string ls ? ls.Length : List(a[0], f).Count + 0L;
                case "first": return a[0] is string fs ? (fs.Length > 0 ? fs.Substring(0, 1) : "") : a[0] == null ? null : List(a[0], f).FirstOrDefault();
                case "last": return a[0] == null ? null : List(a[0], f).LastOrDefault();
                case "union": return Distinct(a.SelectMany(x => List(x, f)));
                case "intersection": { var r = Distinct(List(a[0], f)); foreach (var o in a.Skip(1)) { var h = List(o, f).Select(J.Key).ToHashSet(); r = r.Where(x => h.Contains(J.Key(x))).ToList(); } return r; }
                case "skip": { var c = Num(a[1]); if (c < 0) throw new FlowError("skip() of less than 0"); return List(a[0], f).Skip((int)Math.Min(c, int.MaxValue)).ToList(); }
                case "take": { var c = Num(a[1]); if (c < 0) throw new FlowError("take() of less than 0"); if (a[0] is string ts) return ts.Substring(0, (int)Math.Min(c, ts.Length)); return List(a[0], f).Take((int)Math.Min(c, int.MaxValue)).ToList(); }   // of text: its first characters
                case "chunk": { var l = List(a[0], f); var c = (int)Num(a[1]); if (c < 1) throw new FlowError("chunk() of less than 1"); return l.Chunk(c).Select(x => (object)x.ToList()).ToList(); }
                case "createarray": return a.ToList();
                case "range": { var c = Num(a[1]); if (c < 1 || c > 100000) throw new FlowError("range() gives 1 to 100,000 numbers"); var b = Num(a[0]); var l = new List<object>((int)c); for (var i = 0L; i < c; i++) l.Add(b + i); return l; }
                case "sort":
                    {
                        var l = List(a[0], f);
                        // sort(list, 'property'): objects by a text property, as the handlers' asset names are sorted.
                        if (a.Length > 1) { var k = Must(a[1]); if (!l.All(x => x is Obj o && o[k] is string)) throw new DesignError("sort() by anything but a text property"); return l.OrderBy(x => (string)((Obj)x)[k], StringComparer.Ordinal).ToList(); }
                        if (!l.All(x => x is string)) throw new DesignError("sort() of anything but text"); return l.OrderBy(x => (string)x, StringComparer.Ordinal).ToList();
                    }
                case "split": return Must(a[0]).Split(Must(a[1])).Cast<object>().ToList();
                case "join": return string.Join(Must(a[1]), List(a[0], f).Select(Str));
                case "replace": return Must(a[0]).Replace(Must(a[1]), Must(a[2]));
                case "tolower": return Must(a[0]).ToLowerInvariant();
                case "toupper": return Must(a[0]).ToUpperInvariant();
                case "endswith": return Must(a[0]).EndsWith(Must(a[1]), StringComparison.OrdinalIgnoreCase);
                case "decodeuricomponent": return Uri.UnescapeDataString(Must(a[0]));
                case "adddays": return Date(Must(a[0])).AddDays(Num(a[1])).ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture);
                case "addhours": return Date(Must(a[0])).AddHours(Num(a[1])).ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture);
                case "startofmonth": { var d = Date(Must(a[0])); return new DateTime(d.Year, d.Month, 1, 0, 0, 0, DateTimeKind.Utc).ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture); }
                case "triggeroutputs": { if (TriggerBody == null) throw new DesignError("triggerOutputs() with no trigger body given"); var o = new Obj(); foreach (var k in TriggerBody.Keys) o["body/" + k] = TriggerBody[k]; return o; }
                case "trim": return Must(a[0]).Trim();
                case "substring": { var s = Must(a[0]); var i = (int)Num(a[1]); var c = a.Length > 2 ? (int)Num(a[2]) : s.Length - i; if (i < 0 || c < 0 || i + c > s.Length || i >= s.Length) throw new FlowError("substring() outside the text (the real engine refuses a start at or past the end, seen in pp-lab on 22 December 2026)"); return s.Substring(i, c); }
                case "indexof": return (long)Must(a[0]).IndexOf(Must(a[1]), StringComparison.OrdinalIgnoreCase);
                case "formatnumber": { var z = Must(a[1]); if (z.Trim('0') != "") throw new DesignError("formatNumber() with anything but zeros"); return Num(a[0]).ToString(z, CultureInfo.InvariantCulture); }
                case "startswith": return Must(a[0]).StartsWith(Must(a[1]), StringComparison.OrdinalIgnoreCase);
                case "contains": return a[0] is string cs ? cs.Contains(Must(a[1]), StringComparison.Ordinal) : a[0] is Obj co ? co.Has(Must(a[1])) : List(a[0], f).Any(x => J.Key(x) == J.Key(a[1]));
                case "string": return Str(a[0]);
                case "int": return Int(a[0]);
                case "isint": return long.TryParse(Must(a[0]), System.Globalization.NumberStyles.Integer, System.Globalization.CultureInfo.InvariantCulture, out _);   // as .NET reads an integer: a sign and outer spaces pass, so a design that wants digits only must rule those out itself
                case "json": return J.Parse(Must(a[0]));
                case "addproperty": { var o = ((Obj)a[0]).Copy(); var k = Must(a[1]); if (o.Has(k)) throw new FlowError($"'{k}' is already there"); o[k] = a[2]; return o; }
                case "setproperty": { var o = ((Obj)a[0]).Copy(); o[Must(a[1])] = a[2]; return o; }
                case "xml": return XDocument.Parse(Must(a[0]));
                // Text, or a whole number from count(): any other result (a list of nodes, a fraction, true or false) stops the test.
                case "xpath": { var r = ((XDocument)a[0]).XPathEvaluate(Must(a[1])); return r is string rs ? rs : r is double rd && rd == Math.Floor(rd) && Math.Abs(rd) < 1e15 ? (object)(long)rd : throw new DesignError("xpath() gave " + r.GetType().Name); }
                // parseDateTime(text, locale, format): only the one locale and format the flows use, read exactly; text that isn't such a date fails the action.
                case "parsedatetime":
                    {
                        if (a.Length != 3 || Must(a[1]) != "en-US" || Must(a[2]) != "MMMM d, yyyy") throw new DesignError("parseDateTime() with anything but 'en-US' and 'MMMM d, yyyy'");
                        if (!DateTime.TryParseExact(Must(a[0]), "MMMM d, yyyy", CultureInfo.GetCultureInfo("en-US"), DateTimeStyles.None, out var pd)) throw new FlowError("parseDateTime() of text that isn't a date: " + a[0]);
                        return DateTime.SpecifyKind(pd, DateTimeKind.Utc).ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture);
                    }
                case "startofday": { var d = Date(Must(a[0])); return new DateTime(d.Year, d.Month, d.Day, 0, 0, 0, DateTimeKind.Utc).ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture); }
                case "urihost": return new Uri(Must(a[0]), UriKind.Absolute).Host;
                case "ticks": return Date(Must(a[0])).Ticks;
                case "formatdatetime": return Date(Must(a[0])).ToString(Must(a[1]), CultureInfo.InvariantCulture);
                case "utcnow": return clock.ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture);
                case "trigger": { var o = new Obj(); o["startTime"] = start; return o; }
                case "parameters": return "(" + Must(a[0]) + ")";
                case "variables": return variables.TryGetValue(Must(a[0]), out var v) ? v : throw new DesignError("no variable " + a[0]);
                case "item": return itemStack.Peek();
                case "items": return loopItems.TryGetValue(Must(a[0]), out var li) ? li : throw new DesignError("items() outside its loop: " + a[0]);
                case "actions": return ActionView(Must(a[0]));
                case "outputs": return Done(Must(a[0])).Outputs;
                case "body": { var o = Done(Must(a[0])).Outputs; return o is Obj b && b.Has("body") ? b["body"] : o; }
                default: throw new DesignError($"unknown function {f}()");
            }
        }
        internal static object Property(object o, object k, bool safe)
        {
            if (o == null) return safe ? null : throw new FlowError($"can't read '{k}' of nothing");
            if (k is long i) { var l = List(o, "[]"); return i >= 0 && i < l.Count ? l[(int)i] : throw new FlowError($"no item {i}"); }
            if (o is Obj b) return b.Has((string)k) ? b[(string)k] : safe ? null : throw new FlowError($"no property '{k}'");
            throw new FlowError($"can't read '{k}' of {J.Text(o)}");
        }
    }

    public abstract class Node { public abstract object Eval(FlowRunner r); }
    class Lit : Node { public object V; public override object Eval(FlowRunner r) => V; }
    class Fn : Node { public string F; public Node[] A; public override object Eval(FlowRunner r) => r.Call(F, A); }
    class Prop : Node { public Node O, K; public bool Safe; public override object Eval(FlowRunner r) => FlowRunner.Property(O.Eval(r), K.Eval(r), Safe); }
    class Parser
    {
        readonly string s; int i; public Parser(string s) { this.s = s; }
        public Node All() { var n = Expr(); Gap(); return i == s.Length ? n : throw new DesignError($"unexpected text at {i}: {s.Substring(i, Math.Min(40, s.Length - i))}"); }
        void Gap() { while (i < s.Length && char.IsWhiteSpace(s[i])) i++; }
        char Next => i < s.Length ? s[i] : '\0';
        Node Expr()
        {
            Gap(); Node n;
            if (Next == '\'') { var b = new StringBuilder(); i++; while (true) { if (i >= s.Length) throw new DesignError("unclosed text"); if (s[i] == '\'') { if (i + 1 < s.Length && s[i + 1] == '\'') { b.Append('\''); i += 2; continue; } i++; break; } b.Append(s[i++]); } n = new Lit { V = b.ToString() }; }
            else if (char.IsDigit(Next) || Next == '-') { var j = i++; while (char.IsDigit(Next)) i++; n = new Lit { V = long.Parse(s.Substring(j, i - j), CultureInfo.InvariantCulture) }; }
            else if (char.IsLetter(Next))
            {
                var j = i; while (char.IsLetterOrDigit(Next)) i++; var w = s.Substring(j, i - j).ToLowerInvariant(); Gap();
                if (Next == '(') { i++; var a = new List<Node>(); Gap(); if (Next == ')') i++; else while (true) { a.Add(Expr()); Gap(); var c = Next; i++; if (c == ')') break; if (c != ',') throw new DesignError($"expected , or ) at {i}"); } if (w == "createarray" && a.Count == 0) throw new DesignError("createArray() with nothing is refused"); n = new Fn { F = w, A = a.ToArray() }; }
                else n = w switch { "true" => new Lit { V = true }, "false" => new Lit { V = false }, "null" => new Lit(), _ => throw new DesignError("unknown word " + w) };
            }
            else throw new DesignError($"unexpected '{Next}' at {i} in {s.Substring(0, Math.Min(80, s.Length))}");
            while (true)
            {
                var safe = Next == '?'; if (safe) i++;
                if (Next != '[') { if (safe) throw new DesignError("? without ["); return n; }
                i++; var k = Expr(); Gap(); if (Next != ']') throw new DesignError("expected ]"); i++; n = new Prop { O = n, K = k, Safe = safe };
            }
        }
    }

    // Made-up Dataverse tables and a made-up inventory, with faults to order.
    public class World
    {
        public DateTime Clock; public int PageSize = 1000;
        public readonly Dictionary<string, List<Obj>> Tables = new(); public readonly Dictionary<string, Dictionary<string, long>> Columns = new();   // table -> column -> max length (0 = none)
        public List<Obj> Inventory = new(); public readonly Dictionary<string, Obj> Environments = new();
        public readonly Dictionary<string, string> Pages = new(StringComparer.Ordinal);   // address -> the text an Http GET of it returns
        // Faults, by item id in lower case or by action name.
        public HashSet<string> Missed = new(), Repeated = new(), FailedParts = new(), FailedActions = new(), CutShort = new(), FailedOnce = new(); public int FailPartAfterPages = 0;
        public bool TextErrors = false;   // a failed call's body is plain text, as from a gateway, not {"error":{"message"}}
        public Dictionary<string, string> FailSave = new(); public int FailFirst = 0; public HashSet<string> FailDates = new();
        public Dictionary<string, HashSet<string>> Finds = new();                                            // action -> the only ids it finds
        public readonly List<(string Action, DateTime At)> Asked = new(); public int Writes = 0;
        readonly Dictionary<string, int> pages = new(); int ids = 0, firstWrites = 0;

        public List<Obj> Table(string n) { if (!Tables.TryGetValue(n, out var t)) Tables[n] = t = new(); return t; }
        public static string IdOf(Obj item) => ((string)((Obj)item["properties"])["environmentId"] + "|" + (string)item["name"] + "|").ToLowerInvariant();
        static string KeyColumn(string table) => table.EndsWith("statuses") ? table.Substring(0, table.Length - 2) + "id" : table.EndsWith("ies") ? table.Substring(0, table.Length - 3) + "yid" : table.Substring(0, table.Length - 1) + "id";
        public string NewId() => $"00000000-0000-0000-0000-{++ids:000000000000}";

        public object Call(string action, string op, Obj p, bool paged)
        {
            if (FailedActions.Contains(action) || FailedOnce.Remove(action)) throw new FlowError($"{action} was made to fail");
            if (op == "QueryResources") return Query(action, p);
            var table = (string)p["entityName"]; if (!Columns.TryGetValue(table, out var cols)) throw new DesignError("no table " + table);
            var key = KeyColumn(table); var rows = Table(table);
            if (op == "ListRecords")
            {
                var filter = new Filter(this, p["$filter"] as string); var q = rows.Where(filter.Matches).ToList();
                foreach (var c in ((string)p["$select"]).Split(',')) if (c != key && !cols.ContainsKey(c) && !Regex.IsMatch(c, "^_crdr_[a-z]+_value$")) throw new FlowError($"{table} has no column {c}");
                if (p["$orderby"] is string by)
                {
                    var f = by.Split(' ')[0]; if (!cols.ContainsKey(f)) throw new FlowError("no column " + f);
                    q = (by.EndsWith(" desc") ? q.OrderByDescending(x => Str(x[f]), StringComparer.OrdinalIgnoreCase) : q.OrderBy(x => Str(x[f]), StringComparer.OrdinalIgnoreCase)).ToList();
                }
                if (p["$top"] is long top) q = q.Take((int)top).ToList(); else if (!paged) q = q.Take(5000).ToList();
                // $expand of a row this row points to, in the one form the flows use: name($select=columns). The made-up row
                // holds the other row under that name; only the columns asked for come back (the digest flows' tests).
                var expands = new List<(string Name, string[] Columns)>();
                if (p["$expand"] is string ex)
                {
                    var m = Regex.Match(ex, @"^([A-Za-z_]+)\(\$select=([A-Za-z_,]+)\)$"); if (!m.Success) throw new DesignError("unknown $expand: " + ex);
                    expands.Add((m.Groups[1].Value, m.Groups[2].Value.Split(',')));
                }
                var o = new Obj(); o["value"] = q.Select(x =>
                {
                    var r = new Obj(); r[key] = x[key]; foreach (var c in ((string)p["$select"]).Split(',')) r[c] = x[c];
                    foreach (var e in expands) if (x[e.Name] is Obj other) { var s = new Obj(); foreach (var c in e.Columns) s[c] = other[c]; r[e.Name] = s; }
                    return (object)r;
                }).ToList(); return o;
            }
            Writes++;
            if (op == "DeleteRecord") { var d = Find(rows, key, p); rows.Remove(d); return null; }
            var row = op == "CreateRecord" ? new Obj() : op == "UpdateRecord" ? Find(rows, key, p).Copy() : throw new DesignError("unknown operation " + op);
            foreach (var k in p.Keys.Where(k => k.StartsWith("item/")))
            {
                var c = k.Substring(5); var v = p[k];
                if (c.EndsWith("@odata.bind")) { var m = Regex.Match((string)v, @"^/crdr_[a-z]+\((.+)\)$"); if (!m.Success) throw new FlowError("bad link " + v); row["_" + c.Split('@')[0] + "_value"] = m.Groups[1].Value; continue; }
                if (!cols.TryGetValue(c, out var max)) throw new FlowError($"{table} has no column {c}");
                if (v is string s && max > 0 && s.Length > max) throw new FlowError($"{c} holds {max} characters, given {s.Length}");
                row[c] = v;
            }
            if (table == "crdr_assets") CheckAsset(op, p, row, rows);
            if (op == "CreateRecord") { row[key] = NewId(); rows.Add(row); } else { var i = rows.FindIndex(x => Equals(x[key], row[key])); rows[i] = row; }
            return row;
        }
        static string Str(object v) => v as string ?? (v == null ? "" : J.Text(v));
        static Obj Find(List<Obj> rows, string key, Obj p) => rows.FirstOrDefault(x => p["recordId"] != null && Equals(x[key], p["recordId"])) ?? throw new FlowError("no such row: " + J.Text(p["recordId"]));
        void CheckAsset(string op, Obj p, Obj row, List<Obj> rows)
        {
            var id = ((string)row["crdr_sourceid"]).ToLowerInvariant();
            if (op == "CreateRecord" && rows.Any(x => ((string)x["crdr_sourceid"]).ToLowerInvariant() == id)) throw new FlowError("a row with this source id exists: " + id);
            FailSave.TryGetValue(id, out var how);
            if (p.Has("item/crdr_name"))
            {
                if (p["item/crdr_collectedkey"] != null || !p.Has("item/crdr_collectedkey")) throw new DesignError("the first write must empty the copy");
                if (firstWrites++ < FailFirst || how == "before") throw new FlowError("made to fail before its row is written");
            }
            else if (p["item/crdr_collectedkey"] != null && how == "partway") throw new FlowError("made to fail part way");
            else if (p.Has("item/crdr_gonesince") && FailDates.Contains(id)) throw new FlowError("made to fail when its dates are written");
        }

        // A quoted value in the inventory's language: a backslash comes before a quote or another backslash (tried live, 2026-12-16).
        static string Unquote(string v) => Regex.Match(v, @"^'((?:[^'\\]|\\['\\])*)'$") is { Success: true } m ? Regex.Replace(m.Groups[1].Value, @"\\(.)", "$1") : throw new FlowError("values must be quoted once");

        // The inventory. Only the expressions known to work (spike T15) or tried live are understood.
        object Query(string action, Obj p)
        {
            if ((string)p["body/TableName"] != "PowerPlatformResources") throw new DesignError("unknown inventory table");
            Asked.Add((action, Clock));
            var names = false; string part = null; var counted = false; var sorted = false;
            var rows = Inventory.Select(x => x.Copy()).Reverse().ToList();   // no order of its own
            foreach (Obj c in (List<object>)p["body/Clauses"])
            {
                if (c.Keys[0] != "$type") throw new DesignError("'$type' must come first");
                var field = c["FieldName"] as string;
                switch ((string)c["$type"])
                {
                    case "extend":
                        var e = (string)c["Expression"]; var after = Regex.Match(e, @"^strcmp\(sortKey, (.*)\)$");
                        Func<Obj, object> make = e switch
                        {
                            "tolower(tostring(properties.environmentId))" => x => ((string)((Obj)x["properties"])["environmentId"]).ToLowerInvariant(),
                            "strcat(tolower(tostring(properties.environmentId)), '|', tolower(name))" => x => IdOf(x).TrimEnd('|'),
                            "iff(indexof('0123456789abcdef', substring(tolower(name), 0, 1)) >= 0, substring(tolower(name), 0, 1), 'other')" => x => { var f = ((string)x["name"]).ToLowerInvariant().Substring(0, 1); return "0123456789abcdef".Contains(f) ? f : "other"; },
                            _ => after.Success ? x => (long)Math.Sign(string.CompareOrdinal((string)x["sortKey"], Unquote(after.Groups[1].Value))) : throw new DesignError("unknown inventory expression: " + e)
                        };
                        foreach (var x in rows) x[field] = make(x); break;
                    case "join":
                        if ((string)c["JoinKind"] != "leftouter") throw new DesignError("unknown join");
                        foreach (var x in rows) if (Environments.TryGetValue((string)x["joinKey"], out var en)) foreach (var k in en.Keys) x[k] = en[k]; break;
                    case "where":
                        var values = ((List<object>)c["Values"]).Select(v => (string)v).ToList(); var op = (string)c["Operator"];
                        var set = (op == ">" ? values : values.Select(Unquote)).ToHashSet(StringComparer.OrdinalIgnoreCase);
                        if (field is "sortKey" or "name" && op == "in~") names = true; if (field == "part") part = Unquote(values.Single());
                        rows = rows.Where(x => op switch { "!in~" => !set.Contains((string)x[field]), "in~" => set.Contains((string)x[field]), "==" => (string)x[field] == Unquote(values.Single()), ">" => (long)x[field] > long.Parse(values.Single()), _ => throw new DesignError("unknown operator " + op) }).ToList(); break;
                    case "orderby": if (J.Text(c["FieldNamesAscDesc"]) != "{\"sortKey\":\"asc\"}") throw new DesignError("unknown order"); rows = rows.OrderBy(x => (string)x["sortKey"], StringComparer.Ordinal).ToList(); sorted = true; break;
                    case "summarize":
                        if (J.Text(c["SummarizeClauseExpression"]) != "{\"OperatorName\":\"count\",\"OperatorFieldName\":\"n\",\"FieldList\":[\"part\"]}") throw new DesignError("unknown summary");
                        rows = rows.GroupBy(x => (string)x["part"]).Select(g => { var o = new Obj(); o["part"] = g.Key; o["n"] = (long)g.Count(); return o; }).ToList(); counted = true; break;
                    default: throw new DesignError("unknown clause " + c["$type"]);
                }
            }
            if (!names && !counted)
            {
                if (part == null || !sorted) throw new DesignError("a page must be of one part, in order");
                pages[part] = pages.GetValueOrDefault(part) + 1;
                if (FailedParts.Contains(part) && pages[part] > FailPartAfterPages) throw new FlowError($"part {part} was made to fail");
                rows = rows.Where(x => !Missed.Contains(IdOf(x))).ToList();
            }
            if (Finds.TryGetValue(action, out var only)) rows = rows.Where(x => only.Contains(IdOf(x))).ToList();
            rows = rows.Take((int)Math.Min((long)p["body/Options/Top"], counted || names ? 1000 : PageSize)).ToList();
            if (!names && !counted) rows = rows.SelectMany(x => Repeated.Contains(IdOf(x)) ? new[] { x, x } : new[] { x }).ToList();
            var cut = CutShort.Contains(action); if (cut) rows = rows.Take(rows.Count / 2).ToList();   // says there's a second page
            var r = new Obj(); r["data"] = rows.Cast<object>().ToList(); r["skipToken"] = cut ? "more" : ""; return r;
        }
    }

    // The part of OData the flow's filters use. Text is compared without regard to case, as Dataverse does.
    class Filter
    {
        readonly List<string> t; int i; readonly World w; readonly Dictionary<string, object> empty = new();
        public Filter(World w, string s) { this.w = w; t = s == null ? null : Regex.Matches(s, @"'(?:[^']|'')*'|[A-Za-z0-9_\-/:.]+|[(),]").Select(m => m.Value).ToList(); }
        public bool Matches(Obj row) { if (t == null) return true; i = 0; var r = Or(row); if (i != t.Count) throw new FlowError("bad filter near " + t[i]); return r; }
        bool Or(Obj r) { var v = And(r); while (i < t.Count && t[i] == "or") { i++; v = And(r) | v; } return v; }
        bool And(Obj r) { var v = Not(r); while (i < t.Count && t[i] == "and") { i++; v = Not(r) & v; } return v; }
        bool Not(Obj r) { if (t[i] == "not") { i++; return !Not(r); } return One(r); }
        bool One(Obj r)
        {
            if (t[i] == "(") { i++; var v = Or(r); Take(")"); return v; }
            if (t[i] == "contains" || t[i] == "startswith")
            {
                var f = t[i++]; Take("("); var a = Field(r, t[i++]) as string ?? ""; Take(","); var b = Text(t[i++]); Take(")");
                return f == "contains" ? a.Contains(b, StringComparison.OrdinalIgnoreCase) : a.StartsWith(b, StringComparison.OrdinalIgnoreCase);
            }
            var left = Field(r, t[i++]); var op = t[i++]; var raw = t[i++];
            var same = raw == "null" ? left == null : left != null && string.Equals(left as string ?? J.Text(left), raw.StartsWith("'") ? Text(raw) : raw, StringComparison.OrdinalIgnoreCase);
            if (op == "ne" && left == null && raw != "null") throw new DesignError("'ne' against an empty column: check what Dataverse does first");
            if (op == "ge" || op == "gt" || op == "le" || op == "lt")
            {
                // Dates only: a row with no date never matches, as in Dataverse.
                if (left == null) return false;
                var c = FlowRunner.Date(left as string ?? throw new DesignError("'" + op + "' on anything but a date")).CompareTo(FlowRunner.Date(raw));
                return op == "ge" ? c >= 0 : op == "gt" ? c > 0 : op == "le" ? c <= 0 : c < 0;
            }
            return op == "eq" ? same : op == "ne" ? !same : throw new DesignError("unknown comparison " + op);
        }
        object Field(Obj r, string n) => Regex.IsMatch(n, "^_?crdr_[a-z_]+$") ? r[n] : throw new DesignError("unknown field " + n);
        static string Text(string s) => s.Substring(1, s.Length - 2).Replace("''", "'");
        void Take(string s) { if (t[i] != s) throw new FlowError("bad filter: expected " + s); i++; }
    }
}
