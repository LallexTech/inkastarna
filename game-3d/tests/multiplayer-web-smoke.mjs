import fs from "node:fs";
import path from "node:path";
import http from "node:http";
import { createHmac, randomInt } from "node:crypto";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";
import { chromium } from "@playwright/test";

// Run against a local Wrangler instance with the same test secret.
const secret=process.env.FIGHT_TEST_SECRET;
if(!secret)throw new Error("Set FIGHT_TEST_SECRET for the local Worker.");
const worker=process.env.FIGHT_TEST_WORKER_URL||"ws://127.0.0.1:8787";
const alphabet="ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const room=Array.from({length:6},()=>alphabet[randomInt(alphabet.length)]).join("");
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),"../../public/fight-club");
const types={".html":"text/html",".js":"text/javascript",".wasm":"application/wasm",".pck":"application/octet-stream",".png":"image/png"};
const server=http.createServer((req,res)=>{
  const url=new URL(req.url,"http://localhost:3100");
  if(url.pathname==="/api/team"){res.writeHead(200,{"Content-Type":"application/json"}).end('{"players":[]}');return;}
  if(url.pathname==="/api/game-ticket"&&req.method==="POST"){
    const user=/fight_test_user=(alice|bob)/.exec(req.headers.cookie||"")?.[1];
    if(!user){res.writeHead(401).end();return;}
    let body="";
    req.on("data",chunk=>body+=chunk);
    req.on("end",()=>{
      const {roomId}=JSON.parse(body);
      const payload=Buffer.from(JSON.stringify({roomId,playerId:user,characterId:user,name:user,
        team:"inkastarna",game:"fight-club",gameProfile:{speed:3,acceleration:3,size:3,tackling:3,abilityId:null},
        exp:Math.floor(Date.now()/1000)+45})).toString("base64url");
      const ticket=payload+"."+createHmac("sha256",secret).update(payload).digest("base64url");
      res.writeHead(200,{"Content-Type":"application/json"}).end(JSON.stringify({ticket,
        socketUrl:worker+"/fight-club/room/"+roomId+"/ws"}));
    });
    return;
  }
  const file=path.basename(url.pathname);
  if(!/^[a-zA-Z0-9._-]+$/.test(file)||!fs.existsSync(path.join(root,file))){res.writeHead(404).end();return;}
  res.writeHead(200,{"Content-Type":types[path.extname(file)]||"application/octet-stream"});
  fs.createReadStream(path.join(root,file)).pipe(res);
});
await new Promise((resolve,reject)=>server.listen(3100,"127.0.0.1",resolve).once("error",reject));
let browser;
try{
  browser=await chromium.launch({headless:true,args:["--enable-webgl","--use-angle=swiftshader","--enable-unsafe-swiftshader"]});
  const pages=[];
  for(const user of ["alice","bob"]){
    const context=await browser.newContext({viewport:{width:640,height:360}});
    await context.addCookies([{name:"fight_test_user",value:user,url:"http://localhost:3100"}]);
    const page=await context.newPage();
    const logs=[];
    page.on("pageerror",e=>logs.push(e.message));
    page.on("console",m=>{if(m.type()==="error"||/SCRIPT ERROR|Parse Error|ERROR:/.test(m.text()))logs.push(m.text());});
    page.on("response",r=>{if(r.url().includes("/api/game-ticket"))logs.push("ticket HTTP "+r.status());});
    page.on("requestfailed",r=>logs.push("request failed "+r.url()+": "+r.failure()?.errorText));
    await page.goto("http://localhost:3100/fight-club/index.html?room="+room+"&smoke=1");
    try {
      await page.waitForFunction(()=> (window.__inkastarnaSmoke?.online===true&&window.__inkastarnaSmoke?.tick>=0)||
        /misslyckades|stängdes|tillåts/.test(window.__inkastarnaSmoke?.networkStatus||""),{},{timeout:90000});
      const state=await page.evaluate(()=>window.__inkastarnaSmoke);
      if(!state.online)throw new Error(state.networkStatus);
    }
    catch(e){
      console.error(user,await page.evaluate(()=>window.__inkastarnaSmoke),logs.slice(-20));
      await page.screenshot({path:".local/fight-network-error.png"}).catch(()=>{});
      throw e;
    }
    pages.push(page);
    await page.keyboard.press("g");
  }
  const [a,b]=pages;
  const aSlot=await a.evaluate(()=>window.__inkastarnaSmoke.selected);
  const bSlot=await b.evaluate(()=>window.__inkastarnaSmoke.selected);
  assert.notEqual(aSlot,bSlot);
  const before=await b.evaluate(slot=>window.__inkastarnaSmoke.positions[slot],aSlot);
  await a.locator("canvas").click();
  await a.keyboard.down("w");
  try {
    await b.waitForFunction(({slot,prior})=>{
      const p=window.__inkastarnaSmoke?.positions[slot];
      return p&&Math.hypot(p[0]-prior[0],p[1]-prior[1])>.3;
    },{slot:aSlot,prior:before},{timeout:45000});
  } catch(error) {
    console.error("Movement states",await a.evaluate(()=>window.__inkastarnaSmoke),
      await b.evaluate(()=>window.__inkastarnaSmoke));
    throw error;
  } finally { await a.keyboard.up("w"); }
  console.log("Two Godot Web clients joined and synchronized through the local Worker.");
}finally{
  await browser?.close();
  await new Promise(resolve=>server.close(resolve));
}
