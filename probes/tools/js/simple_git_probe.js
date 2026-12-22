'use strict';
const fs = require('fs');
const path = require('path');
const { HEX64, step, short, done } = require('./common');
const [cli, url, dest, expect, count] = process.argv.slice(2);
const { simpleGit } = require(path.join(process.env.NODE_DEPS, 'node_modules/simple-git'));
(async () => {
  const g = simpleGit(cli);
  await step('revparse HEAD in a git-CLI clone', async () => {
    const h = (await g.revparse(['HEAD'])).trim();
    return [HEX64.test(h) && h === expect, `HEAD ${short(h)}`];
  });
  await step('log() parses commits with 64-hex hashes', async () => {
    const log = await g.log();
    const ok = log.all.length === Number(count) && log.all.every((c) => HEX64.test(c.hash)) && log.latest.hash === expect;
    return [ok, `${log.all.length} commits, latest ${short(log.latest && log.latest.hash)}`];
  });
  await step('status() and branch()', async () => {
    const b = await g.branch();
    const c = b.branches.main && b.branches.main.commit;
    const ok = b.current === 'main' && !!c && expect.startsWith(c);
    return [ok, `current ${b.current}, branch commit ${b.branches.main && b.branches.main.commit}`];
  }, false);
  const cloned = await step('clone over HTTPS', async () => {
    await simpleGit().clone(url, dest);
    const h = (await simpleGit(dest).revparse(['HEAD'])).trim();
    return [h === expect, `clone HEAD ${short(h)}`];
  }, false);
  if (cloned) {
    await step('commit() returns the new commit', async () => {
      fs.writeFileSync(path.join(dest, 'probe.txt'), 'x\n');
      const s = simpleGit(dest);
      await s.add('probe.txt');
      const r = await s.commit('probe commit');
      const h = (await s.revparse(['HEAD'])).trim();
      // A full ID must be 64 hex; an abbreviation is fine, but exactly 40 characters means a truncated SHA-256 ID.
      const ok = h.startsWith(r.commit) && r.commit.length >= 7 && (r.commit.length === 64 || r.commit.length < 40);
      return [ok, `commit() -> '${r.commit}' (${r.commit.length} chars), HEAD ${short(h)}`];
    }, false);
  }
  done();
})();
