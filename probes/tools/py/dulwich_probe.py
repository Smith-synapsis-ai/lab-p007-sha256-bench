import sys
from common import HEX64, check, done, short, step
from dulwich.repo import Repo
from dulwich import porcelain

cli, url, dest, expect, count = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5])
st = {}

def open_repo():
    st["r"] = Repo(cli)
    return True, "Repo() opened the CLI clone"
if step("open a git-CLI clone", open_repo):
    def head():
        h = st["r"].head().decode()
        return bool(HEX64.match(h)) and h == expect, f"HEAD {short(h)} vs CLI {short(expect)}"
    step("HEAD is 64 hex and equals the CLI", head)
    def walk():
        n = sum(1 for _ in st["r"].get_walker())
        return n == count, f"{n} commits (CLI {count})"
    step("walk the log", walk)
    def blob():
        r = st["r"]; tree = r[r[r.head()].tree]
        mode, sha = tree[b"README.md"]
        data = r[sha].data.decode()
        return data.startswith("# lab-p007"), f"README blob {short(sha.decode())}: {data.splitlines()[0][:40]}"
    step("read a blob", blob, main=False)

def clone():
    r = porcelain.clone(url, dest, errstream=sys.stderr.buffer)
    st["c"] = r
    h = r.head().decode()
    return h == expect, f"porcelain.clone HEAD {short(h)}"
if step("clone over HTTPS", clone, main=False):
    def commit():
        open(dest + "/probe.txt", "w").write("x\n")
        porcelain.add(dest, [dest + "/probe.txt"])
        c = porcelain.commit(dest, message=b"probe commit", author=b"Smith <smith+lab@synapsis-analytics.com>",
                             committer=b"Smith <smith+lab@synapsis-analytics.com>").decode()
        return bool(HEX64.match(c)), f"new commit {short(c)}"
    step("create a commit", commit, main=False)
done()
