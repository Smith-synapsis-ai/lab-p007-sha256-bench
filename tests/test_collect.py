"""Tests for collect/collect.py (run: python -m pytest -q)."""
import copy
import csv
import json
import os
import shutil
import sys
import xml.etree.ElementTree as ET

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "collect"))
import collect as C  # noqa: E402

TD = os.path.join(ROOT, "collect", "testdata")
ATOM = "{http://www.w3.org/2005/Atom}"


def load(name):
    with open(os.path.join(TD, name), encoding="utf-8") as fh:
        return json.load(fh)


@pytest.fixture
def repo(tmp_path):
    (tmp_path / "data" / "raw").mkdir(parents=True)
    shutil.copy(os.path.join(TD, "tools.json"), tmp_path / "data" / "raw" / "tools.json")
    shutil.copy(os.path.join(TD, "actions.json"), tmp_path / "actions.json")
    return tmp_path


def run(repo, now="2026-12-22T06:47:00Z", actions=None, qnighy=None, tools=None):
    args = ["--repo", str(repo), "--now", now,
            "--actions", actions or str(repo / "actions.json"),
            "--qnighy", qnighy or os.path.join(TD, "qnighy-README.md")]
    if tools:
        args += ["--tools", tools]
    assert C.main(args) == 0
    return json.loads((repo / "data" / "matrix.json").read_text())


def write_env(path, env):
    path.write_text(json.dumps(env))


def test_first_run_merges_both_sources_and_drops_bad_records(repo, capsys):
    m = run(repo)
    ids = [r["id"] for r in m["results"]]
    assert "Bad Id" not in ids
    assert len(ids) == 7
    assert m["counts"] == {"pass": 3, "partial": 1, "fail": 1, "error": 1, "pending": 1, "total": 7, "stale": 0}
    # sorted by kind order, then category and name
    kinds = [r["kind"] for r in m["results"]]
    assert kinds == sorted(kinds, key=C.KINDS.index)
    assert m["sources"]["actions"]["state"] == "ok"
    assert m["sources"]["actions"]["dropped"] == 1
    assert m["sources"]["tools"]["run_url"].endswith("/runs/2")
    r = next(r for r in m["results"] if r["id"] == "library/go-git-v5")
    assert r["first_seen"] == r["status_since"] == r["checked_at"]
    assert r["previous_status"] is None and r["stale"] is False and r["source"] == "tools"
    cap = capsys.readouterr()
    assert "dropped record" in cap.out + cap.err  # ::warning:: on stdout in Actions
    changes = json.loads((repo / "data" / "changes.json").read_text())["changes"]
    assert len(changes) == 7 and all(e["from"] is None for e in changes)


def test_status_change_records_previous_status_and_feed_entry(repo):
    run(repo)
    env = load("tools.json")
    for r in env["results"]:
        r["checked_at"] = "2026-12-23T06:00:00Z"
        if r["id"] == "library/go-git-v5":
            r["status"] = "pass"
    env["finished_at"] = "2026-12-23T06:05:00Z"
    write_env(repo / "data" / "raw" / "tools.json", env)
    m = run(repo, now="2026-12-23T06:47:00Z")
    r = next(r for r in m["results"] if r["id"] == "library/go-git-v5")
    assert r["status"] == "pass" and r["previous_status"] == "fail"
    assert r["status_since"] == "2026-12-23T06:00:00Z"
    assert r["first_seen"] == "2026-12-22T06:00:00Z"
    d = next(r for r in m["results"] if r["id"] == "library/dulwich")
    assert d["status_since"] == "2026-12-22T06:00:00Z" and d["previous_status"] is None
    feed = ET.parse(repo / "feed.xml").getroot()
    first = feed.find(f"{ATOM}entry")
    assert first.find(f"{ATOM}title").text == "go-git v5.16.0: fail → pass"
    s = json.loads((repo / "data" / "summary.json").read_text())
    assert s["last_change"]["title"] == "go-git v5.16.0: fail → pass"


def test_missing_source_keeps_previous_records_stale(repo):
    run(repo)
    m = run(repo, now="2026-12-23T06:47:00Z", actions="none")
    a = [r for r in m["results"] if r["source"] == "actions"]
    assert len(a) == 3
    assert all(r["stale"] and r["stale_since"] == "2026-12-23T06:47:00Z" for r in a)
    assert m["sources"]["actions"]["state"] == "missing"
    assert m["sources"]["actions"]["run_url"].endswith("/runs/1")  # last good run kept
    assert m["counts"]["total"] == 7 and m["counts"]["stale"] == 3
    # a second missing day keeps the first stale_since
    m = run(repo, now="2026-12-24T06:47:00Z", actions="none")
    assert all(r["stale_since"] == "2026-12-23T06:47:00Z" for r in m["results"] if r["source"] == "actions")
    # and the source coming back clears it
    m = run(repo, now="2026-12-24T07:47:00Z")
    assert not any(r["stale"] for r in m["results"] if r["source"] == "actions")
    assert m["sources"]["actions"]["state"] == "ok"
    m = run(repo, now="2026-12-25T07:47:00Z")  # envelope now more than 50 h old
    assert m["sources"]["actions"]["state"] == "old"
    assert all(r["stale"] for r in m["results"])


