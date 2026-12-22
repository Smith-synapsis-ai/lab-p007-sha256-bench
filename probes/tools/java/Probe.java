// JGit probe (Smith Lab, LAB-P007).
import java.io.File;
import org.eclipse.jgit.api.Git;
import org.eclipse.jgit.lib.*;
import org.eclipse.jgit.revwalk.*;

public class Probe {
  static boolean check(String n, boolean ok, String d, boolean main) {
    d = String.valueOf(d).replace('|', '/').replace('\n', ' ');
    if (d.length() > 350) d = d.substring(0, 350);
    System.out.println("CHECK|" + (ok ? 1 : 0) + "|" + n + "|" + d + "|" + (main ? 1 : 0));
    return ok;
  }
  static void probe(String label, Repository r, String expect, int count, boolean main) {
    try {
      ObjectId h = r.resolve("HEAD");
      String hs = h == null ? "null" : h.name();
      check(label + ": HEAD is 64 hex and equals the CLI", hs.matches("[0-9a-f]{64}") && hs.equals(expect), "HEAD " + hs, main);
    } catch (Exception e) { check(label + ": HEAD", false, e.toString(), main); return; }
    try (RevWalk w = new RevWalk(r)) {
      w.markStart(w.parseCommit(r.resolve("HEAD"))); int n = 0; for (RevCommit c : w) n++;
      check(label + ": walk the log", n == count, n + " commits (CLI " + count + ")", main);
    } catch (Exception e) { check(label + ": walk the log", false, e.toString(), main); }
  }
  public static void main(String[] a) throws Exception {
    String cli = a[0], url = a[1], dest = a[2], expect = a[3]; int count = Integer.parseInt(a[4]);
    try (Git g = Git.open(new File(cli))) {
      check("open a git-CLI clone", true, "Git.open ok", true);
      probe("CLI clone", g.getRepository(), expect, count, true);
    } catch (Throwable e) { check("open a git-CLI clone", false, e.toString(), true); }
    try (Git g = Git.cloneRepository().setURI(url).setDirectory(new File(dest)).call()) {
      check("clone over HTTPS", true, "cloneRepository ok", false);
      probe("JGit clone", g.getRepository(), expect, count, false);
    } catch (Throwable e) { check("clone over HTTPS", false, e.toString(), false); }
    System.out.println("DONE");
  }
}
