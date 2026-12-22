"""Tests for collect/errors.py, the page's "Error messages" section."""
import copy
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "collect"))
import collect as C  # noqa: E402
import errors as E  # noqa: E402

LOG = "https://github.com/Smith-synapsis-ai/lab-p007-sha256-bench/actions/runs/1/job/2"
MISMATCH = "fatal: mismatched algorithms: client sha1; server sha256"


def rec(rid, status, details=(), name=None, evidence="x", checks=None, stale=False):
    return {"id": rid, "name": name or rid, "status": status, "subject_version": "1.0", "run_url": LOG,
            "evidence": evidence, "stale": stale,
            "checks": checks if checks is not None else [{"name": "c", "ok": False, "detail": d} for d in details]}


def matrix(*recs):
    return {"results": list(recs)}


def article(page, slug):
    m = re.search(rf'<article class="err" id="error-{slug}">.*?</article>', page, re.S)
    assert m, slug
    return m.group(0)


def test_probe_wrapping_is_removed_from_the_line():
    assert E.clean_line(f"exit 128 {MISMATCH}; cache repos afterwards: ab=sha1 ") == MISMATCH
    assert E.clean_line(f"exit 3 {MISMATCH}; it works without the setting") == MISMATCH
    assert E.clean_line("err=unknown extension: objectformat") == "unknown extension: objectformat"


def test_tools_with_the_same_line_share_one_entry():
    page = E.errors_html(matrix(rec("pkg/uv", "fail", [f"exit 1 {MISMATCH}", f"exit 2 {MISMATCH}"], "uv"),
                                rec("pkg/cargo-git-cli", "fail", [f"exit 101 {MISMATCH}"], "Cargo")))
    a = article(page, "mismatched-algorithms-client-sha1-server-sha256")
    assert page.count("<article") == 1
    assert MISMATCH in a and 'href="#pkg--uv"' in a and 'href="#pkg--cargo-git-cli"' in a
    assert "no tested workaround yet" in a


def test_a_workaround_works_only_while_its_probe_says_so():
    wid = "tool/pre-commit-default-object-format"
    base = rec("tool/pre-commit-hook-repo", "fail", [f"exit 3 {MISMATCH}"])
    works = rec(wid, "partial", ["exit 3 fatal: mismatched algorithms: client sha256; server sha1"])
    slug = "mismatched-algorithms-client-sha1-server-sha256"
    a = article(E.errors_html(matrix(base, works)), slug)
    assert "<b>works</b>" in a and "Set it only for the run" in a
    fails = copy.deepcopy(works) | {"status": "fail"}
    a = article(E.errors_html(matrix(base, fails)), slug)
    assert "no tested workaround yet" in a and "<b>does not work</b>" in a
    assert "Set it only for the run" not in a  # a remark never outlives its evidence
    for gone in (works | {"stale": True}, works | {"status": "error"}):
        a = article(E.errors_html(matrix(base, gone)), slug)
        assert "no tested workaround yet" in a and "<b>works</b>" not in a


def test_error_seen_only_in_a_workaround_probe_is_labelled():
    page = E.errors_html(matrix(rec("pkg/uv-git-default-hash", "fail",
                                    ["exit 1 Object ID must be exactly 40 hex characters"])))
    assert "Seen only while testing a workaround" in article(page, "object-id-must-be-exactly-40-hex-characters")


def test_unknown_error_is_listed_without_a_cause_and_with_a_stable_anchor():
    one = "exit 1 fatal: new thing broke in /tmp/work-12/x for 2fcbdc65a910b8083318a8f065d136845b4839c0"
    two = one.replace("work-12", "work-99").replace("2fcbdc65", "11111111")
    slugs = [E.collect_errors(matrix(rec("tool/x", "fail", [d])))[0][0]["slug"] for d in (one, two)]
    assert slugs[0] == slugs[1] == "fatal-new-thing-broke-in-for"
    a = article(E.errors_html(matrix(rec("tool/x", "fail", [one]))), slugs[0])
    assert "not established yet" in a and "no tested workaround yet" in a


def test_different_wrappings_show_the_shared_part_and_every_full_line():
    lines = ["GitError: unknown remote object format 'sha256'",
             "unknown remote object format 'sha256'; class=Invalid (3)"]
    a = article(E.errors_html(matrix(rec("library/pygit2", "fail", [lines[0]]),
                                     rec("pkg/cargo-libgit2", "fail", ["exit 101 " + lines[1]]))),
                "unknown-remote-object-format-sha256")
    import html
    assert "<h3><code>unknown remote object format &#x27;sha256&#x27;</code>" in a
    assert all(html.escape(x) in a for x in lines)


def test_passing_and_errored_probes_are_ignored_and_silent_ones_named():
    page = E.errors_html(matrix(rec("tool/a", "pass", [MISMATCH]), rec("tool/b", "error", [MISMATCH])))
    assert "<article" not in page
    page = E.errors_html(matrix(rec("pkg/uv", "fail", [MISMATCH]),
                                rec("library/simple-git", "partial", ["commit() -> 'abc' (40 chars)"])))
    assert "without an error line" in page and 'href="#library--simple-git"' in page


def test_error_line_is_escaped():
    page = E.errors_html(matrix(rec("tool/x", "fail", ["fatal: <script>alert(1)</script>"])))
    assert "<script>" not in page


def test_known_table_is_consistent():
    slugs = [k["slug"] for k in E.KNOWN]
    assert len(slugs) == len(set(slugs))
    probes = os.path.join(ROOT, "probes", "tools", "probes.txt")
    ids = set(open(probes).read().split())
    for k in E.KNOWN:
        re.compile(k["pattern"])
        assert k["cause"] is None or k["cause"].endswith(".")
        for rid, _, remarks in k.get("workarounds", []):
            assert rid in ids and rid in E.WORKAROUND_PROBES
            assert set(remarks) <= {"pass", "partial", "fail"}
        for rid, _ in k.get("related", []):
            assert rid in ids


def test_every_error_line_in_the_published_matrix_has_an_entry():
    with open(os.path.join(ROOT, "data", "matrix.json"), encoding="utf-8") as fh:
        m = json.load(fh)
    page = E.errors_html(m)
    ids = re.findall(r'id="(error-[^"]+)"', page)
    assert len(ids) == len(set(ids))
    groups, silent = E.collect_errors(m)
    shown = {r["id"] for g in groups for r in g["records"]} | {r["id"] for r in silent}
    assert shown == {r["id"] for r in m["results"] if r["status"] in ("fail", "partial")}


def test_workaround_probes_are_not_compared_with_qnighys_entry():
    assert "agrees" in C.compare_note("fail", "D", "pkg/uv")
    assert "not a verdict" in C.compare_note("fail", "D", "pkg/uv-git-default-hash")
