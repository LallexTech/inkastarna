import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../../public/fight-club');
const output=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../screenshots');
for(const name of ['index.html','index.js','index.wasm','index.pck']){
 if(!fs.existsSync(path.join(root,name)))throw new Error('Missing Godot Web export: '+name);
}
const types={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.pck':'application/octet-stream','.png':'image/png','.json':'application/json','.svg':'image/svg+xml'};
const server=http.createServer((req,res)=>{
 const url=new URL(req.url,'http://localhost');const name=url.pathname==='/'?'index.html':url.pathname.slice(1);
 if(!/^[a-zA-Z0-9._-]+$/.test(name)){res.writeHead(404).end();return;}
 const file=path.join(root,name);
 if(!fs.existsSync(file)){res.writeHead(404).end();return;}
 res.writeHead(200,{'Content-Type':types[path.extname(file)]??'application/octet-stream'});
 fs.createReadStream(file).pipe(res);
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let browser;
try {
 browser=await chromium.launch({headless:true,args:['--enable-webgl','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 const page=await browser.newPage({viewport:{width:1280,height:720}});
 const errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',m=>{if(m.type()==='error'&&/SCRIPT ERROR|Parse Error|WebGL context lost/.test(m.text()))errors.push(m.text());});
 await page.goto('http://127.0.0.1:'+server.address().port+'/?smoke=1');
 await page.waitForFunction(()=>window.__inkastarnaSmoke?.players===10,{},{timeout:90000});
 const before=await page.evaluate(()=>window.__inkastarnaSmoke);
 assert.equal(before.phase,0);
 assert.equal(before.players,10);
 await page.locator('canvas').click({position:{x:640,y:360}});
 await page.keyboard.press('j');
 await page.waitForFunction(()=>['punch','hook'].includes(window.__inkastarnaSmoke?.animation),{},{timeout:10000});
 await page.keyboard.press('t');
 await page.waitForFunction(()=>window.__inkastarnaSmoke?.target>=0,{},{timeout:10000});
 await page.keyboard.press('t');
 await page.waitForFunction(()=>window.__inkastarnaSmoke?.target===-1,{},{timeout:10000});
 await page.keyboard.press('h');
 await page.waitForFunction(()=>window.__inkastarnaSmoke?.jumpHeight>0,{},{timeout:10000});
 await page.keyboard.down('l');
 await page.waitForFunction(()=>window.__inkastarnaSmoke?.guardEnergy<95,{},{timeout:10000});
 await page.keyboard.up('l');
 fs.mkdirSync(output,{recursive:true});
 // Capture the front view before the other players approach the camera.
 await page.mouse.move(640,360);
 await page.mouse.down({button:'right'});
 await page.mouse.move(1160,360,{steps:16});
 await page.mouse.up({button:'right'});
 await page.waitForTimeout(500);
 await page.screenshot({path:path.join(output,'fighter-front.png')});
 await page.mouse.down({button:'right'});
 await page.mouse.move(640,360,{steps:16});
 await page.mouse.up({button:'right'});
 await page.locator('canvas').click({position:{x:640,y:360}});
 await page.keyboard.down('d');
 await page.waitForFunction(prior=>{
   const now=window.__inkastarnaSmoke;
   return now&&Math.hypot(now.x-prior.x,now.z-prior.z)>.5;
 },before,{timeout:30000});
 await page.keyboard.up('d');
 await page.waitForTimeout(150);
 const after=await page.evaluate(()=>window.__inkastarnaSmoke);
 assert.ok(Math.hypot(after.x-before.x,after.z-before.z)>0.15,'Keyboard movement did not move the selected player: '+JSON.stringify({before,after,errors}));
 assert.ok(after.clock<before.clock,'Match clock did not advance');
 assert.deepEqual(errors,[]);
 await page.waitForFunction(()=>window.__inkastarnaSmoke?.clock<176,{},{timeout:30000});
 await page.screenshot({path:path.join(output,'desktop-match.png')});
 await page.keyboard.press('v');
 await page.waitForFunction(()=>window.__inkastarnaSmoke?.camera==='BROADCAST',{},{timeout:10000});
 await page.close();
 const mobile=await browser.newPage({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 await mobile.goto('http://127.0.0.1:'+server.address().port+'/?smoke=1');
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.players===10,{},{timeout:90000});
 const canvas=await mobile.locator('canvas').boundingBox();
 const viewport=await mobile.evaluate(()=>window.__inkastarnaSmoke.viewport);
 const canvasScale=Math.min(canvas.width/viewport[0],canvas.height/viewport[1]);
 const canvasPoint=p=>({x:canvas.x+(canvas.width-viewport[0]*canvasScale)/2+p.x*canvasScale,
   y:canvas.y+(canvas.height-viewport[1]*canvasScale)/2+p.y*canvasScale});
 const buttonPoint=async id=>canvasPoint(await mobile.evaluate(id=>window.__inkastarnaSmoke.buttons.find(b=>b.id===id),id));
 await mobile.waitForTimeout(700);
 const intentPoint=async kind=>{
   await mobile.waitForFunction(k=>window.__inkastarnaSmoke?.intentPoints.some(p=>p.kind===k),kind,{timeout:30000});
   const point=await mobile.evaluate(k=>window.__inkastarnaSmoke.intentPoints.find(p=>p.kind===k),kind);
   return canvasPoint(point);
 };
 let own=await intentPoint('self_upper');
 await mobile.touchscreen.tap(own.x,own.y);
 try { await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.lastIntent==='self_upper'&&window.__inkastarnaSmoke?.animation==='headbutt',{},{timeout:15000}); }
 catch(error){console.error('Upper touch state',await mobile.evaluate(()=>window.__inkastarnaSmoke));throw error;}
 own=await intentPoint('self_leg');
 await mobile.touchscreen.tap(own.x,own.y);
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.lastIntent==='self_leg',{},{timeout:15000});
 const cdp=await mobile.context().newCDPSession(mobile);
 own=await intentPoint('self_upper');
 await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{...own,id:1}]});
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.grabHeld===true,{},{timeout:15000});
 await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
 const shield=await buttonPoint('guard');
 await mobile.touchscreen.tap(shield.x,shield.y);
 try { await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.lastButton==='guard'&&window.__inkastarnaSmoke?.guardTapTime>0,{},{timeout:15000}); }
 catch(error){console.error('Shield state',await mobile.evaluate(()=>window.__inkastarnaSmoke));throw error;}
 const screenPoint=async()=>{
   await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.intentPoints.some(p=>p.kind==='rival'&&p.x>240&&p.x<940&&p.y>135&&p.y<480),{},{timeout:30000});
   const points=await mobile.evaluate(()=>window.__inkastarnaSmoke.intentPoints);
   const p=points.find(p=>p.kind==='rival'&&p.x>240&&p.x<940&&p.y>135&&p.y<480);
   return canvasPoint(p);
 };
 for(let attempt=0;attempt<5;attempt++){
   const point=await screenPoint();
   await mobile.touchscreen.tap(point.x,point.y);
   try {await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.lastIntent==='rival'&&window.__inkastarnaSmoke?.target>=0,{},{timeout:1500});break;}
   catch(error){if(attempt===4)throw error;}
 }
 // Rivals move while the touch is held. Reacquire their screen position if
 // another character passed under the finger before touchStart arrived.
 let heldRival=false;
 for(let attempt=0;attempt<5&&!heldRival;attempt++){
   const point=await screenPoint();
   await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{...point,id:1}]});
   try {
     await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.lastGesture==='hold'&&window.__inkastarnaSmoke?.lastIntent==='rival',{},{timeout:2500});
     heldRival=true;
   } catch(error){if(attempt===4)throw error;}
   finally {await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});}
 }
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.clock<176,{},{timeout:30000});
 if(!await mobile.evaluate(()=>window.__inkastarnaSmoke.buttons.some(b=>b.id==='switch'))){
   await mobile.reload();
   await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.players===10,{},{timeout:90000});
 }
 const mobileBefore=await mobile.evaluate(()=>window.__inkastarnaSmoke.selected);
 const switchButton=await buttonPoint('switch');
 await mobile.touchscreen.tap(switchButton.x,switchButton.y);
 await mobile.waitForFunction(previous=>window.__inkastarnaSmoke?.selected!==previous,mobileBefore,{timeout:10000});
 await mobile.screenshot({path:path.join(output,'mobile-match.png')});
 console.log('Godot Web smoke passed; desktop and mobile-layout screenshots saved to '+output);
} finally {await browser?.close();await new Promise(resolve=>server.close(resolve));}
