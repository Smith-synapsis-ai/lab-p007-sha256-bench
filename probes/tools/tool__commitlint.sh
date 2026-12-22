#!/usr/bin/env bash
# tool/commitlint — @commitlint/cli (latest) over a commit range given by 64-char IDs.
. "$(dirname "$0")/lib.sh"
NAME="commitlint"; KIND=tool; CATEGORY="Git hooks"; HOMEPAGE="https://commitlint.js.org/"
QNIGHY=""
TESTED="In a fresh clone of the SHA-256 pkg repo, adds one conventional and one bad commit and runs commitlint --from <64-char sha> --to HEAD; it must pass on the good range and fail on the bad one."
cli_clone "$WORK/cli"; cd "$WORK/cli"
export npm_config_cache="$WORK/npmcache" npm_config_audit=false npm_config_fund=false
run npm install --save-dev @commitlint/cli @commitlint/config-conventional || probe_error "npm install commitlint failed: $(errline)"
SUBJECT_VERSION=$(node -p "require('@commitlint/cli/package.json').version")
echo "export default { extends: ['@commitlint/config-conventional'] };" > commitlint.config.mjs
echo a > a.txt; git add a.txt; git commit -qm "feat: add a"; good=$(git rev-parse HEAD)
run npx commitlint --from "$EXPECT_HEAD" --to "$good"; rc=$?
check "commitlint passes a good range given by 64-char IDs" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
echo b > b.txt; git add b.txt; git commit -qm "Bad Commit Message."
run npx commitlint --from "$good" --to HEAD; rc=$?
check "commitlint rejects a bad commit in the range" $([ $rc -ne 0 ] && grep -qiE 'subject|type' "$WORK/last.out" && echo 1 || echo 0) "exit $rc"
finish
