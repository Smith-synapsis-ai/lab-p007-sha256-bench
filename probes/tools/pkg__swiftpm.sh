#!/usr/bin/env bash
# pkg/swiftpm — Swift Package Manager .package(url:, revision:) and exact: "0.1.0".
. "$(dirname "$0")/lib.sh"
NAME="Swift Package Manager"; KIND=package-manager; CATEGORY="Package managers"; HOMEPAGE="https://www.swift.org/documentation/package-manager/"
QNIGHY="categories/packaging/swift-package-manager.md"
TESTED="swift build of a scratch package depending on the Swift fixture in the SHA-256 pkg repo by revision: <64-char sha> and by exact: \"0.1.0\" (tag v0.1.0), checking Package.resolved."
command -v swift >/dev/null || probe_error "Swift is not installed on this runner"
SUBJECT_VERSION=$(swift --version 2>&1 | grep -oE 'Swift version [0-9.]+' | awk '{print $3}')
for pin in sha tag; do
  d="$WORK/s-$pin"; mkdir -p "$d/Sources/Probe" && cd "$d"
  if [ $pin = sha ]; then req="revision: \"$PIN_SHA\""; want=$PIN_SHA; else req="exact: \"0.1.0\""; want=$TAG_SHA; fi
  cat > Package.swift <<SW
// swift-tools-version:5.7
import PackageDescription
let package = Package(name: "Probe",
  dependencies: [.package(url: "$PKG_URL", $req)],
  targets: [.executableTarget(name: "Probe", dependencies: [.product(name: "SmithLabSHA256Fixture", package: "lab-p007-sha256-pkg")])])
SW
  printf 'import SmithLabSHA256Fixture\nprint(SmithLabSHA256Fixture.hello())\n' > Sources/Probe/main.swift
  run swift run -c release Probe; rc=$?
  check "swift build with dependency pinned by $pin" $([ $rc -eq 0 ] && grep -q SHA-256 "$WORK/last.out" && echo 1 || echo 0) "exit $rc $( [ $rc -ne 0 ] && errline)"
  if [ -f Package.resolved ]; then r=$(grep -m1 '"revision"' Package.resolved | grep -oE '[0-9a-f]{40,64}'); check "Package.resolved revision is the 64-char commit ($pin)" $([ "$r" = "$want" ] && echo 1 || echo 0) "revision $r" 0; fi
done
finish
