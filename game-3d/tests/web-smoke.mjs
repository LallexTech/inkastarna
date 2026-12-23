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
 const mobile=await browser.newPage({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 await mobile.goto('http://127.0.0.1:'+server.address().port+'/?smoke=1');
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.players===10,{},{timeout:90000});
 const canvas=await mobile.locator('canvas').boundingBox();
 const screenPoint=async()=>{
   await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.touchPoints.some(p=>p.x>240&&p.x<940&&p.y>135&&p.y<480),{},{timeout:30000});
   const points=await mobile.evaluate(()=>window.__inkastarnaSmoke.touchPoints);
   const p=points.find(p=>p.x>240&&p.x<940&&p.y>135&&p.y<480);
   return {x:canvas.x+p.x/1280*canvas.width,y:canvas.y+p.y/720*canvas.height};
 };
 let point=await screenPoint();
 await mobile.touchscreen.tap(point.x,point.y);
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.lastGesture==='tap'&&window.__inkastarnaSmoke?.target>=0,{},{timeout:15000});
 point=await screenPoint();
 const cdp=await mobile.context().newCDPSession(mobile);
 await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{...point,id:1}]});
 await mobile.waitForTimeout(800);
 await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.lastGesture==='hold',{},{timeout:15000});
 await mobile.waitForFunction(()=>window.__inkastarnaSmoke?.clock<176,{},{timeout:30000});
 const mobileBefore=await mobile.evaluate(()=>window.__inkastarnaSmoke.selected);
 // The 1280x720 game canvas scales to 693.3x390 in this landscape viewport.
 await mobile.touchscreen.tap(625,348);
 await mobile.waitForFunction(previous=>window.__inkastarnaSmoke?.selected!==previous,mobileBefore,{timeout:10000});
 await mobile.screenshot({path:path.join(output,'mobile-match.png')});
 console.log('Godot Web smoke passed; desktop and mobile-layout screenshots saved to '+output);
} finally {await browser?.close();await new Promise(resolve=>server.close(resolve));}
