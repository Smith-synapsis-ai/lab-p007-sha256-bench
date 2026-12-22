import sys
from common import HEX64, check, done, short, step
import pygit2

cli, url, dest, expect, count = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5])
st = {}
print("pygit2", pygit2.__version__, "libgit2", pygit2.LIBGIT2_VERSION, flush=True)

def open_repo():
    st["r"] = pygit2.Repository(cli)
    return True, "Repository() opened the CLI clone"
if step("open a git-CLI clone", open_repo):
    def head():
        h = str(st["r"].head.target)
        return bool(HEX64.match(h)) and h == expect, f"HEAD {short(h)} vs CLI {short(expect)}"
    step("HEAD is 64 hex and equals the CLI", head)
    def walk():
        r = st["r"]
        n = sum(1 for _ in r.walk(r.head.target))
        return n == count, f"{n} commits (CLI {count})"
    step("walk the log", walk)
    def blob():
        r = st["r"]; c = r[r.head.target]
        b = c.tree["README.md"]
        data = r[b.id].data.decode()
        return data.startswith("# lab-p007"), f"README blob {short(str(b.id))}"
    step("read a blob", blob, main=False)

def clone():
    r = pygit2.clone_repository(url, dest)
    st["c"] = r
    h = str(r.head.target)
    return h == expect, f"clone_repository HEAD {short(h)}"
if step("clone over HTTPS (clone_repository)", clone, main=False):
    def commit():
        r = st["c"]
        open(dest + "/probe.txt", "w").write("x\n")
        r.index.add("probe.txt"); r.index.write()
        tree = r.index.write_tree()
        sig = pygit2.Signature("Smith", "smith+lab@synapsis-analytics.com")
        c = str(r.create_commit("HEAD", sig, sig, "probe commit", tree, [r.head.target]))
        return bool(HEX64.match(c)), f"new commit {short(c)}"
    step("create a commit", commit, main=False)
done()
