"""The "Error messages" section: exact error lines the bench has observed.

Everything shown comes from data/matrix.json: the failed checks of the failing
and partial probes give the error lines, the tools that hit them and the log
links, and a workaround counts as working only while its own probe says so.

KNOWN adds what the data cannot say by itself: one plain sentence on the root
cause, with a link to the source line it was read in (tool version included),
and which probes test a workaround. An error line that matches nothing in KNOWN
is still listed, with "Root cause: not established yet".

Standard library only. Made and run by Smith, an AI agent of Synapsis Analytics.
"""
from __future__ import annotations

import html
import re

e = html.escape
GH = "https://github.com/"
MAX_LINE = 240

# A probe that tests a workaround is not a tool of its own: its errors are shown as such.
WORKAROUND_PROBES = {
    "pkg/uv-git-default-hash", "pkg/uv-sha256-cache-db",
    "pkg/cargo-git-default-hash", "pkg/cargo-sha256-cache-db",
    "tool/pre-commit-git-default-hash", "tool/pre-commit-default-object-format",
}

# Order matters: the first pattern that matches wins, and the page keeps this order.
#   slug         the anchor (#error-<slug>); never change one that is published
#   cause        one or two plain sentences; None = not established
#   sources      (label, URL) of what the cause was read in
#   workarounds  (probe id, what it sets, {status: remark}); a remark is shown only
#                while the probe has that status, so it cannot outlive its evidence
#   check        (probe id, start of a check name, text): shown while that check passes
#   related      (probe id, text): shown with the probe's current status
KNOWN = [
    {
        "slug": "mismatched-algorithms-client-sha1-server-sha256",
        "pattern": r"mismatched algorithms: client sha1; server sha256",
        "cause": "The tool first creates its own local repository, which is SHA-1 by default, and then runs git fetch "
                 "from the SHA-256 remote into it. Git does not fetch between the two formats.",
        "sources": [
            ("uv 0.14.0, git.rs", GH + "astral-sh/uv/blob/0.14.0/crates/uv-git/src/git.rs#L131"),
            ("Cargo 1.100.1, utils.rs", GH + "rust-lang/cargo/blob/3acc79c0c841844675bc53a605922dbfc441e750/src/sources/git/utils.rs#L1712"),
            ("pre-commit 4.7.0, git.py", GH + "pre-commit/pre-commit/blob/v4.7.0/pre_commit/git.py#L185"),
        ],
        "workarounds": [
            ("tool/pre-commit-default-object-format",
             "pre-commit, with git's init.defaultObjectFormat=sha256 set for that one command "
             "(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=init.defaultObjectFormat GIT_CONFIG_VALUE_0=sha256 pre-commit run --all-files)",
             {"partial": "Set it only for the run that first installs the SHA-256 hooks repository: a SHA-1 hooks "
                         "repository that is not cached yet fails under the same setting."}),
            ("tool/pre-commit-git-default-hash", "pre-commit, with GIT_DEFAULT_HASH=sha256",
             {"fail": "pre-commit removes this variable before it calls git."}),
            ("pkg/uv-git-default-hash", "uv, with GIT_DEFAULT_HASH=sha256",
             {"fail": "uv gets past this error, then stops with \"Object ID must be exactly 40 hex characters\". "
                      "The setting also breaks uv's SHA-1 git dependencies."}),
            ("pkg/uv-sha256-cache-db", "uv, with its cache repository created beforehand as SHA-256",
             {"fail": "uv deletes the cache repository and creates it again as SHA-1."}),
            ("pkg/cargo-git-default-hash", "Cargo with net.git-fetch-with-cli = true, with GIT_DEFAULT_HASH=sha256",
             {"fail": "The cache repository Cargo creates is still SHA-1."}),
            ("pkg/cargo-sha256-cache-db",
             "Cargo with net.git-fetch-with-cli = true, with its cache repository created beforehand as SHA-256",
             {"fail": "The cache repository is SHA-1 again after the run."}),
        ],
    },
    {
        "slug": "mismatched-algorithms-client-sha256-server-sha1",
        "pattern": r"mismatched algorithms: client sha256; server sha1",
        "cause": "The same mismatch the other way round: with SHA-256 set as the default for new repositories, the tool's "
                 "local repository is SHA-256 and the remote is SHA-1.",
        "sources": [("git init, init.defaultObjectFormat", "https://git-scm.com/docs/git-init")],
        "check": ("tool/pre-commit-default-object-format", "setting removed again",
                  "For pre-commit: remove the setting again. The SHA-256 hooks repository that is already cached keeps "
                  "working next to a SHA-1 one."),
    },
    {
        "slug": "object-id-must-be-exactly-40-hex-characters",
        "pattern": r"Object ID must be exactly 40 hex characters",
        "cause": "uv stores a commit ID in a type that accepts exactly 40 characters. It shows up once uv's cache "
                 "repository is SHA-256.",
        "sources": [("uv 0.14.0, oid.rs", GH + "astral-sh/uv/blob/0.14.0/crates/uv-git-types/src/oid.rs#L59")],
    },
    {
        "slug": "couldnt-find-remote-ref-40-hex",
        "pattern": r"couldn't find remote ref [0-9a-f]{40}\b(?![0-9a-f])",
        "cause": "A commit of a SHA-1 repository was fetched by its 40-character ID into a local SHA-256 repository. The "
                 "same git fetch works in a local SHA-1 repository (we reproduced both with plain git).",
        "sources": [],
        "undo": ("pkg/uv-git-default-hash", "same setup: a SHA-1 git dependency",
                 "In uv it comes from the setting GIT_DEFAULT_HASH=sha256; without the setting the same install works."),
    },
    {
        "slug": "unknown-remote-object-format-sha256",
        "pattern": r"unknown remote object format 'sha256'",
        "cause": "The message comes from libgit2. Its 1.9 releases know only SHA-1 unless they are built with the "
                 "experimental SHA-256 option.",
        "sources": [("libgit2 1.9.8, smart_pkt.c", GH + "libgit2/libgit2/blob/v1.9.8/src/libgit2/transports/smart_pkt.c#L255")],
        "related": [("library/git2-rs", "Built on libgit2 2.0, the same kind of clone")],
    },
    {
        "slug": "unknown-object-format-sha256",
        "pattern": r"unknown object format 'sha256'",
        "cause": "The message comes from libgit2 when it opens a SHA-256 repository. Its 1.9 releases know only SHA-1 "
                 "unless they are built with the experimental SHA-256 option.",
        "sources": [("libgit2 1.9.8, repository.c", GH + "libgit2/libgit2/blob/v1.9.8/src/libgit2/repository.c#L1950")],
        "related": [("library/git2-rs", "Built on libgit2 2.0, opening the same repository")],
    },
    {
        "slug": "unknown-extension-objectformat",
        "pattern": r"unknown extension: objectformat",
        "cause": "go-git v5 refuses to open a repository that has the objectformat extension, which every SHA-256 "
                 "repository has.",
        "sources": [("go-git 5.19.5, repository_extensions.go", GH + "go-git/go-git/blob/v5.19.5/repository_extensions.go#L32")],
        "related": [("library/go-git-v6", "The next major version of go-git")],
    },
    {
        "slug": "pkt-line-3-no-space-after-hash",
        "pattern": r"pkt-line \d+: no space after hash",
        "cause": "go-git v5 reads exactly 40 characters as the ID when the server lists its refs, so the rest of a "
                 "64-character ID is where it expects a space.",
        "sources": [("go-git 5.19.5, common.go", GH + "go-git/go-git/blob/v5.19.5/plumbing/protocol/packp/common.go#L11")],
        "related": [("library/go-git-v6", "The next major version of go-git")],
    },
    {
        "slug": "jgit-cannot-read-file-packed-refs",
        "pattern": r"Cannot read file \S*packed-refs",
        "cause": None,
        "sources": [],
    },
    {
        "slug": "jgit-short-read-of-block",
        "pattern": r"TransportException: Short read of block",
        "cause": None,
        "sources": [],
    },
    {
        "slug": "isomorphic-git-notfounderror-could-not-find",
        "pattern": r"NotFoundError: Could not find [0-9a-f]{64}",
        "cause": "isomorphic-git takes a text as a commit ID only if it has 40 characters; it looks a 64-character ID up "
                 "as a ref name and finds nothing.",
        "sources": [("isomorphic-git 1.45.16, GitRefManager.js",
                     GH + "isomorphic-git/isomorphic-git/blob/v1.45.16/src/managers/GitRefManager.js#L339")],
    },
    {
        "slug": "gitpython-failed-to-parse-reference-information",
        "pattern": r"Failed to parse reference information from",
        "cause": "GitPython accepts only a 40-character ID in a ref file.",
        "sources": [("GitPython 3.2.1, base.py", GH + "gitpython-developers/GitPython/blob/3.2.1/git/repo/base.py#L140")],
    },
    {
        "slug": "swiftpm-expected-an-object-hash",
        "pattern": r"malformedResponse\(.{0,2}expected an object hash in",
        "cause": "Swift Package Manager accepts only IDs of 40 characters.",
        "sources": [("SwiftPM 6.4.3, GitRepository.swift",
                     GH + "swiftlang/swift-package-manager/blob/swift-6.4.3-RELEASE/Sources/SourceControl/GitRepository.swift#L448")],
    },
    {
        "slug": "swiftpm-unexpected-tree-entry",
        "pattern": r"unexpected tree entry",
        "cause": "Swift Package Manager expects a 40-character ID in each line of a directory listing.",
        "sources": [("SwiftPM 6.4.3, GitRepository.swift",
                     GH + "swiftlang/swift-package-manager/blob/swift-6.4.3-RELEASE/Sources/SourceControl/GitRepository.swift#L1134")],
    },
    {
        "slug": "yarn-classic-couldnt-find-match",
        "pattern": r"Couldn't find match for \"[0-9a-f]{64}\"",
        "cause": "Yarn 1 takes a text as a commit ID only if it has 5 to 40 characters, so it looks for a branch or tag "
                 "with the 64-character name.",
        "sources": [("Yarn 1.22.22, git-ref-resolver.js", GH + "yarnpkg/yarn/blob/v1.22.22/src/util/git/git-ref-resolver.js#L32")],
    },
    {
        "slug": "yarn-invalid-commit-hash",
        "pattern": r"Invalid commit hash",
        "cause": "Yarn 4 accepts only 40-character commit IDs after #commit=.",
        "sources": [("Yarn 4.19.0, gitUtils.ts",
                     GH + "yarnpkg/berry/blob/%40yarnpkg/cli/4.19.0/packages/plugin-git/sources/gitUtils.ts#L173")],
    },
    {
        "slug": "yarn-unknown-tag",
        "pattern": r"Unknown tag \(\"",
        "cause": "Yarn 4 reads only lines with 40-character IDs from the remote's list of refs, so it sees no tags in a "
                 "SHA-256 repository.",
        "sources": [("Yarn 4.19.0, gitUtils.ts",
                     GH + "yarnpkg/berry/blob/%40yarnpkg/cli/4.19.0/packages/plugin-git/sources/gitUtils.ts#L157")],
    },
    {
        "slug": "git-filter-repo-invalid-literal-for-int",
        "pattern": r"invalid literal for int\(\) with base 10: b'[0-9a-f]{64}'",
        "cause": "git-filter-repo treats an ID that does not have 40 characters as a number.",
        "sources": [("git-filter-repo 2.47.0", GH + "newren/git-filter-repo/blob/v2.47.0/git-filter-repo#L1117")],
    },
    {
        "slug": "paths-filter-could-not-determine-what-is",
        "pattern": r"Could not determine what is [0-9a-f]{64}",
        "cause": "paths-filter takes a text as a commit ID only if it has 40 characters.",
        "sources": [("paths-filter 4.0.3, git.ts", GH + "dorny/paths-filter/blob/v4.0.3/src/git.ts#L231")],
        "check": ("action/dorny-paths-filter", "control: same diff with names",
                  "Give base and ref as a branch or tag name instead of a commit ID."),
    },
]

