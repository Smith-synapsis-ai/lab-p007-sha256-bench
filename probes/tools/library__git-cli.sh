#!/usr/bin/env bash
# library/git-cli — the git CLI on the runner (baseline).
. "$(dirname "$0")/lib.sh"
NAME="Git (CLI)"; KIND=library; CATEGORY="Git implementations"; HOMEPAGE="https://git-scm.com/"
QNIGHY="categories/frontends/git.md"
TESTED="Clones the SHA-256 pkg repo over HTTPS with the runner's git, then checks object format, 64-hex HEAD against ls-remote, log, tag, blob read, fsck and a new local commit."
SUBJECT_VERSION=$(git --version | awk '{print $3}')
d="$WORK/clone"
run git clone "$PKG_URL" "$d"; rc=$?
check "git clone over HTTPS" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
[ $rc -eq 0 ] || finish
fmt=$(git -C "$d" rev-parse --show-object-format)
check "object format is sha256" $([ "$fmt" = sha256 ] && echo 1 || echo 0) "rev-parse --show-object-format: $fmt"
head=$(git -C "$d" rev-parse HEAD); remote=$(git ls-remote "$PKG_URL" refs/heads/main | cut -f1)
check "HEAD is 64 hex and equals ls-remote main" $(is_hex64 "$head" && [ "$head" = "$remote" ] && echo 1 || echo 0) "HEAD $(short "$head"), ls-remote $(short "$remote")"
n=$(git -C "$d" rev-list --count HEAD)
check "git log walks history" $([ "$n" -ge 2 ] && echo 1 || echo 0) "$n commits"
t=$(git -C "$d" rev-parse "$TAG^{commit}")
check "tag $TAG peels to the fixture commit" $([ "$t" = "$TAG_SHA" ] && echo 1 || echo 0) "$(short "$t")"
git -C "$d" merge-base --is-ancestor "$PIN_SHA" HEAD; check "pinned commit is in history" $(okc $?) "$(short "$PIN_SHA")"
b=$(git -C "$d" cat-file -p HEAD:README.md | head -1)
check "read a blob" $([[ "$b" == "# lab-p007"* ]] && echo 1 || echo 0) "README first line: $b"
run git -C "$d" fsck --strict; check "git fsck --strict" $(okc $?) "$(errline)"
echo x > "$d/new.txt"; git -C "$d" add new.txt && run git -C "$d" commit -qm "probe commit"; rc=$?
nc=$(git -C "$d" rev-parse HEAD)
check "create a commit" $([ $rc -eq 0 ] && is_hex64 "$nc" && echo 1 || echo 0) "new commit $(short "$nc")"
finish
