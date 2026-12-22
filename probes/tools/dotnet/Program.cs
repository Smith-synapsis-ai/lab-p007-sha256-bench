// LibGit2Sharp probe (Smith Lab, LAB-P007).
using System;
using System.Linq;
using LibGit2Sharp;

static bool Check(string n, bool ok, string d, bool main) {
    d = (d ?? "").Replace('|', '/').Replace('\n', ' ');
    if (d.Length > 350) d = d.Substring(0, 350);
    Console.WriteLine($"CHECK|{(ok ? 1 : 0)}|{n}|{d}|{(main ? 1 : 0)}");
    return ok;
}
var (cli, url, dest, expect, count) = (args[0], args[1], args[2], args[3], int.Parse(args[4]));
void Probe(string label, Repository r, bool main) {
    try {
        var h = r.Head.Tip.Sha;
        Check($"{label}: HEAD is 64 hex and equals the CLI", h.Length == 64 && h == expect, $"HEAD {h}", main);
        var n = r.Commits.Count();
        Check($"{label}: walk the log", n == count, $"{n} commits (CLI {count})", main);
    } catch (Exception e) { Check($"{label}: HEAD/log", false, e.GetType().Name + ": " + e.Message, main); }
}
try { using var r = new Repository(cli); Check("open a git-CLI clone", true, "new Repository() ok", true); Probe("CLI clone", r, true); }
catch (Exception e) { Check("open a git-CLI clone", false, e.GetType().Name + ": " + e.Message, true); }
try { var p = Repository.Clone(url, dest); using var r = new Repository(p); Check("clone over HTTPS", true, "Repository.Clone ok", false); Probe("LibGit2Sharp clone", r, false); }
catch (Exception e) { Check("clone over HTTPS", false, e.GetType().Name + ": " + e.Message, false); }
Console.WriteLine("DONE");
