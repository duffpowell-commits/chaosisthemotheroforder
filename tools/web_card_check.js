// Browser check for the Signal Box brief (Nov 30, 2026; iPhone 11 Safari: Go didn't close it on build 62).
// Emulated iPhone 11 landscape (800x364, touch): Fight now; tap Go once; Goal, then Go three times fast;
// Goal, turn portrait and back, tap Go. Screenshots go to <outdir> (look at them: nothing is asserted here;
// tools/card_touch_check.gd is the CI check). Emulation only, not a real iPhone.
// Serve a web export (python3 -m http.server in build/web), then:
//   node tools/web_card_check.js webkit|chromium http://localhost:8000/ /tmp/cards
// WebKit: PLAYWRIGHT_BROWSERS_PATH=<dir> npx playwright@1.63.0 install --with-deps webkit (the sandbox only has Chromium).
// Taps use fixed CSS points for this viewport (Fight now 157,221; Go 526,256; Goal 690,15).
const pw=require('playwright');const fs=require('fs');
const [,,which,url,out]=process.argv;fs.mkdirSync(out,{recursive:true});
const L={width:800,height:364},P={width:414,height:715};
(async()=>{
 const b=await pw[which].launch(which==='chromium'?{args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']}:{});
 const d=pw.devices['iPhone 11 landscape'];
 const c=await b.newContext(which==='chromium'?{viewport:d.viewport,deviceScaleFactor:2,isMobile:true,hasTouch:true,userAgent:d.userAgent}:d);
 const p=await c.newPage();
 await p.goto(url);
 await p.waitForFunction(()=>!document.getElementById('status')||getComputedStyle(document.getElementById('status')).visibility==='hidden',null,{timeout:300000});
 await p.waitForTimeout(6000);
 let n=0;const shot=async t=>{await p.waitForTimeout(3000);await p.screenshot({timeout:300000,path:`${out}/${++n}_${t}.png`});console.log('shot',t)};
 const GO=[526,256],GOAL=[690,15];
 await p.touchscreen.tap(157,221); await p.waitForTimeout(45000);
 await shot('brief');
 await p.touchscreen.tap(...GO); await shot('A_single_tap_go');
 await p.touchscreen.tap(...GOAL); await shot('B_goal_reopens');
 for(let i=0;i<3;i++){await p.touchscreen.tap(...GO);await p.waitForTimeout(60);}
 await shot('B_triple_tap_go');
 await p.touchscreen.tap(...GOAL); await p.waitForTimeout(3000);
 await p.setViewportSize(P); await shot('C_portrait_with_brief');
 await p.setViewportSize(L); await p.waitForTimeout(3000);
 await p.touchscreen.tap(...GO); await shot('C_back_landscape_tap_go');
 await b.close();})().catch(e=>{console.error(e);process.exit(1)});
