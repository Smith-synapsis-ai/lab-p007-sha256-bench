#!/usr/bin/env bash
# library/gitoxide — the gix CLI (latest release binary, max-pure build).
. "$(dirname "$0")/lib.sh"
NAME="gitoxide (gix CLI)"; KIND=library; CATEGORY="Git implementations"; HOMEPAGE="https://github.com/GitoxideLabs/gitoxide"
QNIGHY="categories/core/gitoxide.md"
TESTED="Downloads the latest gix release binary, clones the SHA-256 pkg repo over HTTPS, resolves HEAD, lists the log, reads a blob and verifies the repo; also resolves HEAD in a git-CLI clone."
cli_clone "$WORK/cli"
TAGV=$(curl -s https://api.github.com/repos/GitoxideLabs/gitoxide/releases/latest | python3 -c 'import json,sys;print(json.load(sys.stdin)["tag_name"])') || probe_error "could not read the latest gitoxide release"
SUBJECT_VERSION="$TAGV"
mkdir -p "$WORK/gx" && cd "$WORK/gx"
curl -sSfL -o gx.tgz "https://github.com/GitoxideLabs/gitoxide/releases/download/$TAGV/gitoxide-max-pure-$TAGV-x86_64-unknown-linux-musl.tar.gz" || probe_error "could not download gix $TAGV"
tar xzf gx.tgz; G=$(find "$WORK/gx" -name gix -type f | head -1); [ -x "$G" ] || probe_error "gix binary not found in the release archive"
run "$G" -r "$WORK/cli" rev parse HEAD; h=$(tail -1 "$WORK/last.out")
check "rev parse HEAD in a git-CLI clone" $([ "$h" = "$EXPECT_HEAD" ] && echo 1 || echo 0) "$(short "$h")"
run "$G" clone "$PKG_URL" "$WORK/gclone"; rc=$?
check "gix clone over HTTPS" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then
  run "$G" -r "$WORK/gclone" rev parse HEAD; h=$(tail -1 "$WORK/last.out")
  check "cloned HEAD is 64 hex and equals the CLI" $(is_hex64 "$h" && [ "$h" = "$EXPECT_HEAD" ] && echo 1 || echo 0) "$(short "$h")"
  run "$G" -r "$WORK/gclone" log; n=$(grep -cE '^[0-9a-f]{7,64}' "$WORK/last.out")
  check "gix log lists the history" $([ "$n" -ge "$EXPECT_COUNT" ] && echo 1 || echo 0) "$n log lines (CLI $EXPECT_COUNT commits)" 0
  run "$G" -r "$WORK/gclone" cat HEAD:README.md; check "gix cat reads a blob" $(grep -q '^# lab-p007' "$WORK/last.out" && echo 1 || echo 0) "$(head -1 "$WORK/last.out")" 0
  run "$G" -r "$WORK/gclone" verify; rc=$?; check "gix verify" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)" 0
  git -C "$WORK/gclone" fsck >/dev/null 2>&1; check "git fsck accepts the gix clone" $(okc $?) "" 0
fi
finish