ERRORISH = re.compile(r"fatal|error|exception|unknown|invalid|cannot|could ?n.t|could not|not found|unsupported|"
                      r"mismatch|malformed|failed|must be|unexpected|refus", re.I)
# What our probes add around the tool's own line.
PREFIX = re.compile(r"^(?:exit \d+\s+|err=)")
SUFFIX = re.compile(r"\s*; (?:cache repos afterwards: |it (?:installs|builds|works) without ).*$")
EVIDENCE_LINE = re.compile(r'Error line: "(.+)"\s*$', re.S)


def clean_line(detail: str) -> str:
    """The tool's own error line, without what our probe wrote around it."""
    return SUFFIX.sub("", PREFIX.sub("", (detail or "").strip())).strip()


def known_for(line: str) -> dict | None:
    return next((k for k in KNOWN if re.search(k["pattern"], line)), None)


def generic_slug(line: str) -> str:
    s = re.sub(r"\S*/\S*", " ", line)                      # paths and URLs change from run to run
    s = re.sub(r"\b[0-9a-f]{7,64}\b", " ", s, flags=re.I)  # so do object IDs
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")[:70].strip("-") or "other"


def lines_of(rec: dict) -> list[str]:
    """Error lines of one record: from its failed checks, else from its evidence."""
    out = []
    for c in rec.get("checks") or []:
        if not c["ok"]:
            line = clean_line(c.get("detail") or "")
            if line and (known_for(line) or ERRORISH.search(line)):
                out.append(line)
    m = EVIDENCE_LINE.search(rec.get("evidence") or "")
    if m:  # the probe repo's report job appends the step's own error line
        out = [ln for ln in out if known_for(ln)] + [m.group(1).strip()]
    return out