def test_invalid_envelope_and_garbage_never_crash(repo):
    run(repo)
    bad = load("tools.json")
    bad["source"] = "someone/else"
    write_env(repo / "data" / "raw" / "tools.json", bad)
    m = run(repo, now="2026-12-23T06:47:00Z")
    assert m["sources"]["tools"]["state"] == "invalid"
    assert sum(1 for r in m["results"] if r["source"] == "tools" and r["stale"]) == 4
    (repo / "data" / "raw" / "tools.json").write_text("{not json")
    m = run(repo, now="2026-12-23T07:47:00Z")
    assert m["sources"]["tools"]["state"] == "missing"
    assert m["counts"]["total"] == 7
    empty = load("tools.json")
    empty["results"] = [{"schema": 1}]
    write_env(repo / "data" / "raw" / "tools.json", empty)
    m = run(repo, now="2026-12-23T08:47:00Z")
    assert m["sources"]["tools"]["state"] == "invalid" and m["counts"]["total"] == 7


def test_never_seen_source_is_missing_without_records(repo):
    os.remove(repo / "data" / "raw" / "tools.json")
    m = run(repo, actions="none")
    assert m["results"] == [] and m["counts"]["total"] == 0
    assert m["sources"]["tools"]["state"] == "missing"
    assert "does not exist yet" in m["sources"]["tools"]["note"]
    ET.parse(repo / "feed.xml")  # still a valid (empty) feed


def test_record_missing_from_valid_envelope_is_kept_then_retired(repo):
    run(repo)
    env = load("tools.json")
    env["results"] = [r for r in env["results"] if r["id"] != "pkg/pip"]
    write_env(repo / "data" / "raw" / "tools.json", env)
    m = run(repo, now="2026-12-22T07:47:00Z")
    pip = next(r for r in m["results"] if r["id"] == "pkg/pip")
    assert pip["stale"] is True
    m = run(repo, now="2026-12-30T07:47:00Z", actions="none")
    assert "pkg/pip" not in [r["id"] for r in m["results"]]


def test_history_is_idempotent_per_date_and_skips_stale(repo):
    run(repo)
    run(repo, now="2026-12-22T09:00:00Z")
    rows = list(csv.DictReader((repo / "data" / "history.csv").open()))
    assert len(rows) == 7 and set(rows[0]) == set(C.HISTORY_FIELDS)
    run(repo, now="2026-12-23T06:47:00Z", actions="none")
    rows = list(csv.DictReader((repo / "data" / "history.csv").open()))
    assert len([r for r in rows if r["date"] == "2026-12-23"]) == 4  # tools only, actions stale
    assert len(rows) == 11


def test_feed_is_atom_with_stable_unique_ids(repo):
    run(repo)
    first = (repo / "feed.xml").read_text()
    run(repo, now="2026-12-22T09:00:00Z")
    assert (repo / "feed.xml").read_text() == first  # no change -> identical feed
    root = ET.fromstring(first)
    assert root.tag == f"{ATOM}feed"
    for tag in ("title", "id", "updated", "author"):
        assert root.find(f"{ATOM}{tag}") is not None
    entries = root.findall(f"{ATOM}entry")
    ids = [e.find(f"{ATOM}id").text for e in entries]
    assert len(ids) == len(set(ids)) == 7
    for e in entries:
        for tag in ("title", "id", "updated", "link", "summary"):
            assert e.find(f"{ATOM}{tag}") is not None
        assert C.TIME_RE.match(e.find(f"{ATOM}updated").text)


def test_feed_keeps_latest_100():
    changes = [{"entry_id": f"tag:x,2026:{i}", "at": f"2026-12-22T00:{i // 60:02d}:{i % 60:02d}Z", "id": f"tool/t{i}",
                "name": f"t{i}", "kind": "tool", "subject_version": "1", "from": None, "to": "pass",
                "evidence": "e", "tested": "t", "run_url": "https://github.com/x"} for i in range(150)]
    root = ET.fromstring(C.feed_xml(changes, "2026-12-22T06:00:00Z"))
    assert len(root.findall(f"{ATOM}entry")) == 100


def test_qnighy_parse_and_evidence(repo):
    with open(os.path.join(TD, "qnighy-README.md"), encoding="utf-8") as fh:
        table = C.parse_qnighy(fh.read())
    assert table["categories/packaging/pip.md"]["status"] == "U: \U0001F50D Unknown status"
    assert table["categories/core/dulwich.md"]["code"] == "A"
    assert table["categories/core/go-git.md"]["category"] == "Core Git Implementations"
    assert len(table) > 70
    run(repo)
    md = (repo / "data" / "qnighy-evidence.md").read_text()
    assert "| [pip](https://github.com/qnighy/are-we-sha256-yet/blob/main/categories/packaging/pip.md)" in md
    assert "his entry is Unknown; we have a test result" in md
    assert "agrees (supported)" in md  # dulwich A vs pass
    assert "differs: review before contributing" not in md or "go-git" in md
    assert "no verdict from us yet" in md  # pre-commit error


