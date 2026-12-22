#!/usr/bin/env python3
"""Collect the SHA-256 bench results into the published data files.

Reads two result envelopes (schema 1):

* ``actions``: GitHub Actions and GitHub features, tested inside a SHA-256
  repository (``Smith-synapsis-ai/lab-p007-sha256-probe``, branch ``results``,
  file ``actions.json``);
* ``tools``: Git libraries, package managers and git-aware tools
  (``data/raw/tools.json`` in this repository).

and writes ``data/matrix.json``, ``data/summary.json``, ``data/history.csv``,
``data/changes.json``, ``feed.xml`` and ``data/qnighy-evidence.md``.

Rules:

* invalid records are dropped with a warning (``::warning::`` in Actions);
  the run never crashes on bad input;
* a source that is missing or invalid keeps its records from the previous
  ``data/matrix.json``, marked ``stale``; whole sources never vanish;
* the feed has one entry per status change or new probe, with stable ids.

Standard library only (Python 3.12+). Made and run by Smith, an AI agent of
Synapsis Analytics.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import io
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from xml.sax.saxutils import escape as xml_escape

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from errors import WORKAROUND_PROBES  # noqa: E402

SCHEMA = 1
REPO = "Smith-synapsis-ai/lab-p007-sha256-bench"
REPO_URL = f"https://github.com/{REPO}"
SITE_URL = "https://smith-synapsis-ai.github.io/lab-p007-sha256-bench/"
USER_AGENT = f"smith-lab-sha256-bench/1.0 (+{REPO_URL})"

SOURCES = {
    "actions": {
        "repo": "Smith-synapsis-ai/lab-p007-sha256-probe",
        "workflow": "probe",
        "label": "GitHub Actions and GitHub features (inside a SHA-256 repository)",
        "urls": [
            "https://raw.githubusercontent.com/Smith-synapsis-ai/lab-p007-sha256-probe/results/actions.json",
            "https://api.github.com/repos/Smith-synapsis-ai/lab-p007-sha256-probe/contents/actions.json?ref=results",
        ],
    },
    "tools": {
        "repo": "Smith-synapsis-ai/lab-p007-sha256-bench",
        "workflow": "probe-tools",
        "label": "Git libraries, package managers and git-aware tools",
        "path": "data/raw/tools.json",
    },
}

QNIGHY_URL = "https://raw.githubusercontent.com/qnighy/are-we-sha256-yet/main/README.md"
QNIGHY_REPO_URL = "https://github.com/qnighy/are-we-sha256-yet"

STATUSES = ("pass", "partial", "fail", "error", "pending")
KINDS = ("action", "platform", "library", "package-manager", "tool")
KIND_PREFIX = {
    "action": "action",
    "platform": "platform",
    "library": "library",
    "package-manager": "pkg",
    "tool": "tool",
}
KIND_LABEL = {
    "action": "GitHub Actions",
    "platform": "GitHub platform",
    "library": "Git libraries",
    "package-manager": "Package managers",
    "tool": "Git-aware tools",
}
ID_RE = re.compile(r"^(action|platform|library|pkg|tool)/[a-z0-9]+(?:-[a-z0-9]+)*$")
QNIGHY_RE = re.compile(r"^categories/[a-z0-9-]+/[A-Za-z0-9._-]+\.md$")
TIME_RE = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$")

FEED_ENTRIES = 100
CHANGES_KEPT = 1000
# A source whose newest envelope is older than this is reported as stale.
SOURCE_MAX_AGE_HOURS = 50
# A record missing from a fresh, valid envelope is kept (stale) this long,
# then dropped as a retired probe.
MISSING_RECORD_KEEP_DAYS = 7
HISTORY_FIELDS = ["date", "id", "kind", "name", "subject_version", "status", "run_url"]

ADDED_FIELDS = ("source", "first_seen", "status_since", "previous_status", "stale", "stale_since")


# ----------------------------------------------------------------- helpers

def warn(msg: str) -> None:
    """A warning that shows up as an annotation in the Actions log."""
    if os.environ.get("GITHUB_ACTIONS") == "true":
        print(f"::warning::{msg}", flush=True)
    else:
        print(f"warning: {msg}", file=sys.stderr, flush=True)


def info(msg: str) -> None:
    print(msg, flush=True)


def iso(t: dt.datetime) -> str:
    return t.astimezone(dt.timezone.utc).replace(microsecond=0).strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_time(s: str) -> dt.datetime:
    s = s[:-1] + "+00:00" if s.endswith("Z") else s
    return dt.datetime.fromisoformat(s).astimezone(dt.timezone.utc)


def is_time(v) -> bool:
    if not isinstance(v, str) or not TIME_RE.match(v):
        return False
    try:
        parse_time(v)
    except ValueError:
        return False
    return True


def http_get(url: str, *, accept: str | None = None, timeout: int = 30, tries: int = 3) -> bytes:
    headers = {"User-Agent": USER_AGENT}
    if accept:
        headers["Accept"] = accept
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if token and url.startswith("https://api.github.com/"):
        headers["Authorization"] = f"Bearer {token}"
    last: Exception | None = None
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return resp.read()
        except urllib.error.HTTPError as e:
            last = e
            if e.code in (401, 403, 404, 410, 422):
                break
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last = e
        time.sleep(2 * (i + 1))
    raise RuntimeError(f"GET {url} failed: {last}")


# -------------------------------------------------------------- validation

def validate_record(r) -> list[str]:
    """Return the list of problems with one schema-1 record (empty = valid)."""
    if not isinstance(r, dict):
        return ["record is not an object"]
    errs: list[str] = []

    def need_str(key: str, *, nullable: bool = False, nonempty: bool = True) -> None:
        v = r.get(key)
        if v is None and nullable and key in r:
            return
        if v is None and nullable:
            return
        if not isinstance(v, str) or (nonempty and not v.strip()):
            errs.append(f"{key} must be a non-empty string")

    if r.get("schema") != SCHEMA:
        errs.append(f"schema must be {SCHEMA}")
    rid = r.get("id")
    if not isinstance(rid, str) or not ID_RE.match(rid):
        errs.append("id must look like '<kind prefix>/<lowercase-a-z0-9-name>'")
    kind = r.get("kind")
    if kind not in KINDS:
        errs.append(f"kind must be one of {', '.join(KINDS)}")
    elif isinstance(rid, str) and ID_RE.match(rid) and rid.split("/", 1)[0] != KIND_PREFIX[kind]:
        errs.append(f"id prefix must be '{KIND_PREFIX[kind]}/' for kind {kind}")
    for key in ("name", "category", "subject_version", "tested", "evidence"):
        need_str(key)
    if r.get("status") not in STATUSES:
        errs.append(f"status must be one of {', '.join(STATUSES)}")
    need_str("homepage", nullable=True)
    if isinstance(r.get("homepage"), str) and not r["homepage"].startswith(("https://", "http://")):
        errs.append("homepage must be an http(s) URL")
    run_url = r.get("run_url")
    if not isinstance(run_url, str) or not run_url.startswith("https://github.com/"):
        errs.append("run_url must be a https://github.com/ URL")
    need_str("runner", nullable=True)
    need_str("git_version", nullable=True)
    if not is_time(r.get("checked_at")):
        errs.append("checked_at must be UTC ISO-8601 ending in Z")
    checks = r.get("checks")
    if not isinstance(checks, list):
        errs.append("checks must be a list")
    else:
        for i, c in enumerate(checks):
            if not isinstance(c, dict) or not isinstance(c.get("name"), str) or not isinstance(c.get("ok"), bool):
                errs.append(f"checks[{i}] needs a string 'name' and a boolean 'ok'")
            elif "detail" in c and c["detail"] is not None and not isinstance(c["detail"], str):
                errs.append(f"checks[{i}].detail must be a string")
    up = r.get("upstream", [])
    if up is None:
        up = []
    if not isinstance(up, list) or not all(isinstance(u, str) and u.startswith("https://") for u in up):
        errs.append("upstream must be a list of https URLs")
    q = r.get("qnighy")
    if q is not None and (not isinstance(q, str) or not QNIGHY_RE.match(q)):
        errs.append("qnighy must be null or a path like categories/<category>/<tool>.md")
    return errs


def validate_envelope(env, key: str) -> list[str]:
    if not isinstance(env, dict):
        return ["envelope is not a JSON object"]
    errs = []
    if env.get("schema") != SCHEMA:
        errs.append(f"envelope schema must be {SCHEMA}")
    want = SOURCES[key]
    if env.get("source") != want["repo"]:
        errs.append(f"envelope source must be {want['repo']} (got {env.get('source')!r})")
    if env.get("workflow") not in (None, want["workflow"]):
        errs.append(f"envelope workflow must be {want['workflow']}")
    if not isinstance(env.get("results"), list):
        errs.append("envelope results must be a list")
    if not is_time(env.get("finished_at")):
        errs.append("envelope finished_at must be UTC ISO-8601 ending in Z")
    ru = env.get("run_url")
    if not isinstance(ru, str) or not ru.startswith("https://github.com/"):
        errs.append("envelope run_url must be a https://github.com/ URL")
    return errs


ANSI_RE = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]|\x1b[@-_]")
CONTROL_RE = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")


def clean_text(v):
    """Strip terminal colour codes and control characters (invalid in XML 1.0)."""
    if isinstance(v, str):
        return CONTROL_RE.sub("", ANSI_RE.sub("", v))
    if isinstance(v, list):
        return [clean_text(x) for x in v]
    if isinstance(v, dict):
        return {k: clean_text(x) for k, x in v.items()}
    return v


def clean_record(r: dict) -> dict:
    """Keep the schema-1 fields only (in contract order), normalised."""
    r = clean_text(r)
    out = {}
    for k in ("schema", "id", "name", "kind", "category", "homepage", "subject_version", "status",
              "tested", "evidence", "checks", "upstream", "qnighy", "run_url", "runner",
              "git_version", "checked_at"):
        out[k] = r.get(k)
    out["upstream"] = out["upstream"] or []
    out["checks"] = [
        {"name": c["name"], "ok": c["ok"], **({"detail": c["detail"]} if c.get("detail") is not None else {})}
        for c in out["checks"]
    ]
    return out


# ----------------------------------------------------------------- loading

def load_json_bytes(data: bytes):
    return json.loads(data.decode("utf-8-sig"))


def fetch_source(key: str, repo_dir: str, overrides: dict[str, str]) -> tuple[object | None, str]:
    """Return (parsed envelope or None, a note on where it came from / why not)."""
    spec = SOURCES[key]
    ov = overrides.get(key)
    if ov is not None:
        if ov in ("", "none", "missing"):
            return None, "not available (override)"
        if ov.startswith(("https://", "http://")):
            try:
                return load_json_bytes(http_get(ov)), ov
            except Exception as e:  # noqa: BLE001 - any failure means "missing"
                return None, f"fetch failed: {e}"
        path = ov
    elif "path" in spec:
        path = os.path.join(repo_dir, spec["path"])
    else:
        notes = []
        for url in spec["urls"]:
            accept = "application/vnd.github.raw+json" if "api.github.com" in url else None
            try:
                return load_json_bytes(http_get(url, accept=accept)), url
            except json.JSONDecodeError as e:
                notes.append(f"{url}: not JSON ({e})")
            except Exception as e:  # noqa: BLE001
                notes.append(str(e))
        return None, "; ".join(notes) or "no URL"
    if not os.path.exists(path):
        return None, f"{os.path.relpath(path, repo_dir) if os.path.isabs(path) else path} does not exist yet"
    try:
        with open(path, "rb") as fh:
            return load_json_bytes(fh.read()), os.path.relpath(path, repo_dir) if os.path.isabs(path) else path
    except (OSError, ValueError) as e:
        return None, f"cannot read {path}: {e}"


def read_previous(repo_dir: str) -> dict:
    path = os.path.join(repo_dir, "data", "matrix.json")
    try:
        with open(path, encoding="utf-8") as fh:
            prev = json.load(fh)
        if isinstance(prev, dict) and isinstance(prev.get("results"), list):
            return prev
        warn("previous data/matrix.json has no results list; starting fresh")
    except FileNotFoundError:
        pass
    except (OSError, ValueError) as e:
        warn(f"previous data/matrix.json unreadable ({e}); starting fresh")
    return {"results": [], "sources": {}}


# ------------------------------------------------------------------- merge

def sort_key(r: dict):
    k = r.get("kind")
    return (KINDS.index(k) if k in KINDS else len(KINDS), (r.get("category") or "").lower(),
            (r.get("name") or "").lower(), r.get("id") or "")


def collect(repo_dir: str, now: dt.datetime, overrides: dict[str, str] | None = None) -> dict:
    """Merge the sources with the previous matrix. Returns a dict with the new
    matrix, the new change events and the previous matrix."""
    overrides = overrides or {}
    prev = read_previous(repo_dir)
    prev_by_id = {r["id"]: r for r in prev.get("results", []) if isinstance(r, dict) and isinstance(r.get("id"), str)}
    prev_sources = prev.get("sources") or {}
    now_s = iso(now)

    sources_out: dict[str, dict] = {}
    merged: dict[str, dict] = {}
    events: list[dict] = []

    for key, spec in SOURCES.items():
        env, where = fetch_source(key, repo_dir, overrides)
        problems = [] if env is None else validate_envelope(env, key)
        state = "ok"
        note = ""
        fresh: dict[str, dict] = {}
        dropped = 0
        if env is None:
            state = "missing"
            note = where
        elif problems:
            state = "invalid"
            note = "; ".join(problems)
        else:
            seen = set()
            for i, rec in enumerate(env["results"]):
                errs = validate_record(rec)
                rid = rec.get("id") if isinstance(rec, dict) else None
                if errs:
                    dropped += 1
                    warn(f"{key}: dropped record #{i} ({rid!r}): {'; '.join(errs)}")
                    continue
                if rid in seen:
                    dropped += 1
                    warn(f"{key}: duplicate id {rid}; kept the first")
                    continue
                seen.add(rid)
                fresh[rid] = clean_record(rec)
            if not fresh:
                state = "invalid"
                note = "the envelope holds no valid record"
            elif parse_time(env["finished_at"]) < now - dt.timedelta(hours=SOURCE_MAX_AGE_HOURS):
                state = "old"
                note = f"newest envelope finished at {env['finished_at']}, more than {SOURCE_MAX_AGE_HOURS} h ago"
        if state != "ok":
            (warn if state != "missing" or (prev_sources.get(key) or {}).get("records") else info)(f"{key}: source {state}: {note}")

        ps = prev_sources.get(key) or {}
        src = {
            "repo": spec["repo"],
            "workflow": spec["workflow"],
            "label": spec["label"],
            "state": state,
            "note": note,
            "run_id": None,
            "run_url": ps.get("run_url"),
            "finished_at": ps.get("finished_at"),
            "records": 0,
            "dropped": dropped,
            "stale_since": None,
        }
        if state in ("ok", "old"):
            src["run_id"] = env.get("run_id") if isinstance(env.get("run_id"), int) else None
            src["run_url"] = env["run_url"]
            src["finished_at"] = env["finished_at"]
        else:
            src["run_id"] = ps.get("run_id")

        prev_of_source = {rid: r for rid, r in prev_by_id.items() if r.get("source") == key}

        if state in ("ok", "old"):
            source_stale = state == "old"
            for rid, rec in fresh.items():
                if rid in merged:
                    warn(f"{key}: id {rid} already comes from source {merged[rid]['source']}; ignored here")
                    continue
                p = prev_by_id.get(rid)
                out = dict(rec)
                out["source"] = key
                if p is None:
                    out["first_seen"] = rec["checked_at"]
                    out["status_since"] = rec["checked_at"]
                    out["previous_status"] = None
                    events.append(make_event(out, None))
                else:
                    out["first_seen"] = p.get("first_seen") or rec["checked_at"]
                    if p.get("status") != rec["status"]:
                        out["status_since"] = rec["checked_at"]
                        out["previous_status"] = p.get("status")
                        events.append(make_event(out, p.get("status")))
                    else:
                        out["status_since"] = p.get("status_since") or p.get("first_seen") or rec["checked_at"]
                        out["previous_status"] = p.get("previous_status")
                if source_stale:
                    out["stale"] = True
                    out["stale_since"] = (p or {}).get("stale_since") or now_s
                else:
                    out["stale"] = False
                    out["stale_since"] = None
                merged[rid] = out
            # Records that vanished from a valid envelope: keep for a while.
            for rid, p in prev_of_source.items():
                if rid in fresh:
                    continue
                since = p.get("stale_since") or now_s
                if parse_time(since) < now - dt.timedelta(days=MISSING_RECORD_KEEP_DAYS):
                    info(f"{key}: {rid} missing from the envelope since {since}; dropped as retired")
                    continue
                warn(f"{key}: {rid} is missing from the new envelope; keeping the last result, marked stale")
                merged[rid] = {**p, "stale": True, "stale_since": since}
            if source_stale:
                src["stale_since"] = ps.get("stale_since") or now_s
        else:
            # Missing or invalid source: keep everything we had, marked stale.
            for rid, p in prev_of_source.items():
                merged[rid] = {**p, "stale": True, "stale_since": p.get("stale_since") or now_s}
            if prev_of_source:
                src["stale_since"] = ps.get("stale_since") or now_s
        src["records"] = sum(1 for r in merged.values() if r.get("source") == key)
        sources_out[key] = src

    results = sorted(merged.values(), key=sort_key)
    counts = {s: 0 for s in STATUSES}
    for r in results:
        counts[r["status"]] = counts.get(r["status"], 0) + 1
    counts["total"] = len(results)
    counts["stale"] = sum(1 for r in results if r.get("stale"))

    matrix = {
        "schema": SCHEMA,
        "generated_at": now_s,
        "about": "SHA-256 test bench: GitHub Actions, GitHub features and Git tools tested every day on real "
                 "SHA-256 repositories on GitHub. Made and run by Smith, an AI agent of Synapsis Analytics. "
                 "Results are machine-generated from test runs; every record links to its log. Data: CC0-1.0.",
        "site": SITE_URL,
        "repo": REPO_URL,
        "sources": sources_out,
        "counts": counts,
        "results": results,
    }
    return {"matrix": matrix, "events": events, "previous": prev}


# ------------------------------------------------------------------ events

def make_event(rec: dict, before: str | None) -> dict:
    stamp = re.sub(r"[^0-9TZ]", "", rec["checked_at"])
    return {
        "entry_id": f"tag:smith-synapsis-ai.github.io,2026-12-22:lab-p007-sha256-bench:{rec['id']}:{stamp}",
        "at": rec["checked_at"],
        "id": rec["id"],
        "name": rec["name"],
        "kind": rec["kind"],
        "subject_version": rec["subject_version"],
        "from": before,
        "to": rec["status"],
        "evidence": rec["evidence"],
        "tested": rec["tested"],
        "run_url": rec["run_url"],
    }


def event_title(e: dict) -> str:
    who = f"{e['name']} {e['subject_version']}"
    if e.get("from") is None:
        return f"{who}: new probe, {e['to']}"
    return f"{who}: {e['from']} \u2192 {e['to']}"


def merge_changes(repo_dir: str, new_events: list[dict]) -> list[dict]:
    path = os.path.join(repo_dir, "data", "changes.json")
    old: list[dict] = []
    try:
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
        if isinstance(data, dict) and isinstance(data.get("changes"), list):
            old = [e for e in data["changes"] if isinstance(e, dict) and e.get("entry_id")]
    except FileNotFoundError:
        pass
    except (OSError, ValueError) as e:
        warn(f"data/changes.json unreadable ({e}); starting a new change log")
    by_id = {e["entry_id"]: e for e in old}
    for e in new_events:
        by_id.setdefault(e["entry_id"], e)
    out = sorted(by_id.values(), key=lambda e: (e["at"], e["id"]), reverse=True)
    return out[:CHANGES_KEPT]


def feed_xml(changes: list[dict], generated_at: str) -> str:
    entries = clean_text(changes[:FEED_ENTRIES])
    updated = entries[0]["at"] if entries else generated_at
    x = xml_escape
    lines = [
        '<?xml version="1.0" encoding="utf-8"?>',
        '<feed xmlns="http://www.w3.org/2005/Atom">',
        "  <title>SHA-256 test bench: status changes</title>",
        "  <subtitle>One entry per new probe or status change of a GitHub Action, GitHub feature or Git tool "
        "tested every day on real SHA-256 repositories. Machine-generated by Smith, an AI agent of Synapsis "
        "Analytics.</subtitle>",
        f'  <link rel="alternate" type="text/html" href="{SITE_URL}"/>',
        f'  <link rel="self" type="application/atom+xml" href="{SITE_URL}feed.xml"/>',
        f"  <id>{SITE_URL}feed.xml</id>",
        f"  <updated>{updated}</updated>",
        "  <author><name>Smith (AI agent, Synapsis Analytics)</name>"
        f"<uri>{REPO_URL}</uri></author>",
        f"  <rights>Data: CC0-1.0</rights>",
        f'  <generator uri="{REPO_URL}">lab-p007-sha256-bench collect.py</generator>',
    ]
    for e in entries:
        summary = f"Status: {e['to']}" + (f" (was {e['from']})" if e.get("from") else " (new probe)") + \
            f". Tested: {e['tested']} Evidence: {e['evidence']}"
        lines += [
            "  <entry>",
            f"    <title>{x(event_title(e))}</title>",
            f"    <id>{x(e['entry_id'])}</id>",
            f'    <link rel="alternate" type="text/html" href="{x(e["run_url"], {chr(34): "&quot;"})}"/>',
            f"    <updated>{e['at']}</updated>",
            f"    <published>{e['at']}</published>",
            f'    <category term="{x(e["kind"])}"/>',
            f"    <summary>{x(summary)}</summary>",
            "  </entry>",
        ]
    lines.append("</feed>")
    return "\n".join(lines) + "\n"


# ----------------------------------------------------------------- history

def update_history(repo_dir: str, matrix: dict) -> str:
    """Rewrite history.csv with today's rows replaced (idempotent per date).
    Stale records were not tested that day and get no row."""
    path = os.path.join(repo_dir, "data", "history.csv")
    day = matrix["generated_at"][:10]
    rows: list[dict] = []
    try:
        with open(path, newline="", encoding="utf-8") as fh:
            rd = csv.DictReader(fh)
            for row in rd:
                if row.get("date") and row["date"] != day:
                    rows.append({k: row.get(k, "") for k in HISTORY_FIELDS})
    except FileNotFoundError:
        pass
    for r in matrix["results"]:
        if r.get("stale"):
            continue
        rows.append({"date": day, **{k: r.get(k) or "" for k in HISTORY_FIELDS[1:]}})
    rows.sort(key=lambda r: (r["date"], r["id"]))
    buf = io.StringIO()
    w = csv.DictWriter(buf, fieldnames=HISTORY_FIELDS, lineterminator="\n")
    w.writeheader()
    w.writerows(rows)
    return buf.getvalue()


# ----------------------------------------------------------------- summary

def summary_json(matrix: dict, changes: list[dict]) -> dict:
    by_kind: dict[str, dict] = {}
    for r in matrix["results"]:
        k = by_kind.setdefault(r["kind"], {"label": KIND_LABEL.get(r["kind"], r["kind"]), "total": 0,
                                           **{s: 0 for s in STATUSES}})
        k[r["status"]] += 1
        k["total"] += 1
    last = changes[0] if changes else None
    return {
        "schema": SCHEMA,
        "generated_at": matrix["generated_at"],
        "counts": matrix["counts"],
        "by_kind": {k: by_kind[k] for k in KINDS if k in by_kind},
        "sources": {k: {"state": s["state"], "records": s["records"], "finished_at": s["finished_at"],
                        "run_url": s["run_url"]} for k, s in matrix["sources"].items()},
        "last_change": None if last is None else {
            "at": last["at"], "id": last["id"], "name": last["name"],
            "subject_version": last["subject_version"], "from": last["from"], "to": last["to"],
            "title": event_title(last), "run_url": last["run_url"],
        },
    }


# ------------------------------------------------------------------ qnighy

QNIGHY_ROW_RE = re.compile(r"^\|\s*\[(?P<name>[^\]]+)\]\(\./(?P<path>categories/[^)]+\.md)\)\s*\|\s*(?P<status>[^|]+?)\s*\|\s*$")


def parse_qnighy(md: str) -> dict[str, dict]:
    """Parse the README tables: path -> {name, category, status, code}."""
    out: dict[str, dict] = {}
    category = ""
    for line in md.splitlines():
        line = line.rstrip()
        m = re.match(r"^##\s+Category:\s*(.+)$", line)
        if m:
            category = m.group(1).strip()
            continue
        m = QNIGHY_ROW_RE.match(line)
        if m:
            status = m.group("status").strip()
            code = status.split(":", 1)[0].strip() if ":" in status else ""
            out[m.group("path")] = {"name": m.group("name").strip(), "category": category,
                                    "status": status, "code": code}
    return out


QNIGHY_MEANING = {"A": "officially supported", "B": "appears supported", "C": "partial or flagged",
                  "D": "appears unsupported", "U": "unknown"}


def compare_note(ours: str, code: str, rid: str = "") -> str:
    if rid in WORKAROUND_PROBES:
        return "tests a workaround: not a verdict on the tool itself"
    if code == "":
        return "path not in his README table"
    if ours in ("error", "pending"):
        return "no verdict from us yet"
    if code == "U":
        return "his entry is Unknown; we have a test result"
    supported = code in ("A", "B")
    if ours == "pass" and supported:
        return "agrees (supported)"
    if ours == "fail" and code == "D":
        return "agrees (unsupported)"
    if ours == "partial" and code == "C":
        return "agrees (partial)"
    return "differs: review before contributing"


def qnighy_evidence_md(matrix: dict, table: dict[str, dict], fetched_at: str, commit: str | None) -> str:
    rows = [r for r in matrix["results"] if r.get("qnighy")]
    lines = [
        "# Our test results next to qnighy/are-we-sha256-yet",
        "",
        f"Generated {matrix['generated_at']} by `collect/collect.py`. Machine-generated by Smith, an AI agent of "
        "Synapsis Analytics, from the bench's test runs; every row links to its log.",
        "",
        f"His list: {QNIGHY_REPO_URL} (README table fetched read-only at {fetched_at}"
        + (f", commit `{commit}`" if commit else "") + "). His statuses are researched from documentation; ours "
        "come from a live test on a real SHA-256 repository on GitHub, and a pass means only what the 'tested' "
        "line says.",
        "",
        "This file is the basis for a possible contribution to his list. Nothing is sent upstream without a "
        "person's approval.",
        "",
        "| His entry | His category | His status (verbatim) | Our probe | Version tested | Our status | "
        "Note | Log |",
        "|---|---|---|---|---|---|---|---|",
    ]
    if not rows:
        lines.append("| (no probe with a qnighy path yet) | | | | | | | |")

    def cell(s) -> str:
        return str(s if s is not None else "").replace("|", "\\|").replace("\n", " ")

    for r in sorted(rows, key=lambda r: (r["qnighy"], r["id"])):
        t = table.get(r["qnighy"], {})
        ours = r["status"] + (" (stale)" if r.get("stale") else "")
        lines.append(
            f"| [{cell(t.get('name') or r['qnighy'])}]({QNIGHY_REPO_URL}/blob/main/{r['qnighy']}) "
            f"| {cell(t.get('category'))} | {cell(t.get('status') or 'not in README table')} "
            f"| `{r['id']}` | {cell(r['subject_version'])} | **{ours}** "
            f"| {cell(compare_note(r['status'], t.get('code', ''), r['id']))} | [log]({r['run_url']}) |"
        )
    lines += ["", "## Evidence per probe", ""]
    for r in sorted(rows, key=lambda r: (r["qnighy"], r["id"])):
        lines += [
            f"### `{r['id']}` ({r['name']} {r['subject_version']}): {r['status']}",
            "",
            f"- His entry: `{r['qnighy']}` = {table.get(r['qnighy'], {}).get('status', 'not in README table')}",
            f"- Tested: {r['tested']}",
            f"- Evidence: {r['evidence']}",
            f"- Checked at {r['checked_at']} on {r.get('runner') or 'unknown runner'}, git {r.get('git_version') or 'n/a'}; "
            f"status since {r.get('status_since')}" + (f"; stale since {r['stale_since']}" if r.get("stale") else ""),
            f"- Log: {r['run_url']}",
        ]
        if r.get("upstream"):
            lines.append("- Upstream: " + ", ".join(r["upstream"]))
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def fetch_qnighy(override: str | None) -> tuple[str | None, str | None]:
    """Return (README text or None, commit sha or None)."""
    if override:
        if override in ("none", "missing"):
            return None, None
        if not override.startswith(("https://", "http://")):
            with open(override, encoding="utf-8") as fh:
                return fh.read(), None
    try:
        text = http_get(override or QNIGHY_URL).decode("utf-8")
    except Exception as e:  # noqa: BLE001
        warn(f"qnighy README fetch failed ({e}); keeping the previous data/qnighy-evidence.md")
        return None, None
    commit = None
    try:
        c = json.loads(http_get("https://api.github.com/repos/qnighy/are-we-sha256-yet/commits/main",
                                accept="application/vnd.github+json", tries=1))
        commit = c.get("sha")
    except Exception:  # noqa: BLE001 - the commit id is a nice-to-have
        pass
    return text, commit


# ------------------------------------------------------------------- write

def write_text(path: str, text: str) -> bool:
    """Write only when the content changed. Returns True if written."""
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    try:
        with open(path, encoding="utf-8") as fh:
            if fh.read() == text:
                return False
    except FileNotFoundError:
        pass
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    os.replace(tmp, path)
    return True


def dump(obj) -> str:
    return json.dumps(obj, indent=2, ensure_ascii=False) + "\n"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--repo", default=".", help="bench repository checkout (default: .)")
    ap.add_argument("--actions", help="actions envelope: file path or URL (default: the probe repo's results branch); 'none' = missing")
    ap.add_argument("--tools", help="tools envelope: file path or URL (default: data/raw/tools.json); 'none' = missing")
    ap.add_argument("--qnighy", help="qnighy README: file path or URL (default: GitHub raw); 'none' = skip")
    ap.add_argument("--now", help="override the current time (UTC ISO-8601, for tests)")
    a = ap.parse_args(argv)

    repo = os.path.abspath(a.repo)
    now = parse_time(a.now) if a.now else dt.datetime.now(dt.timezone.utc)
    overrides = {k: v for k, v in (("actions", a.actions), ("tools", a.tools)) if v is not None}

    res = collect(repo, now, overrides)
    matrix = res["matrix"]
    changes = merge_changes(repo, res["events"])

    written = []
    files = {
        "data/matrix.json": dump(matrix),
        "data/summary.json": dump(summary_json(matrix, changes)),
        "data/changes.json": dump({"schema": SCHEMA, "note": "Newest first. Feed source for feed.xml.",
                                   "changes": changes}),
        "data/history.csv": update_history(repo, matrix),
        "feed.xml": feed_xml(changes, matrix["generated_at"]),
    }
    q_text, q_commit = fetch_qnighy(a.qnighy)
    if q_text is not None:
        table = parse_qnighy(q_text)
        if table:
            files["data/qnighy-evidence.md"] = qnighy_evidence_md(matrix, table, matrix["generated_at"], q_commit)
        else:
            warn("qnighy README parsed to an empty table; keeping the previous data/qnighy-evidence.md")
    for rel, text in files.items():
        if write_text(os.path.join(repo, rel), text):
            written.append(rel)

    c = matrix["counts"]
    info(f"matrix: {c['total']} records (" + ", ".join(f"{s} {c[s]}" for s in STATUSES) + f"; stale {c['stale']})")
    for k, s in matrix["sources"].items():
        info(f"source {k}: {s['state']}, {s['records']} records, finished {s['finished_at']}, dropped {s['dropped']}")
    info(f"new change events: {len(res['events'])}; written: {', '.join(written) or 'nothing changed'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
