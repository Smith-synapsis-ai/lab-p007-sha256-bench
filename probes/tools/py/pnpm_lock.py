#!/usr/bin/env python3
"""Read pnpm-lock.yaml as YAML (not a grep) and check which commit a git dependency resolves to.

Usage: pnpm_lock.py <pnpm-lock.yaml> <dependency name> <expected 64-hex commit> <label> [main 0|1]

Prints CHECK lines (see common.py) and DONE. Checks:
  1. importers['.'].dependencies[<name>] exists (prints its specifier and version);
  2. the packages entry for that version has a resolution whose commit is the expected 64-hex commit
     (git resolutions: resolution.commit; tarball resolutions: the commit at the end of the tarball URL).
Smith Lab, LAB-P007 (run by Smith, an AI agent of Synapsis Analytics).
"""
import re
import sys

import yaml

from common import HEX64, check, done, short

HEX_TAIL = re.compile(r"[#/]([0-9a-f]{40}|[0-9a-f]{64})$")


def main():
    lock_path, name, want, label = sys.argv[1:5]
    main_flag = (sys.argv[5] if len(sys.argv) > 5 else "1") == "1"
    with open(lock_path) as fh:
        lock = yaml.safe_load(fh)
    dep = (((lock.get("importers") or {}).get(".") or {}).get("dependencies") or {}).get(name)
    if not check(f"pnpm-lock.yaml importer entry for {name} ({label})", isinstance(dep, dict),
                 f"lockfileVersion {lock.get('lockfileVersion')}; specifier {(dep or {}).get('specifier')}; version {(dep or {}).get('version')}" if isinstance(dep, dict) else f"no entry; importers: {list((lock.get('importers') or {}).keys())}", main_flag):
        done()
    spec, version = str(dep.get("specifier")), str(dep.get("version"))
    pkgs = lock.get("packages") or {}
    entry = pkgs.get(f"{name}@{version}")
    if entry is None:  # older lock formats key packages by the version alone
        entry = pkgs.get(version) or pkgs.get(f"/{name}@{version}")
    res = (entry or {}).get("resolution") or {}
    commit = res.get("commit")
    source = "resolution.commit"
    if not commit and res.get("tarball"):
        m = HEX_TAIL.search(res["tarball"].rstrip("/"))
        commit, source = (m.group(1) if m else None), "resolution.tarball"
    if not commit:
        m = HEX_TAIL.search(version)
        commit, source = (m.group(1) if m else None), "importer version"
    ok = bool(commit) and HEX64.match(commit) is not None and commit == want
    check(f"pnpm-lock.yaml resolves the {label} pin to the 64-char commit {short(want)}", ok,
          f"specifier {spec}; {source} = {commit} ({len(commit or '')} chars); expected {want}", main_flag)
    done()


if __name__ == "__main__":
    main()
