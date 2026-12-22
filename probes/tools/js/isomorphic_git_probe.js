'use strict';
const fs = require('fs');
const path = require('path');
const { HEX64, step, short, done } = require('./common');
const [cli, url, dest, expect, count] = process.argv.slice(2);
const git = require(path.join(process.env.NODE_DEPS, 'node_modules/isomorphic-git'));
const http = require(path.join(process.env.NODE_DEPS, 'node_modules/isomorphic-git/http/node'));
(async () => {
  await step('open a git-CLI clone (resolveRef HEAD)', async () => {
    const h = await git.resolveRef({ fs, dir: cli, ref: 'HEAD' });
    return [HEX64.test(h) && h === expect, `HEAD ${short(h)} vs CLI ${short(expect)}`];
  });
  await step('walk the log of the CLI clone', async () => {
    const log = await git.log({ fs, dir: cli });
    return [log.length === Number(count), `${log.length} commits (CLI ${count})`];
  });
  await step('read a blob from the CLI clone', async () => {
    const h = await git.resolveRef({ fs, dir: cli, ref: 'HEAD' });
    const { blob } = await git.readBlob({ fs, dir: cli, oid: h, filepath: 'README.md' });
    return [Buffer.from(blob).toString().startsWith('# lab-p007'), 'README.md read'];
  }, false);
  const cloned = await step('clone over HTTPS', async () => {
    await git.clone({ fs, http, dir: dest, url });
    const h = await git.resolveRef({ fs, dir: dest, ref: 'HEAD' });
    return [h === expect, `clone HEAD ${short(h)}`];
  }, false);
  if (cloned) {
    await step('create a commit', async () => {
      fs.writeFileSync(path.join(dest, 'probe.txt'), 'x\n');
      await git.add({ fs, dir: dest, filepath: 'probe.txt' });
      const c = await git.commit({ fs, dir: dest, message: 'probe commit', author: { name: 'Smith', email: 'smith+lab@synapsis-analytics.com' } });
      return [HEX64.test(c), `new commit ${short(c)}`];
    }, false);
  }
  done();
})();
