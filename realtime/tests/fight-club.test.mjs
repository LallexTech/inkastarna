import { test } from "node:test";
import assert from "node:assert/strict";
import { createMatch, hydrateMatch, joinMatch, leaveMatch, acceptInput, stepMatch, snapshot } from "../src/fight-club-simulation.js";

test("two players join opposite teams and only their own inputs move them", () => {
  const game=createMatch();
  assert.equal(joinMatch(game,{playerId:"a",name:"A"}),0);
  assert.equal(joinMatch(game,{playerId:"b",name:"B"}),5);
  assert.equal(joinMatch(game,{playerId:"a",name:"A"}),0);
  const before=game.players[0].x;
  assert.equal(acceptInput(game,"stranger",{type:"input",x:1,z:0}),false);
  assert.equal(acceptInput(game,"a",{type:"input",x:Infinity,z:0}),false);
  assert.equal(acceptInput(game,"a",{type:"input",x:900,z:0,score:[99,0]}),true);
  for(let i=0;i<5;i++)stepMatch(game);
  assert.ok(game.players[0].x>before);
  assert.deepEqual(game.score,[0,0]);
  assert.equal(snapshot(game,0).players[0].name,"A");
  leaveMatch(game,"a");
  assert.equal(snapshot(game,5).players[0].human,false);
});

test("goals lead to a duel, combat and a timed exclusion, then restart", () => {
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"A"});
  joinMatch(game,{playerId:"b",name:"B"});
  game.players[5].x=12;
  Object.assign(game.ball,{x:13.2,z:0,vx:12,vz:0,last:0});
  stepMatch(game);
  assert.equal(game.phase,1);
  assert.deepEqual(game.score,[1,0]);
  for(let i=0;i<46;i++)stepMatch(game);
  assert.equal(game.phase,2);
  const a=game.players[game.scorer],b=game.players[game.challenger];
  assert.equal(a.owner,"a");assert.equal(b.owner,"b");
  Object.assign(a,{x:-.6,z:0,fx:1,fz:0,cooldown:0,stun:0});
  Object.assign(b,{x:.6,z:0,fx:-1,fz:0,hp:1});
  acceptInput(game,"a",{type:"input",x:0,z:0,heavy:true});
  stepMatch(game);
  assert.equal(game.phase,3);
  assert.ok(b.penalty>29);
  for(let i=0;i<44;i++)stepMatch(game);
  assert.equal(game.phase,0);
  assert.ok(b.penalty>0);
});

test("dodge prevents a hit and switching never takes a human slot", () => {
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"A"});
  joinMatch(game,{playerId:"b",name:"B"});
  Object.assign(game,{phase:2,phaseTime:10,scorer:0,challenger:5});
  Object.assign(game.players[0],{x:-.6,z:0,fx:1,fz:0,cooldown:0});
  Object.assign(game.players[5],{x:.6,z:0,dodge:.2});
  acceptInput(game,"a",{type:"input",x:0,z:0,heavy:true});
  stepMatch(game);
  assert.equal(game.players[5].hp,100);
  Object.assign(game,{phase:0,scorer:-1,challenger:-1});
  acceptInput(game,"a",{type:"input",x:0,z:0,switch:true});
  stepMatch(game);
  assert.equal(game.players.filter(p=>p.owner==="a").length,1);
  assert.equal(game.players.filter(p=>p.owner==="b").length,1);
});

test("stored matches from an older version can resume",()=>{
  const game=createMatch();
  for(const p of game.players){delete p.profile;delete p.model;}
  assert.doesNotThrow(()=>stepMatch(hydrateMatch(game)));
  assert.equal(game.players[0].model,"tony");
});

test("a button press is consumed once",()=>{
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"A"});
  joinMatch(game,{playerId:"b",name:"B"});
  Object.assign(game,{phase:2,phaseTime:10,scorer:0,challenger:5});
  Object.assign(game.players[0],{x:-.6,z:0,fx:1,fz:0});
  Object.assign(game.players[5],{x:.6,z:0});
  acceptInput(game,"a",{type:"input",x:0,z:0,heavy:true});
  stepMatch(game);
  const health=game.players[5].hp;
  for(let i=0;i<30;i++)stepMatch(game);
  assert.equal(game.players[5].hp,health);
  assert.equal(game.players[0].combo,0);
});

test("all ten positions accept players and an eleventh is refused", () => {
  const game=createMatch();
  for(let i=0;i<10;i++)assert.notEqual(joinMatch(game,{playerId:"p"+i,name:"P"+i}),-1);
  assert.equal(new Set(game.players.map(p=>p.owner)).size,10);
  assert.equal(joinMatch(game,{playerId:"extra",name:"Extra"}),-1);
  leaveMatch(game,"p4");
  assert.notEqual(joinMatch(game,{playerId:"replacement",name:"Replacement"}),-1);
});

test("players cannot overlap or cross each other, including fast movement", async () => {
  const {resolvePlayerContacts,playerRadius}=await import("../src/fight-club-simulation.js");
  const game=createMatch();
  for(const p of game.players)if(p.slot!==0&&p.slot!==5)p.penalty=10;
  const a=game.players[0],b=game.players[5],r=playerRadius(a)+playerRadius(b);
  Object.assign(a,{x:1,z:0});Object.assign(b,{x:-1,z:0});
  const old=game.players.map(p=>({x:p.x,z:p.z}));
  old[0]={x:-1,z:0};old[5]={x:1,z:0};
  resolvePlayerContacts(game,old);
  assert.ok(a.x<b.x,"fast movement cannot swap sides");
  assert.ok(Math.hypot(a.x-b.x,a.z-b.z)>=r-.001);
  Object.assign(a,{x:.1,z:0});Object.assign(b,{x:-.1,z:0});
  resolvePlayerContacts(game,old);
  assert.ok(a.x<b.x,"crossing is caught even when final bodies overlap");
  Object.assign(a,{x:-12.7,z:0});Object.assign(b,{x:-12.6,z:0});
  resolvePlayerContacts(game);
  assert.ok(a.x>=-12.7&&b.x>=-12.7);
  assert.ok(Math.hypot(a.x-b.x,a.z-b.z)>=r-.001,"wall does not trap players");
});

test("match hits stagger, accumulate and knock down before recovery", () => {
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"A"});joinMatch(game,{playerId:"b",name:"B"});
  for(const p of game.players)if(p.slot!==0&&p.slot!==5)p.penalty=100;
  const a=game.players[0],b=game.players[5];
  game.ball.x=9;game.ball.z=6;
  function hit(){
    Object.assign(a,{x:-.65,z:0,fx:1,fz:0,cooldown:0,stun:0});
    Object.assign(b,{x:.65,z:0,stun:0,impactX:0,impactZ:0});
    acceptInput(game,"a",{type:"input",x:0,z:0,heavy:true});
    stepMatch(game);
  }
  hit();
  assert.ok(b.stun>0&&b.impactX>0&&b.balance<100);
  assert.equal(b.downTime,0);
  hit();
  assert.ok(b.downTime>1&&b.clip==="fall");
  for(let i=0;i<30;i++)stepMatch(game);
  assert.equal(b.downTime,0);
  assert.ok(b.balance>=65);
});

test("new rounds retain joined players and their profiles",()=>{
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"Tony",gameProfile:{speed:5,size:4}});
  Object.assign(game,{phase:4,phaseTime:.01});
  stepMatch(game);
  const player=game.players.find(p=>p.owner==="a");
  assert.equal(player.model,"tony");assert.equal(player.profile.speed,5);assert.equal(player.profile.size,4);
});
