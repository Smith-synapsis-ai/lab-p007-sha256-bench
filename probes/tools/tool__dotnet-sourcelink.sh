#!/usr/bin/env bash
# tool/dotnet-sourcelink — dotnet build (SourceLink / Microsoft.Build.Tasks.Git, on by default in the SDK) inside a SHA-256 repo.
. "$(dirname "$0")/lib.sh"
NAME="dotnet build (SourceLink, Microsoft.Build.Tasks.Git)"; KIND=tool; CATEGORY="Build and release tools"; HOMEPAGE="https://github.com/dotnet/sourcelink"
QNIGHY=""; UPSTREAM="https://github.com/orgs/community/discussions/214481"
TESTED="Runs dotnet build on a new class library inside a fresh clone of the SHA-256 pkg repo (SourceLink reads the repo through Microsoft.Build.Tasks.Git) and checks the assembly's informational version carries the 64-char commit."
cli_clone "$WORK/cli"
command -v dotnet >/dev/null || probe_error ".NET SDK not installed on the runner"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
SUBJECT_VERSION=".NET SDK $(dotnet --version)"
cd "$WORK/cli" && mkdir -p lib && cd lib
run dotnet new classlib -n Probe -o . --force || probe_error "dotnet new classlib failed: $(errline)"
run dotnet build -c Release -o out; rc=$?
check "dotnet build inside a SHA-256 repo" $(okc $rc) "exit $rc $( [ $rc -ne 0 ] && errline)"
if [ $rc -eq 0 ]; then
  iv=$(strings -el out/Probe.dll 2>/dev/null | grep -m1 -E '\+[0-9a-f]{40,64}'; strings out/Probe.dll | grep -m1 -E '\+[0-9a-f]{40,64}')
  check "InformationalVersion carries the 64-char commit" $(echo "$iv" | grep -q "+$EXPECT_HEAD" && echo 1 || echo 0) "$(echo "$iv" | head -1)" 0
fi
finish
