const O = require('./lib/out.cjs');
const stages = process.argv.slice(2).length ? process.argv.slice(2) : ['models', 'rigs', 'ui', 'ui2', 'docs'];
(async () => {
  O.load(); const ctx = {};
  for (const s of stages) { const t = Date.now(); console.log('== stage', s); await require('./stages/' + s + '.cjs')(ctx); O.save(); console.log('   done in', ((Date.now() - t) / 1000).toFixed(1) + 's'); }
})().catch((e) => { console.error(e); process.exit(1); });
