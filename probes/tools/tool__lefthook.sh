#!/usr/bin/env bash
# tool/lefthook — lefthook (latest npm package) pre-commit hook in a SHA-256 repo.
. "$(dirname "$0")/lib.sh"
NAME="lefthook"; KIND=tool; CATEGORY="Git hooks"; HOMEPAGE="https://github.com/evilmartians/lefthook"
QNIGHY="categories/local-tools/lefthook.md"
TESTED="In a fresh clone of the SHA-256 pkg repo, installs lefthook, configures a pre-commit command over staged files, commits, and checks the hook ran and the commit landed."
cli_clone "$WORK/cli"; cd "$WORK/cli"
export npm_config_cache="$WORK/npmcache" npm_config_audit=false npm_config_fund=false
run npm install --save-dev lefthook || probe_error "npm install lefthook failed: $(errline)"
SUBJECT_VERSION=$(npx lefthook version 2>/dev/null | head -1)
printf 'pre-commit:\n  commands:\n    probe:\n      glob: "*.txt"\n      run: echo "lefthook saw {staged_files}" > lefthook-ran.log\n' > lefthook.yml
run npx lefthook install; check "lefthook install" $(okc $?) "$(errline)"
echo probe > probe.txt; git add probe.txt lefthook.yml
run git commit -m "probe commit through lefthook"; rc=$?
h=$(git rev-parse HEAD)
check "git commit through the lefthook hook" $([ $rc -eq 0 ] && [ "$h" != "$EXPECT_HEAD" ] && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline), HEAD $(short "$h")"
check "hook ran on the staged file" $(grep -q probe.txt lefthook-ran.log 2>/dev/null && echo 1 || echo 0) "$(cat lefthook-ran.log 2>/dev/null)"
finish
