// 给导出的法律文本 HTML 截图，确认排版正常（不依赖任何外网）。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const path = require('path');
const OUT = 'C:/project/Reachly/_verify/screenshots/';
const FILES = [
  ['C:/project/Reachly/docs/legal/terms-of-service.html', 'legal_terms.png'],
  ['C:/project/Reachly/docs/legal/privacy-policy.html', 'legal_privacy.png'],
];

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--allow-file-access-from-files'],
  });
  for (const [file, out] of FILES) {
    const page = await browser.newPage();
    await page.setViewport({ width: 860, height: 1200, deviceScaleFactor: 1 });
    await page.goto('file:///' + file.replace(/\\/g, '/'), { waitUntil: 'load' });
    await page.screenshot({ path: OUT + out, fullPage: false });
    const info = await page.evaluate(() => ({
      title: document.title,
      h1: (document.querySelector('h1') || {}).textContent,
      sections: document.querySelectorAll('section').length,
      bullets: document.querySelectorAll('li').length,
      paragraphs: document.querySelectorAll('p').length,
      bodyHeight: document.body.scrollHeight,
    }));
    console.log(`  ${out}: ${JSON.stringify(info)}`);
    await page.close();
  }
  await browser.close();
})();