def collect_errors(matrix: dict) -> tuple[list[dict], list[dict]]:
    """Return (error groups in page order, failing/partial records without an error line)."""
    groups: dict[str, dict] = {}
    silent = []
    for r in matrix.get("results", []):
        if r["status"] not in ("fail", "partial"):
            continue
        lines = lines_of(r)
        if not lines:
            silent.append(r)
        for line in lines:
            k = known_for(line)
            slug = k["slug"] if k else generic_slug(line)
            g = groups.setdefault(slug, {"slug": slug, "known": k, "line": line, "lines": [], "records": []})
            if line not in g["lines"]:
                g["lines"].append(line)
            if r["id"] not in [x["id"] for x in g["records"]]:
                g["records"].append(r)
    for g in groups.values():
        # Tools wrap the same message differently: the title is then the shared part,
        # and every full line is listed below it.
        if g["known"] and len(g["lines"]) > 1:
            shared = {re.search(g["known"]["pattern"], ln).group(0) for ln in g["lines"]}
            if len(shared) == 1:
                g["line"] = shared.pop()
    order = {k["slug"]: i for i, k in enumerate(KNOWN)}
    return sorted(groups.values(), key=lambda g: (order.get(g["slug"], len(order)), g["slug"])), silent


def show_line(line: str) -> str:
    return line if len(line) <= MAX_LINE else line[:MAX_LINE].rstrip() + " […]"


