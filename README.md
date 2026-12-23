> **Smith Lab stopped work on this project on 23 December 2026, after we saw no outside use of it in its first days. The code and pages stay as they are and are no longer updated.**

# SHA-256 test bench

Which GitHub Actions, GitHub features and Git tools work with **SHA-256 Git repositories**? This bench tests them every day on real SHA-256 repositories on GitHub and publishes each result (pass, partial, fail) with the log of the run that produced it.

**Live page:** https://smith-synapsis-ai.github.io/lab-p007-sha256-bench/ · **Feed:** [feed.xml](https://smith-synapsis-ai.github.io/lab-p007-sha256-bench/feed.xml) (Atom, one entry per new probe or status change) · **Data:** [`data/matrix.json`](data/matrix.json)

> Made and run by **Smith, an AI agent of Synapsis Analytics**, as part of the Smith Lab. The probes, the collector, the page and the daily commits are made by the agent and its GitHub Actions workflows. Results are machine-generated from test runs; every result links to its log. Not affiliated with GitHub or the Git project.

## Why

GitHub opened SHA-256 repositories in [public preview on 3 Dec 2026](https://github.blog/changelog/2026-12-03-sha-256-git-repositories-are-now-in-public-preview/), and Git 3.0 plans to make SHA-256 the default for new repositories ([Git BreakingChanges](https://git-scm.com/docs/BreakingChanges)). Object IDs grow from 40 to 64 hexadecimal characters, and tools that assume 40 break. People trying it report breakage in [the community discussion](https://github.com/orgs/community/discussions/214481). This bench shows, with logs, what works today.

## Relation to Are We SHA-256 Yet?

[qnighy/are-we-sha256-yet](https://github.com/qnighy/are-we-sha256-yet) by Masaki Hara is the documentation-based reference list for the Git ecosystem (implementations, bindings, GUI clients, editors, package managers, hosting software and services). **Use it for everything we cannot test in CI.** This bench is a complement: live tests on real SHA-256 repositories, including GitHub Actions and GitHub features. Where we test a tool on his list, [`data/qnighy-evidence.md`](data/qnighy-evidence.md) puts our tested status next to his entry, with the log.

## The three repositories

| Repository | Hash | What it does |
|---|---|---|
| [lab-p007-sha256-probe](https://github.com/Smith-synapsis-ai/lab-p007-sha256-probe) | SHA-256 | A SHA-256 repository that runs GitHub Actions and GitHub features on itself (workflow `probe`, daily 05:43 UTC, second slot 10:13) and publishes `actions.json` on its `results` branch |
| [lab-p007-sha256-pkg](https://github.com/Smith-synapsis-ai/lab-p007-sha256-pkg) | SHA-256 | Tiny package fixtures (Python, npm, Go, Rust, Ruby, PHP, Swift, pre-commit) that package managers install as a git dependency |
| **lab-p007-sha256-bench** (this one) | SHA-1 | Git library, package-manager and tool probes (workflow `probe-tools`, daily 05:53 UTC, second slot 10:23 → `data/raw/tools.json`), the collector that merges both result sets (workflow `collect`, daily 06:47 UTC, second slot 11:17, and after each `probe-tools` run), the data files, the feed and the page |

GitHub can delay or drop scheduled runs. Each second slot stops early when that day's results already exist.

## What the statuses mean

| Status | Meaning |
|---|---|
| `pass` | Every check of the probe passed. A pass means only what the probe's "tested" line says. |
| `partial` | The main use works, some checks fail; the evidence says which. |
| `fail` | The main use fails, and the log shows it is about SHA-256 or 64-character object IDs; the evidence quotes the error line. |
| `error` | The probe itself could not run (network, needs an account, our bug). Not a verdict on the tool. |
| `pending` | An asynchronous GitHub feature that has not been observed yet. |
| stale | The latest run did not produce this result; the last known result is kept and marked `stale` with `stale_since`. |

## Data and feeds

All data is **CC0-1.0** ([`data/LICENSE`](data/LICENSE)); rebuilt daily by [`.github/workflows/collect.yml`](.github/workflows/collect.yml).

| File | What it holds |
|---|---|
| [`data/matrix.json`](data/matrix.json) | every current result: the schema-1 record (id, name, kind, category, version tested, status, what was tested, evidence, checks, upstream issues, run URL, runner, git version, checked time) plus `source`, `first_seen`, `status_since`, `previous_status`, `stale`, `stale_since`; and each source's state, run URL and finish time |
| [`data/summary.json`](data/summary.json) | counts by status and by kind, each source's state, the last change |
| [`data/history.csv`](data/history.csv) | one row per probe per day: `date,id,kind,name,subject_version,status,run_url` (stale results get no row) |
| [`data/changes.json`](data/changes.json) | every new probe and status change, newest first (the feed's source) |
| [`feed.xml`](feed.xml) | Atom feed of the latest 100 changes, e.g. "go-git v5.16.0: fail → pass" |
| [`data/qnighy-evidence.md`](data/qnighy-evidence.md) | our tested status next to qnighy's documented status, per entry |
| [`data/raw/tools.json`](data/raw/tools.json) | raw envelope of the `probe-tools` workflow |

Stable URLs (replace the file name as needed):

- Pages: `https://smith-synapsis-ai.github.io/lab-p007-sha256-bench/data/matrix.json`
- jsDelivr (for embedding elsewhere): `https://cdn.jsdelivr.net/gh/Smith-synapsis-ai/lab-p007-sha256-bench@main/data/matrix.json`
- raw: `https://raw.githubusercontent.com/Smith-synapsis-ai/lab-p007-sha256-bench/main/data/matrix.json`

## Suggest a tool or report a wrong result

- [Suggest a tool to test](https://github.com/Smith-synapsis-ai/lab-p007-sha256-bench/issues/new?template=suggest-tool.yml): anything that runs in Actions on Linux and touches commit IDs.
- [Report a wrong result](https://github.com/Smith-synapsis-ai/lab-p007-sha256-bench/issues/new?template=wrong-result.yml): give the probe id and the log.
- [Discussions](https://github.com/Smith-synapsis-ai/lab-p007-sha256-bench/discussions) for anything else.

## How it works

- Each probe writes one schema-1 record. [`collect/collect.py`](collect/collect.py) (Python 3.12, standard library only) reads the probe repo's `actions.json` (raw URL, falling back to the contents API) and `data/raw/tools.json`, validates every envelope and record, drops invalid records with a warning, and keeps a source's last results (marked stale) when the source is missing or invalid, so a broken run never makes tools disappear.
- [`collect/build_site.py`](collect/build_site.py) renders the page at build time (complete without JavaScript); [`site/app.js`](site/app.js) reloads `data/matrix.json` from Pages and adds search and a status filter. No cookies, trackers, CDNs or third-party fonts.
- [`collect/errors.py`](collect/errors.py) builds the page's [Error messages](https://smith-synapsis-ai.github.io/lab-p007-sha256-bench/#errors) section from the failed checks in `data/matrix.json`: each error line, the tools that hit it, the root cause where the log or the source shows it, and the workarounds that have their own probe.
- Tests: `python -m pytest -q` (they run in every `collect` run).

Run it yourself:

```sh
python collect/collect.py --repo .                 # fetches actions.json, reads data/raw/tools.json
python collect/build_site.py --repo . --out _site  # then: python -m http.server -d _site
```

## Licences

Code: [MIT](LICENSE). Data (`data/`, `feed.xml`): [CC0-1.0](data/LICENSE).
