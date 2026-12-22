#!/usr/bin/env bash
# library/jgit — Eclipse JGit (latest release on Maven Central).
. "$(dirname "$0")/lib.sh"
NAME="JGit"; KIND=library; CATEGORY="Git implementations"; HOMEPAGE="https://github.com/eclipse-jgit/jgit"
QNIGHY="categories/core/jgit.md"
TESTED="Opens a git-CLI clone of the SHA-256 pkg repo with the latest JGit (Git.open), resolves HEAD and walks the log, then cloneRepository over HTTPS."
cli_clone "$WORK/cli"
command -v mvn >/dev/null && command -v java >/dev/null || probe_error "Java/Maven not installed on the runner"
V=$(curl -s 'https://repo1.maven.org/maven2/org/eclipse/jgit/org.eclipse.jgit/maven-metadata.xml' | sed -n 's:.*<release>\(.*\)</release>.*:\1:p')
[ -n "$V" ] || probe_error "could not read the JGit version from Maven Central"
SUBJECT_VERSION="$V"
mkdir -p "$WORK/j" && cd "$WORK/j"
cat > pom.xml <<POM
<project xmlns="http://maven.apache.org/POM/4.0.0"><modelVersion>4.0.0</modelVersion>
<groupId>lab</groupId><artifactId>probe</artifactId><version>0</version>
<dependencies><dependency><groupId>org.eclipse.jgit</groupId><artifactId>org.eclipse.jgit</artifactId><version>$V</version></dependency>
<dependency><groupId>org.slf4j</groupId><artifactId>slf4j-nop</artifactId><version>2.0.17</version></dependency></dependencies></project>
POM
run mvn -q -B dependency:copy-dependencies -DoutputDirectory=lib || probe_error "Maven could not fetch JGit $V: $(errline)"
# JGit 7+/8 class files may need a newer JDK than the runner default: use the JDK the jar was built for.
CV=$(unzip -p lib/org.eclipse.jgit-$V.jar org/eclipse/jgit/api/Git.class | head -c 8 | od -An -tu1 | awk '{print $8}')
JV=$((CV - 44)); echo "JGit class files need Java $JV"
JH_VAR="JAVA_HOME_${JV}_X64"; JH="${!JH_VAR:-}"
if [ -z "$JH" ] && ! java -version 2>&1 | grep -qE "version \"$JV"; then
  curl -sSfL -o jdk.tgz "https://api.adoptium.net/v3/binary/latest/$JV/ga/linux/x64/jdk/hotspot/normal/eclipse" || probe_error "could not download a Java $JV JDK for JGit $V"
  mkdir -p jdk && tar xzf jdk.tgz -C jdk --strip-components=1 && JH="$PWD/jdk"
fi
[ -n "$JH" ] && export JAVA_HOME="$JH" PATH="$JH/bin:$PATH"
SUBJECT_VERSION="$V (Java $(java -version 2>&1 | head -1 | grep -oE '"[^"]+"' | tr -d '"'))"
cp "$PROBES_DIR/java/Probe.java" .
run javac -cp "lib/*" Probe.java || probe_error "compiling the JGit probe failed: $(errline)"
run_prog java -cp "lib/*:." Probe "$WORK/cli" "$PKG_URL" "$WORK/jclone" "$EXPECT_HEAD" "$EXPECT_COUNT"
finish
