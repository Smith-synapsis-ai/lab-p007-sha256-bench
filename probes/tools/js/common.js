'use strict';
// Tiny check helper for Node probe programs (Smith Lab, LAB-P007).
const HEX64 = /^[0-9a-f]{64}$/;
const clean = (s) => String(s).replace(/\|/g, '/').replace(/\n/g, ' ').slice(0, 350);
function check(name, ok, detail = '', main = true) {
  console.log(`CHECK|${ok ? 1 : 0}|${clean(name)}|${clean(detail)}|${main ? 1 : 0}`);
  return ok;
}
async function step(name, fn, main = true) {
  try { const [ok, detail] = await fn(); check(name, ok, detail, main); return ok; }
  catch (e) { console.error(e); check(name, false, `${e && e.name}: ${e && e.message}`, main); return false; }
}
const short = (h) => (h && h.length > 12 ? `${h.slice(0, 8)}…${h.slice(-4)}` : String(h));
function done() { console.log('DONE'); }
module.exports = { HEX64, check, step, short, done };
