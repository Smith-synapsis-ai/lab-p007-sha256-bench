#!/usr/bin/env bash
# tool/semantic-release — semantic-release (latest) --dry-run against a local SHA-256 remote.
. "$(dirname "$0")/lib.sh"
NAME="semantic-release"; KIND=tool; CATEGORY="Build and release tools"; HOMEPAGE="https://github.com/semantic-release/semantic-release"
QNIGHY="categories/local-tools/semantic-release.md"
TESTED="Runs semantic-release --dry-run --no-ci (commit-analyzer + release-notes-generator only) in a clone of the SHA-256 pkg repo with a local SHA-256 bare remote, after a feat: commit, and checks it computes the next version 0.2.0 from tag v0.1.0."
cli_clone "$WORK/cli"
git clone -q --bare "$WORK/cli" "$WORK/remote.git"
cd "$WORK/cli" && git remote set-url origin "file://$WORK/remote.git"
export npm_config_cache="$WORK/npmcache" npm_config_audit=false npm_config_fund=false
run npm install --save-dev semantic-release || probe_error "npm install semantic-release failed: $(errline)"
SUBJECT_VERSION=$(node -p "require('semantic-release/package.json').version")
printf '{"repositoryUrl":"file://%s","branches":["main"],"plugins":["@semantic-release/commit-analyzer","@semantic-release/release-notes-generator"]}\n' "$WORK/remote.git" > .releaserc.json
echo feat > feat.txt; git add feat.txt .releaserc.json; git commit -qm "feat: probe feature"; git push -q origin main
run npx semantic-release --dry-run --no-ci; rc=$?
check "semantic-release --dry-run runs" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
check "finds tag v0.1.0 on the branch" $(grep -q 'Found git tag v0.1.0' "$WORK/last.out" && echo 1 || echo 0) "$(grep -m1 -E 'git tag|No git tag' "$WORK/last.out" | sed 's/.*› //')"
check "next release version is 0.2.0" $(grep -qE 'next release version is 0\.2\.0' "$WORK/last.out" && echo 1 || echo 0) "$(grep -m1 -E 'next release version|no new version' "$WORK/last.out" | sed 's/.*› //')"
finish
