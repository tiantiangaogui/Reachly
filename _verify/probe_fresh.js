const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const target = process.argv[2];
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox','--disable-setuid-sandbox','--ignore-certificate-errors',
           '--proxy-server=http://127.0.0.1:7897','--proxy-bypass-list=127.0.0.1;localhost'],
  });
  const page = await browser.newPage();
  await page.setCacheEnabled(false);
  const errs = [];
  page.on('pageerror', e => errs.push(String(e.message || e)));
  await page.goto(target, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise(r => setTimeout(r, 8000));
  const ls = await page.evaluate(() => {
    const o = {};
    for (let i=0;i<localStorage.length;i++){ const k=localStorage.key(i); o[k]=String(localStorage.getItem(k)).slice(0,60); }
    return o;
  });
  const txt = await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
    return document.body.innerText ? document.body.innerText.replace(/\s+/g,' ').slice(0,200) : '';
  });
  console.log(target);
  console.log('errors:', JSON.stringify(errs));
  console.log('ls keys:', JSON.stringify(Object.keys(ls)));
  console.log('ls sample:', JSON.stringify(ls).slice(0,300));
  await browser.close();
})().catch(e=>{console.error(e);process.exit(1)});
