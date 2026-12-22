#!/usr/bin/env bash
# library/libgit2sharp — LibGit2Sharp (latest NuGet package).
. "$(dirname "$0")/lib.sh"
NAME="LibGit2Sharp"; KIND=library; CATEGORY="Git bindings"; HOMEPAGE="https://github.com/libgit2/libgit2sharp"
QNIGHY="categories/bindings/libgit2sharp.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with the latest LibGit2Sharp, reads HEAD and counts commits, then Repository.Clone over HTTPS."
cli_clone "$WORK/cli"
command -v dotnet >/dev/null || probe_error ".NET SDK not installed on the runner"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
mkdir -p "$WORK/cs" && cd "$WORK/cs"
run dotnet new console -o . --force || probe_error "dotnet new console failed: $(errline)"
run dotnet add package LibGit2Sharp || probe_error "dotnet add package LibGit2Sharp failed: $(errline)"
SUBJECT_VERSION=$(sed -n 's/.*Include="LibGit2Sharp" Version="\([^"]*\)".*/\1/p' cs.csproj)
cp "$PROBES_DIR/dotnet/Program.cs" Program.cs
# Build outside any git repo so SourceLink does not interfere with this probe.
run dotnet build -c Release -o out -p:EnableSourceLink=false -p:EnableSourceControlManagerQueries=false || probe_error "building the LibGit2Sharp probe failed: $(errline)"
run_prog dotnet out/cs.dll "$WORK/cli" "$PKG_URL" "$WORK/nclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
