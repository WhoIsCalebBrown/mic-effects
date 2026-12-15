// Regenerate after changing factory settings: node scripts/catalog.cjs
const fs = require('node:fs'), vm = require('node:vm');
const ctx = {};
vm.runInNewContext(fs.readFileSync('plugin/Presets.js','utf8').replace(/^\.pragma library/,''),ctx);
const panel = fs.readFileSync('plugin/Panel.qml','utf8');
vm.runInNewContext(panel.match(/function micPresetBase\(\) \{[\s\S]*?\n  \}/)[0],ctx);
const factories = ctx.mic.map(({key,label,set}) => {
  const {eqPreset,...settings} = set;
  const eq = ctx.eq.find(x=>x.key===eqPreset);
  if (eqPreset && !eq) throw Error('Unknown EQ: '+eqPreset);
  return {key,label,set:{...ctx.micPresetBase(),...settings,enabled:true,eq:(eq?.bands||[]).map(b=>({on:true,...b}))}};
});
fs.writeFileSync('scripts/factory-presets.json',JSON.stringify(factories,null,2)+'\n');
fs.writeFileSync('plugin/catalog.json',JSON.stringify({mic:ctx.mic,eq:ctx.eq})+'\n');
