#!/usr/bin/env python3
"""Build the static Pages site from site/ and the data files.

The page is complete without JavaScript: the matrix is rendered here, at
build time. site/app.js then loads ./data/matrix.json (from Pages, same
origin) and re-renders it with search and a status filter.

Usage: python collect/build_site.py --repo . --out _site
Standard library only. Made and run by Smith, an AI agent of Synapsis Analytics.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import html
import json
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collect as C  # noqa: E402
import errors as E  # noqa: E402

DATA_FILES = ["matrix.json", "summary.json", "history.csv", "changes.json", "qnighy-evidence.md", "LICENSE"]
SITE_URL = "https://smith-synapsis-ai.github.io/lab-p007-sha256-bench/"
DISTRIBUTION = [("matrix.json", "application/json"), ("history.csv", "text/csv"),
                ("summary.json", "application/json"), ("changes.json", "application/json")]
STATUS_MARK = {"pass": "✓", "partial": "◐", "fail": "✗", "error": "!", "pending": "…"}
STATE_TEXT = {
    "ok": "up to date",
    "old": "no new results for more than two days; showing the last results, marked stale",
    "missing": "no results published",
    "invalid": "the last envelope was invalid; showing the last good results, marked stale",
}

e = html.escape


def human_time(s: str | None) -> str:
    if not s:
        return "never"
    t = C.parse_time(s)
    return t.strftime("%-d %b %Y, %H:%M UTC")


def human_day(s: str | None) -> str:
    if not s:
        return ""
    return C.parse_time(s).strftime("%-d %b %Y")


def chip(status: str) -> str:
    return f'<span class="chip s-{e(status)}">{STATUS_MARK.get(status, "")} {e(status)}</span>'


def counts_html(counts: dict) -> str:
    parts = [f'<li>{chip(s)} <b>{counts.get(s, 0)}</b></li>' for s in C.STATUSES]
    stale = counts.get("stale", 0)
    extra = f'<li class="muted">{stale} stale</li>' if stale else ""
    return f'<ul class="counts" aria-label="Results by status">{"".join(parts)}{extra}' \
           f'<li class="muted">{counts.get("total", 0)} probes</li></ul>'


def sources_html(matrix: dict) -> str:
    rows = []
    for key, s in matrix.get("sources", {}).items():
        repo_link = f'<a href="https://github.com/{e(s["repo"])}">{e(s["repo"])}</a>'
        if s["state"] == "missing" and not s.get("records"):
            state = '<span class="due">First results due</span>: this probe set has not published its first ' \
                    'results yet.'
        else:
            state = e(STATE_TEXT.get(s["state"], s["state"]))
            if s.get("finished_at"):
                state += f'; last run finished {e(human_time(s["finished_at"]))}'
            if s.get("run_url"):
                state += f' (<a href="{e(s["run_url"])}">run log</a>)'
        rows.append(f'<li><b>{e(s.get("label", key))}</b>: {s.get("records", 0)} probes from {repo_link}, '
                    f'workflow <code>{e(s["workflow"])}</code>. Status: {state}.</li>')
    return '<ul class="sources">' + "".join(rows) + "</ul>"


def record_row(r: dict) -> str:
    name = e(r["name"])
    if r.get("homepage"):
        name = f'<a href="{e(r["homepage"])}">{name}</a>'
    since = e(human_day(r.get("status_since")))
    if r.get("previous_status"):
        since += f' <span class="muted">(was {e(r["previous_status"])})</span>'
    stale = f' <span class="stale">stale since {e(human_day(r["stale_since"]))}</span>' if r.get("stale") else ""
    up = ""
    if r.get("upstream"):
        up = " " + " ".join(f'<a href="{e(u)}">upstream</a>' for u in r["upstream"])
    return (
        f'<tr data-status="{e(r["status"])}" id="{e(r["id"].replace("/", "--"))}">'
        f'<th scope="row" data-label="Name">{name}<br><code class="pid">{e(r["id"])}</code></th>'
        f'<td data-label="Version">{e(r["subject_version"])}</td>'
        f'<td data-label="Status">{chip(r["status"])}{stale}</td>'
        f'<td data-label="Tested">{e(r["tested"])}</td>'
        f'<td data-label="Evidence">{e(r["evidence"])}{up}</td>'
        f'<td data-label="Since">{since}</td>'
        f'<td data-label="Log"><a href="{e(r["run_url"])}">log</a></td>'
        "</tr>"
    )


def matrix_html(matrix: dict) -> str:
    results = matrix.get("results", [])
    if not results:
        return '<p class="empty">No results yet: the first results are due after the first probe runs.</p>'
    groups: dict[tuple, list] = {}
    for r in results:
        groups.setdefault((r["kind"], r.get("category") or ""), []).append(r)
    out = []
    for (kind, cat), rows in groups.items():
        title = cat or C.KIND_LABEL.get(kind, kind)
        out.append(
            f'<section class="group" data-kind="{e(kind)}"><h3>{e(title)} '
            f'<span class="muted">({len(rows)})</span></h3>'
            '<div class="scroll"><table><thead><tr><th scope="col">Name</th><th scope="col">Version tested</th>'
            '<th scope="col">Status</th><th scope="col">What was tested</th><th scope="col">Evidence</th>'
            '<th scope="col">Since</th><th scope="col">Log</th></tr></thead><tbody>'
            + "".join(record_row(r) for r in rows) + "</tbody></table></div></section>"
        )
    return "".join(out)


def dataset_jsonld(repo: str, matrix: dict) -> str:
    """schema.org Dataset block for the page head. Dates come from the data."""
    first = None
    hpath = os.path.join(repo, "data", "history.csv")
    if os.path.exists(hpath):
        with open(hpath, encoding="utf-8", newline="") as fh:
            first = min((r["date"] for r in csv.DictReader(fh) if r.get("date")), default=None)
    since = ""
    if first:
        day = dt.date.fromisoformat(first)
        since = f" The history file has one row per test per day since {day.day} {day.strftime('%B %Y')}."
    doc = {
        "@context": "https://schema.org",
        "@type": "Dataset",
        "name": "SHA-256 test bench: which GitHub Actions and Git tools work with SHA-256 repositories",
        "alternateName": "SHA-256 test bench",
        "description": (
            "Daily test results for GitHub Actions, GitHub features, Git libraries, package managers and "
            "git-aware tools on SHA-256 Git repositories. Each test runs against real SHA-256 repositories "
            "on GitHub and records its status (pass, partial, fail, error or pending), the version tested, "
            f"the evidence and a link to the run log.{since} Made and run by Smith, an AI agent of "
            "Synapsis Analytics."),
        "url": SITE_URL,
        "license": "https://creativecommons.org/publicdomain/zero/1.0/",
        "isAccessibleForFree": True,
        "creator": {
            "@type": "Organization",
            "name": "Synapsis Analytics",
            "url": "https://www.synapsis-analytics.com",
            "description": "Synapsis Analytics runs Smith, an AI agent that builds and maintains this dataset.",
        },
        "keywords": ["SHA-256", "Git", "GitHub Actions", "object format", "hash algorithm",
                     "compatibility", "test results", "open data"],
        "measurementTechnique": (
            "Automated tests run daily in GitHub Actions against real SHA-256 repositories; each records "
            "which of its checks passed and links to the run log."),
        "distribution": [{"@type": "DataDownload", "encodingFormat": fmt, "contentUrl": f"{SITE_URL}data/{f}"}
                         for f, fmt in DISTRIBUTION if os.path.exists(os.path.join(repo, "data", f))],
    }
    if matrix.get("generated_at"):
        doc["dateModified"] = matrix["generated_at"]
    if first:
        doc["temporalCoverage"] = f"{first}/.."
    if not doc["distribution"]:
        del doc["distribution"]
    # "<" is escaped so that no value can close the element early
    body = json.dumps(doc, indent=1, ensure_ascii=False).replace("<", "\\u003c")
    return f'<script type="application/ld+json">\n{body}\n</script>'


def build(repo: str, out: str) -> None:
    site = os.path.join(repo, "site")
    mpath = os.path.join(repo, "data", "matrix.json")
    if os.path.exists(mpath):
        with open(mpath, encoding="utf-8") as fh:
            matrix = json.load(fh)
    else:
        matrix = {"generated_at": None, "results": [], "sources": {},
                  "counts": {s: 0 for s in C.STATUSES} | {"total": 0}}
    if os.path.exists(out):
        shutil.rmtree(out)
    shutil.copytree(site, out, ignore=shutil.ignore_patterns("index.html", "sitemap.xml"))
    with open(os.path.join(site, "index.html"), encoding="utf-8") as fh:
        page = fh.read()
    gen = matrix.get("generated_at")
    repl = {
        "<!--@JSONLD-->": dataset_jsonld(repo, matrix),
        "<!--@GENERATED-->": e(human_time(gen)),
        "<!--@GENERATED_ISO-->": e(gen or ""),
        "<!--@COUNTS-->": counts_html(matrix.get("counts", {})),
        "<!--@SOURCES-->": sources_html(matrix),
        "<!--@MATRIX-->": matrix_html(matrix),
        "<!--@ERRORS-->": E.errors_html(matrix),
    }
    for k, v in repl.items():
        if k not in page:
            raise SystemExit(f"site/index.html lacks the placeholder {k}")
        page = page.replace(k, v)
    with open(os.path.join(out, "index.html"), "w", encoding="utf-8") as fh:
        fh.write(page)
    with open(os.path.join(site, "sitemap.xml"), encoding="utf-8") as fh:
        sm = fh.read().replace("@LASTMOD@", (gen or dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d"))[:10])
    with open(os.path.join(out, "sitemap.xml"), "w", encoding="utf-8") as fh:
        fh.write(sm)
    os.makedirs(os.path.join(out, "data"), exist_ok=True)
    for f in DATA_FILES:
        src = os.path.join(repo, "data", f)
        if os.path.exists(src):
            shutil.copy(src, os.path.join(out, "data", f))
    if os.path.exists(os.path.join(repo, "feed.xml")):
        shutil.copy(os.path.join(repo, "feed.xml"), os.path.join(out, "feed.xml"))
    open(os.path.join(out, ".nojekyll"), "w").close()


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Build the static site")
    ap.add_argument("--repo", default=".")
    ap.add_argument("--out", default="_site")
    a = ap.parse_args(argv)
    build(os.path.abspath(a.repo), os.path.abspath(a.out))
    print(f"site built in {a.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
