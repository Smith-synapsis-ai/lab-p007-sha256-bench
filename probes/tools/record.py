#!/usr/bin/env python3
"""Build one schema-1 result record from a probe's checks (Smith Lab, LAB-P007).

Status rules (plan-R0007.md):
  error   - ERROR_REASON set (the probe could not run; not a verdict on the tool)
  fail    - a main check failed AND the probe log points at SHA-256 / object IDs
  error   - a main check failed but nothing in the log points at SHA-256 (no false fail)
  partial - all main checks passed, some secondary check failed
  pass    - every check passed
STATUS_OVERRIDE (set by a probe after reading its own output) wins.
"""
import datetime
import json
import os
import re
import subprocess

SHA_HINT = re.compile(
    r"sha-?256|sha-?1\b|object.?format|objectformat|mismatched algorithm|hash algorithm|"
    r"\b(40|64)\b|oid|object id|hex|invalid (object|sha|hash|commit|revision|ref)|"
    r"repositoryformatversion|extensions?\.|unsupported (repository|extension|format)|"
    r"bad object|not a valid|length|committish|commit-?ish|revision",
    re.I,
)


def env(name, default=""):
    return os.environ.get(name, default)


def main():
    checks = []
    path = env("CHECKS")
    if path and os.path.exists(path):
        with open(path) as fh:
            for line in fh:
                line = line.strip()
                if line:
                    checks.append(json.loads(line))
    log = ""
    if env("LOG") and os.path.exists(env("LOG")):
        with open(env("LOG"), errors="replace") as fh:
            log = fh.read()

    failed_main = [c for c in checks if c["main"] and not c["ok"]]
    failed_other = [c for c in checks if not c["main"] and not c["ok"]]
    evidence = env("EVIDENCE")
    if env("ERROR_REASON"):
        status = "error"
        evidence = evidence or ("Probe could not run: " + env("ERROR_REASON"))
    elif not checks:
        status = "error"
        evidence = evidence or "Probe produced no checks."
    elif failed_main:
        text = " ".join(c["detail"] + " " + c["name"] for c in failed_main) + "\n" + log[-20000:]
        status = "fail" if SHA_HINT.search(text) else "error"
        if not evidence:
            c = failed_main[0]
            evidence = f"{c['name']}: failed. {c['detail']}".strip()
            if status == "error":
                evidence = "Probe failed for a reason not shown to be SHA-256 related (needs review): " + evidence
    elif failed_other:
        status = "partial"
        if not evidence:
            okn = sum(1 for c in checks if c["ok"])
            evidence = (f"{okn}/{len(checks)} checks pass; failing: "
                        + "; ".join(f"{c['name']}: {c['detail']}" for c in failed_other))
    else:
        status = "pass"
        if not evidence:
            evidence = f"All {len(checks)} checks pass: " + "; ".join(
                f"{c['name']} ({c['detail']})" if c["detail"] else c["name"] for c in checks[:4])
    if env("STATUS_OVERRIDE"):
        status = env("STATUS_OVERRIDE")

    try:
        gv = subprocess.run(["git", "--version"], capture_output=True, text=True).stdout.split()[-1]
    except Exception:  # noqa: BLE001
        gv = None
    server = env("GITHUB_SERVER_URL", "https://github.com")
    run_url = (f"{server}/{env('GITHUB_REPOSITORY')}/actions/runs/{env('GITHUB_RUN_ID')}"
               if env("GITHUB_RUN_ID") else None)
    rec = {
        "schema": 1,
        "id": env("PROBE_ID"),
        "name": env("NAME"),
        "kind": env("KIND"),
        "category": env("CATEGORY"),
        "homepage": env("HOMEPAGE"),
        "subject_version": env("SUBJECT_VERSION", "unknown") or "unknown",
        "status": status,
        "tested": env("TESTED"),
        "evidence": evidence[:700],
        "checks": [{"name": c["name"], "ok": c["ok"], "detail": c["detail"]} for c in checks],
        "upstream": [u for u in env("UPSTREAM").split() if u],
        "qnighy": env("QNIGHY") or None,
        "run_url": run_url,
        "runner": env("RUNNER_LABEL", "ubuntu-24.04"),
        "git_version": gv,
        "checked_at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }
    print(json.dumps(rec, indent=2))


if __name__ == "__main__":
    main()