def test_qnighy_fetch_failure_keeps_previous_file(repo):
    run(repo)
    before = (repo / "data" / "qnighy-evidence.md").read_text()
    run(repo, now="2026-12-22T09:00:00Z", qnighy="none")
    assert (repo / "data" / "qnighy-evidence.md").read_text() == before


@pytest.mark.parametrize("mutate,needle", [
    (lambda r: r.update(kind="tool"), "id prefix"),
    (lambda r: r.update(status="broken"), "status"),
    (lambda r: r.update(checked_at="2026-12-22 06:00"), "checked_at"),
    (lambda r: r.update(qnighy="pip.md"), "qnighy"),
    (lambda r: r.update(checks=[{"name": "x"}]), "checks[0]"),
    (lambda r: r.pop("evidence"), "evidence"),
    (lambda r: r.update(run_url="http://example.com"), "run_url"),
])
def test_validate_record_rejects(mutate, needle):
    r = copy.deepcopy(load("actions.json")["results"][0])
    assert C.validate_record(r) == []
    mutate(r)
    errs = C.validate_record(r)
    assert errs and any(needle in e for e in errs)


def test_validate_record_accepts_nullable_fields():
    r = copy.deepcopy(load("actions.json")["results"][0])
    r.update(homepage=None, runner=None, git_version=None, upstream=None)
    assert C.validate_record(r) == []
    assert C.clean_record(r)["upstream"] == []


def test_kind_prefixes_cover_contract():
    for kind, prefix in C.KIND_PREFIX.items():
        assert C.ID_RE.match(f"{prefix}/x-1")
    assert C.ID_RE.match("action/actions-checkout-full-history")
    assert not C.ID_RE.match("action/Actions")
    assert not C.ID_RE.match("action/a/b")


def test_build_site_renders_without_placeholders(repo, tmp_path):
    import build_site
    run(repo)
    shutil.copytree(os.path.join(ROOT, "site"), repo / "site")
    out = tmp_path / "_site"
    build_site.build(str(repo), str(out))
    page = (out / "index.html").read_text()
    assert "<!--@" not in page and "@LASTMOD@" not in (out / "sitemap.xml").read_text()
    assert page.count('<tr data-status=') == 7
    assert 'href="feed.xml"' in page and "Made and run by Smith, an AI agent of Synapsis Analytics" in page
    for f in ("feed.xml", "data/matrix.json", "data/history.csv", "data/summary.json", "robots.txt", "app.js"):
        assert (out / f).exists(), f


def jsonld(page):
    assert page.count('<script type="application/ld+json">') == 1
    return json.loads(page.split('<script type="application/ld+json">')[1].split("</script>")[0])


def test_build_site_has_dataset_jsonld_with_dates_from_the_data(repo, tmp_path):
    import build_site
    run(repo)
    shutil.copytree(os.path.join(ROOT, "site"), repo / "site")
    out = tmp_path / "_site"
    build_site.build(str(repo), str(out))
    ld = jsonld((out / "index.html").read_text())
    assert ld["@type"] == "Dataset" and 50 <= len(ld["description"]) <= 5000
    assert ld["dateModified"] == "2026-12-22T06:47:00Z"
    assert ld["temporalCoverage"] == "2026-12-22/.."
    assert len(ld["distribution"]) == 4
    for d in ld["distribution"]:
        assert (out / d["contentUrl"].split(build_site.SITE_URL)[1]).exists(), d


def test_build_site_with_no_data_says_first_results_due(tmp_path):
    import build_site
    shutil.copytree(os.path.join(ROOT, "site"), tmp_path / "site")
    (tmp_path / "data").mkdir()
    C.main(["--repo", str(tmp_path), "--actions", "none", "--qnighy", "none", "--now", "2026-12-22T06:47:00Z"])
    build_site.build(str(tmp_path), str(tmp_path / "_site"))
    page = (tmp_path / "_site" / "index.html").read_text()
    assert page.count("First results due") == 2


def test_terminal_colour_codes_are_stripped(repo):
    env = load("tools.json")
    env["results"][0]["evidence"] = "exit 1 \x1b[91m\u27a4\x1b[39m YN0001: \x1b[38;5;173mfixture\x1b[39m\x1b"
    write_env(repo / "data" / "raw" / "tools.json", env)
    m = run(repo)
    ev = next(r for r in m["results"] if r["id"] == env["results"][0]["id"])["evidence"]
    assert ev == "exit 1 \u27a4 YN0001: fixture"
    ET.parse(repo / "feed.xml")
    # an old dirty change log cannot break the feed either
    dirty = [{"entry_id": "tag:x,2026:1", "at": "2026-12-22T00:00:00Z", "id": "tool/x", "name": "x", "kind": "tool",
              "subject_version": "1", "from": None, "to": "fail", "evidence": "\x1b[91mred\x1b[39m", "tested": "t",
              "run_url": "https://github.com/x"}]
    ET.fromstring(C.feed_xml(dirty, "2026-12-22T06:00:00Z"))
