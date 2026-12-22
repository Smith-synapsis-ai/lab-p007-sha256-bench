#!/usr/bin/env bash
# library/go-git (v5, latest stable) and library/go-git-v6 (latest v6 pre-release) — set GOGIT_MAJOR=v6 for the latter.
. "$(dirname "$0")/lib.sh"
MAJOR="${GOGIT_MAJOR:-v5}"
NAME="go-git ($MAJOR)"; KIND=library; CATEGORY="Git implementations"; HOMEPAGE="https://github.com/go-git/go-git"
QNIGHY="categories/core/go-git.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with go-git $MAJOR (PlainOpen), checks HEAD, walks the log and reads a blob, then PlainClone over HTTPS and the same checks."
cli_clone "$WORK/cli"
command -v go >/dev/null || probe_error "Go is not installed on the runner"
m="$WORK/mod"; mkdir -p "$m"; cp "$PROBES_DIR/go/main.go" "$m/"
cd "$m"
if [ "$MAJOR" = v6 ]; then
  sed -i.bak -e 's#github.com/go-git/go-git/v5#github.com/go-git/go-git/v6#g' -e 's#git.PlainClone(dest, false, #git.PlainClone(dest, #' main.go && rm -f main.go.bak
  VER=$(curl -s https://proxy.golang.org/github.com/go-git/go-git/v6/@v/list | sort -V | tail -1)
  [ -n "$VER" ] || VER=latest
else
  VER=latest
fi
go mod init probe >/dev/null 2>&1
run go get "github.com/go-git/go-git/$MAJOR@$VER" || probe_error "go get go-git $MAJOR failed: $(errline)"
SUBJECT_VERSION=$(go list -m -f '{{.Version}}' "github.com/go-git/go-git/$MAJOR")
run go mod tidy
run go build -o probe . || probe_error "building the go-git $MAJOR probe failed (API change?): $(errline)"
run_prog ./probe "$WORK/cli" "$PKG_URL" "$WORK/gclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