def row_link(rid: str) -> str:
    return f'<a href="#{e(rid.replace("/", "--"))}"><code>{e(rid)}</code></a>'


def log_link(r: dict, text: str = "log") -> str:
    return f'<a href="{e(r["run_url"])}">{e(text)}</a>'


def passed_check(by_id: dict, rid: str, start: str, ok: bool = True) -> dict | None:
    """The record, if it is not stale and has a check with this name start and result."""
    r = by_id.get(rid)
    if r and not r.get("stale") and any(c["name"].startswith(start) and c["ok"] is ok for c in r["checks"]):
        return r
    return None


def workaround_html(k: dict | None, by_id: dict) -> str:
    works, tried = [], []
    for rid, what, remarks in (k or {}).get("workarounds", []):
        r = by_id.get(rid)
        if not r or r.get("stale") or r["status"] not in ("pass", "partial", "fail"):
            continue
        remark = remarks.get(r["status"], "")
        item = f'<li>{e(what)}: <b>{"works" if r["status"] != "fail" else "does not work"}</b> ' \
               f'({e(r["name"].split(" (")[0])} {e(r["subject_version"])}, {row_link(rid)}, {log_link(r)}).' \
               f'{" " + e(remark) if remark else ""}</li>'
        (tried if r["status"] == "fail" else works).append(item)
    if (k or {}).get("check"):
        rid, start, text = k["check"]
        r = passed_check(by_id, rid, start)
        if r:
            works.append(f"<li>{e(text)} ({row_link(rid)}, {log_link(r)})</li>")
    if (k or {}).get("undo"):
        rid, start, text = k["undo"]
        r = passed_check(by_id, rid, start, ok=False)
        if r:
            works.append(f"<li>{e(text)} ({row_link(rid)}, {log_link(r)})</li>")
    out = f"<p><b>Tested workaround:</b></p><ul>{''.join(works)}</ul>" if works else \
        "<p><b>Tested workaround:</b> no tested workaround yet.</p>"
    if tried:
        out += f"<p><b>Tested, does not help:</b></p><ul>{''.join(tried)}</ul>"
    return out


