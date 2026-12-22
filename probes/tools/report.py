#!/usr/bin/env python3
"""Merge the probe-tools records into the data/raw/tools.json envelope (Smith Lab, LAB-P007).

Usage: report.py <probes.txt> <artifacts-dir> <jobs.json> <out-file>
- every id in probes.txt gets exactly one record;
- a missing or unreadable record becomes an `error` record built from the job conclusion;
- run_url is set to the job URL looked up from the jobs API (job name "probe <id>").
"""
import datetime
import glob
import json
import os
import sys

REQUIRED = ["schema", "id", "name", "kind", "category", "homepage", "subject_version", "status",
            "tested", "evidence", "checks", "upstream", "qnighy", "run_url", "runner", "git_version",
            "checked_at"]
STATUSES = {"pass", "partial", "fail", "error", "pending"}
KINDS = {"action", "platform", "library", "package-manager", "tool"}


def now():
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def main():
    probes_txt, art_dir, jobs_json, out = sys.argv[1:5]
    ids = [l.strip() for l in open(probes_txt) if l.strip() and not l.startswith("#")]
    jobs = {}
    try:
        for j in json.load(open(jobs_json)):
            jobs[j["name"]] = j
    except Exception as e:  # noqa: BLE001
        print("could not read jobs:", e)
    server = os.environ.get("GITHUB_SERVER_URL", "https://github.com")
    repo = os.environ.get("GITHUB_REPOSITORY", "Smith-synapsis-ai/lab-p007-sha256-bench")
    run_id = os.environ.get("GITHUB_RUN_ID", "0")
    run_url = f"{server}/{repo}/actions/runs/{run_id}"

    results = []
    for pid in ids:
        job = jobs.get(f"probe {pid}")
        job_url = job["html_url"] if job and job.get("html_url") else run_url
        rec = None
        for f in glob.glob(os.path.join(art_dir, "result-" + pid.replace("/", "__"), "*.json")):
            try:
                cand = json.load(open(f))
                if cand.get("id") == pid:
                    rec = cand
            except Exception as e:  # noqa: BLE001
                print("bad record", f, e)
        if rec is None or any(k not in rec for k in REQUIRED) or rec.get("status") not in STATUSES \
                or rec.get("kind") not in KINDS:
            concl = job.get("conclusion") if job else "missing"
            kind = {"library": "library", "pkg": "package-manager", "tool": "tool"}.get(pid.split("/")[0], "tool")
            rec = {
                "schema": 1, "id": pid, "name": (rec or {}).get("name") or pid.split("/", 1)[1],
                "kind": kind, "category": (rec or {}).get("category") or "",
                "homepage": (rec or {}).get("homepage") or "",
                "subject_version": (rec or {}).get("subject_version") or "unknown",
                "status": "error", "tested": (rec or {}).get("tested") or "",
                "evidence": f"No valid record from the probe job (job conclusion: {concl}).",
                "checks": [], "upstream": [], "qnighy": (rec or {}).get("qnighy"),
                "run_url": job_url, "runner": "ubuntu-24.04", "git_version": None, "checked_at": now(),
            }
        rec["run_url"] = job_url
        results.append(rec)

    env = {
        "schema": 1,
        "source": "Smith-synapsis-ai/lab-p007-sha256-bench",
        "workflow": "probe-tools",
        "run_id": int(run_id),
        "run_url": run_url,
        "finished_at": now(),
        "results": results,
    }
    with open(out, "w") as fh:
        json.dump(env, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    counts = {}
    for r in results:
        counts[r["status"]] = counts.get(r["status"], 0) + 1
    print(f"{len(results)} records:", counts)


if __name__ == "__main__":
    main()
