import { test } from "node:test";
import assert from "node:assert/strict";
import { createHmac, randomInt } from "node:crypto";
import { setTimeout as sleep } from "node:timers/promises";
import WebSocket from "ws";

const worker=process.env.FIGHT_TEST_WORKER_URL;
const secret=process.env.FIGHT_TEST_SECRET;
const origin=process.env.FIGHT_TEST_ORIGIN || "http://localhost:3000";
test("Worker synchronizes two authenticated 3D clients", {skip:!worker||!secret}, async()=>{
  const alphabet="ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const room=Array.from({length:6},()=>alphabet[randomInt(alphabet.length)]).join("");
  function ticket(id,game="fight-club") {
    const data=Buffer.from(JSON.stringify({roomId:room,playerId:id,characterId:id,name:id,
      team:"inkastarna",game,gameProfile:{speed:3,acceleration:3,size:3,tackling:3,abilityId:null},
      exp:Math.floor(Date.now()/1000)+45})).toString("base64url");
    return data+"."+createHmac("sha256",secret).update(data).digest("base64url");
  }
  const url=worker.replace(/\/$/,"")+"/fight-club/room/"+room+"/ws";
  const sockets=[];
  function connect(id) {
    const s=new WebSocket(url,["inkastarna.fight.v1","fight-ticket."+ticket(id)],{origin});
    sockets.push(s);
    const client={socket:s,state:null};
    s.on("message",m=>{client.state=JSON.parse(m.toString());});
    s.on("error",()=>{});
    return client;
  }
  async function until(fn) {
    for(let i=0;i<100;i++){if(fn())return;await sleep(100);}
    throw new Error("Worker state did not arrive");
  }
  try{
    const a=connect("alice");
    await until(()=>a.state);
    const b=connect("bob");
    await until(()=>b.state&&a.state.players.filter(p=>p.human).length===2);
    assert.notEqual(a.state.slot,b.state.slot);
    const initial=b.state.players[a.state.slot].x;
    for(let i=0;i<8;i++){a.socket.send(JSON.stringify({type:"input",x:1,z:0}));await sleep(60);}
    await until(()=>b.state.players[a.state.slot].x>initial+.2);
    const oldSlot=a.state.slot;
    a.socket.close();
    await until(()=>!b.state.players[oldSlot].human);
    const again=connect("alice");
    await until(()=>again.state);
    assert.equal(again.state.players[again.state.slot].name,"alice");
    const invalid=new WebSocket(url,["inkastarna.fight.v1","fight-ticket."+ticket("eve","other")],{origin});
    const rejected=await new Promise(resolve=>{invalid.on("unexpected-response",(_r,response)=>{response.resume();invalid.terminate();resolve(response.statusCode);});invalid.on("error",()=>{});});
    assert.equal(rejected,401);
  }finally{for(const socket of sockets)socket.terminate();}
});
