// PR #41 web verification (Dec 1, 2026). Emulation, not a real phone. Serve a web export, then
// PLAYWRIGHT_BROWSERS_PATH=<dir with webkit> node tools/web_verify.js iphone_land http://localhost:8041/ /tmp/out '[["tap",157,221],["wait",40000],["shot","brief"]]'
// Profiles: iphone_land, iphone_port (WebKit), android_land (Pixel 7, Chromium), desktop_chrome, desktop_safari.
// node drive.js <profile> <url> <outdir> '<json steps>'
// steps: ["tap",x,y] | ["click",x,y] | ["wait",ms] | ["shot",name] | ["size",w,h] | ["key",name]
const pw=require('playwright');const fs=require('fs');
const [,,prof,url,out,stepsJson]=process.argv;fs.mkdirSync(out,{recursive:true});
const steps=JSON.parse(stepsJson);
const PROF={
 iphone_land:{b:'webkit',ctx:()=>pw.devices['iPhone 11 landscape']},
 iphone_port:{b:'webkit',ctx:()=>pw.devices['iPhone 11']},
 android_land:{b:'chromium',ctx:()=>{const d=pw.devices['Pixel 7 landscape'];return {viewport:d.viewport,deviceScaleFactor:d.deviceScaleFactor,isMobile:true,hasTouch:true,userAgent:d.userAgent}}},
 desktop_chrome:{b:'chromium',ctx:()=>({viewport:{width:1280,height:720}})},
 desktop_safari:{b:'webkit',ctx:()=>({viewport:{width:1280,height:720}})},
};
(async()=>{
 const P=PROF[prof];const t0=Date.now();
 const b=await pw[P.b].launch(P.b==='chromium'?{args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']}:{});
 const c=await b.newContext(P.ctx());const p=await c.newPage();
 const errs=[];p.on('pageerror',e=>errs.push(String(e)));p.on('console',m=>{if(m.type()==='error')errs.push(m.text())});
 await p.goto(url);
 await p.waitForFunction(()=>!document.getElementById('status')||getComputedStyle(document.getElementById('status')).visibility==='hidden',null,{timeout:300000});
 console.log('loaded',(Date.now()-t0)/1000,'s');
 await p.waitForTimeout(5000);
 for(const s of steps){
  const [k,...a]=s;
  if(k==='tap')await p.touchscreen.tap(a[0],a[1]);
  else if(k==='click')await p.mouse.click(a[0],a[1]);
  else if(k==='wait')await p.waitForTimeout(a[0]);
  else if(k==='size')await p.setViewportSize({width:a[0],height:a[1]});
  else if(k==='eval')await p.evaluate(a[0]);
  else if(k==='key')await p.keyboard.press(a[0]);
  else if(k==='shot'){await p.waitForTimeout(2500);await p.screenshot({timeout:300000,path:`${out}/${prof}_${a[0]}.png`});console.log('shot',a[0],(Date.now()-t0)/1000)}
 }
 const vv=await p.evaluate(()=>({iw:innerWidth,ih:innerHeight,canvas:(()=>{const c=document.querySelector('canvas');const r=c.getBoundingClientRect();return [r.x,r.y,r.width,r.height,c.style.transform]})()}));
 console.log('layout',JSON.stringify(vv));
 console.log('errors',errs.length,errs.slice(0,5).join(' | '));
 await b.close();})().catch(e=>{console.error(e);process.exit(1)});
