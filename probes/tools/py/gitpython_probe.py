import sys
from common import HEX64, check, done, short, step
import git

cli, url, dest, expect, count = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5])
st = {}

def open_repo():
    st["r"] = git.Repo(cli)
    return True, "Repo() opened the CLI clone"
if step("open a git-CLI clone", open_repo):
    def head():
        h = st["r"].head.commit.hexsha
        return bool(HEX64.match(h)) and h == expect, f"HEAD {short(h)} vs CLI {short(expect)}"
    step("HEAD is 64 hex and equals the CLI", head)
    def walk():
        cs = list(st["r"].iter_commits())
        return len(cs) == count and all(HEX64.match(c.hexsha) for c in cs), f"{len(cs)} commits (CLI {count})"
    step("walk the log (iter_commits)", walk)
    def blob():
        b = st["r"].head.commit.tree / "README.md"
        data = b.data_stream.read().decode()
        return data.startswith("# lab-p007") and bool(HEX64.match(b.hexsha)), f"README blob {short(b.hexsha)}"
    step("read a blob", blob, main=False)
    def tag():
        t = st["r"].tags["v0.1.0"].commit.hexsha
        return t.startswith("343ed2e8"), f"v0.1.0 -> {short(t)}"
    step("resolve the annotated tag", tag, main=False)

def clone():
    r = git.Repo.clone_from(url, dest)
    st["c"] = r
    h = r.head.commit.hexsha
    return h == expect, f"clone_from HEAD {short(h)}"
if step("clone over HTTPS (clone_from)", clone, main=False):
    def commit():
        r = st["c"]
        open(dest + "/probe.txt", "w").write("x\n")
        r.index.add(["probe.txt"])
        c = r.index.commit("probe commit")
        cli_head = r.git.rev_parse("HEAD")
        return c.hexsha == cli_head and bool(HEX64.match(c.hexsha)), f"index.commit {short(c.hexsha)}, git rev-parse {short(cli_head)}"
    step("create a commit (index.commit)", commit, main=False)
    def fsck():
        out = st["c"].git.fsck("--strict")
        return True, "git fsck --strict clean after index.commit"
    step("fsck after GitPython commit", fsck, main=False)
done()
