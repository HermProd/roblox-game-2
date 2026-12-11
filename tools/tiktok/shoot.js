const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1080, height: 1920 } });
  await p.goto('file://' + __dirname + '/trailer.html');
  await p.evaluate(() => document.fonts.ready);
  // preload turntable frames
  await p.evaluate(async () => { await Promise.all(Array.from({ length: 72 }, (_, i) => new Promise(r => { const im = new Image(); im.onload = r; im.onerror = r; im.src = 'spin/f_' + String(i + 1).padStart(4, '0') + '.png'; }))); });
  fs.mkdirSync(__dirname + '/frames', { recursive: true });
  const only = process.argv[2] ? process.argv[2].split(',').map(Number) : null;
  const FPS = 30, N = 30 * FPS;
  const list = only ? only.map(s => Math.round(s * FPS)) : [...Array(N).keys()];
  for (const i of list) {
    await p.evaluate(t => window.render(t), i / FPS);
    await p.evaluate(() => new Promise(r => requestAnimationFrame(() => r())));
    await p.screenshot({ path: __dirname + '/frames/' + String(i).padStart(4, '0') + '.jpg', type: 'jpeg', quality: 92 });
  }
  await b.close();
})();
