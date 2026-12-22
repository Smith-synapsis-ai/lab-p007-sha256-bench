#!/usr/bin/env bash
# pkg/go-modules-proxy (default GOPROXY: proxy.golang.org + sum.golang.org) and pkg/go-modules-direct (GOPROXY=direct).
. "$(dirname "$0")/lib.sh"
MODE="${GO_MODE:-proxy}"
NAME="Go modules ($MODE)"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://go.dev/ref/mod"
QNIGHY=""
if [ "$MODE" = direct ]; then export GOPROXY=direct GONOSUMDB="$PKG_MODULE" GOFLAGS=-mod=mod; TESTED="go get the Go fixture from the SHA-256 pkg repo with GOPROXY=direct (the go command runs git itself), pinned by 64-char commit and by tag v0.1.0, then builds against it."
else export GOPROXY=https://proxy.golang.org,direct GOFLAGS=-mod=mod; unset GONOSUMDB GOPRIVATE GONOSUMCHECK; TESTED="go get the Go fixture from the SHA-256 pkg repo through the default module proxy and checksum DB (proxy.golang.org, sum.golang.org), pinned by 64-char commit and by tag v0.1.0, then builds against it."; fi
command -v go >/dev/null || probe_error "Go is not installed on the runner"
SUBJECT_VERSION=$(go env GOVERSION)
export GOPATH="$WORK/gopath" GOMODCACHE="$WORK/gopath/mod" GOCACHE="$WORK/gocache"
for pin in sha tag; do
  d="$WORK/m-$pin"; mkdir -p "$d" && cd "$d" && go mod init probe >/dev/null 2>&1
  ref=$PIN_SHA; [ $pin = tag ] && ref=$TAG
  run go get "$PKG_MODULE@$ref"; rc=$?
  check "go get pinned by $pin ($MODE)" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ $rc -eq 0 ]; then
    v=$(go list -m -f '{{.Version}}' "$PKG_MODULE")
    if [ $pin = sha ]; then check "pseudo-version names the pinned commit" $([[ "$v" == v0.1.1-0.*-${PIN_SHA:0:12} ]] && echo 1 || echo 0) "pseudo-version $v" 0
    else check "tag resolves to version v0.1.0" $([ "$v" = v0.1.0 ] && echo 1 || echo 0) "version $v" 0; fi
    printf 'package main\nimport (\n\t"fmt"\n\tfx "%s"\n)\nfunc main() { fmt.Println(fx.Hello()) }\n' "$PKG_MODULE" > main.go
    run go run .; check "build and run against the module ($pin)" $(grep -q 'SHA-256' "$WORK/last.out" && echo 1 || echo 0) "$(tail -1 "$WORK/last.out")" 0
  fi
done
finish