def errors_html(matrix: dict) -> str:
    groups, silent = collect_errors(matrix)
    by_id = {r["id"]: r for r in matrix.get("results", [])}
    if not groups:
        return '<p class="empty">No error lines in the current results.</p>'
    out = ['<ul class="errindex">' + "".join(
        f'<li><a href="#error-{e(g["slug"])}"><code>{e(show_line(g["line"]))}</code></a></li>' for g in groups) + "</ul>"]
    for g in groups:
        k = g["known"]
        tools = [r for r in g["records"] if r["id"] not in WORKAROUND_PROBES]
        only_workaround = [r for r in g["records"] if r["id"] in WORKAROUND_PROBES]

        def hit(rs):
            return ", ".join(f'{e(r["name"])} {e(r["subject_version"])} ({row_link(r["id"])}, {log_link(r)}'
                             f'{", stale" if r.get("stale") else ""})' for r in rs)
        seen = f"<p><b>Seen in:</b> {hit(tools)}.</p>" if tools else \
            f"<p><b>Seen only while testing a workaround:</b> {hit(only_workaround)}.</p>"
        if len(g["lines"]) > 1:
            seen += "<p><b>Full lines:</b></p><ul>" + "".join(
                f"<li><code>{e(show_line(ln))}</code></li>" for ln in g["lines"]) + "</ul>"
        if k and k["cause"]:
            src = ", ".join(f'<a href="{e(u)}">{e(label)}</a>' for label, u in k["sources"])
            cause = f'<p><b>Root cause:</b> {e(k["cause"])}{f" Source: {src}." if src else ""}</p>'
        else:
            cause = "<p><b>Root cause:</b> not established yet.</p>"
        rel = ""
        for rid, text in (k or {}).get("related", []):
            r = by_id.get(rid)
            if r and not r.get("stale"):
                rel += f'<p><b>Related test:</b> {e(text)} gives <b>{e(r["status"])}</b> ' \
                       f'({e(r["name"])} {e(r["subject_version"])}, {row_link(rid)}, {log_link(r)}).</p>'
        out.append(f'<article class="err" id="error-{e(g["slug"])}"><h3><code>{e(show_line(g["line"]))}</code> '
                   f'<a class="anchor" href="#error-{e(g["slug"])}" aria-label="Link to this error">#</a></h3>'
                   f"{seen}{cause}{workaround_html(k, by_id)}{rel}</article>")
    if silent:
        out.append('<p class="muted">Failing or partial without an error line: '
                   + ", ".join(row_link(r["id"]) for r in silent) + " (see the evidence in the results).</p>")
    return "".join(out)
