import { test } from "node:test";
import assert from "node:assert/strict";
import { createMatch, hydrateMatch, joinMatch, leaveMatch, acceptInput, stepMatch, snapshot } from "../src/fight-club-simulation.js";

test("sprint slide trips a rival once and respects a front guard", () => {
  for (const guarded of [false,true]) {
    const game=createMatch();
    joinMatch(game,{playerId:"a",name:"A"});
    joinMatch(game,{playerId:"b",name:"B"});
    const a=game.players[0], b=game.players[5];
    Object.assign(a,{x:-.7,z:0,fx:1,fz:0,vx:4.4});
    Object.assign(b,{x:.7,z:0,fx:-1,fz:0});
    acceptInput(game,"b",{type:"input",x:0,z:0,guard:guarded});
    acceptInput(game,"a",{type:"input",x:1,z:0,sprint:true,heavy:true});
    for(let i=0;i<4;i++)stepMatch(game);
    assert.ok(a.slideTime>0);
    assert.ok(b.hp<100);
    assert.equal(b.downTime>0,!guarded);
    const hits=b.hitSeq;
    for(let i=0;i<3;i++)stepMatch(game);
    assert.equal(b.hitSeq,hits);
  }
});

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

test("match hits reduce health, stagger and knock down at zero before recovery", () => {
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
  assert.ok(b.hp<100&&b.hp>0);
  hit();
  assert.equal(b.downTime,0);
  hit();hit();
  assert.ok(b.hp===0&&b.downTime>=5.35&&b.clip==="fall");
  for(let i=0;i<110;i++)stepMatch(game);
  assert.equal(b.downTime,0);
  assert.equal(b.hp,100);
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

function combatPair() {
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"A"});joinMatch(game,{playerId:"b",name:"B"});
  for(const p of game.players)if(p.slot!==0&&p.slot!==5)p.penalty=100;
  const a=game.players[0],b=game.players[5];
  Object.assign(a,{x:-.65,z:0,fx:1,fz:0});
  Object.assign(b,{x:.65,z:0,fx:-1,fz:0});
  game.ball.x=9;game.ball.z=6;
  return {game,a,b};
}
const send=(game,id,input)=>acceptInput(game,id,{type:"input",x:0,z:0,...input});

test("guard absorbs front hits, drains, breaks and recovers after release",()=>{
  const {game,a,b}=combatPair();
  for(let i=0;i<5;i++){send(game,"b",{guard:true});stepMatch(game);}
  send(game,"a",{heavy:true});stepMatch(game);
  assert.ok(b.hp>90&&b.hp<100&&b.guardEnergy<80);
  for(let i=0;i<85;i++){send(game,"b",{guard:true});stepMatch(game);}
  assert.equal(b.guard,false);assert.ok(b.guardLock>0);
  for(let i=0;i<100;i++){send(game,"b",{});stepMatch(game);}
  assert.ok(b.guardEnergy>90&&b.guardLock===0);
});

test("target lock faces and attacks the selected rival, and rejects teammates",()=>{
  const {game,a,b}=combatPair();
  const other=game.players[6];
  Object.assign(other,{penalty:0,x:-.65,z:1.3,fx:0,fz:-1});
  send(game,"a",{targetSlot:6,heavy:true});stepMatch(game);
  assert.equal(a.lockSlot,6);assert.ok(a.fz>.9);
  assert.equal(b.hp,100);assert.ok(other.hp<100);
  send(game,"a",{targetSlot:1});stepMatch(game);
  assert.equal(a.lockSlot,-1);
});

test("jump kicks have an airborne attack and land",()=>{
  const {game,a,b}=combatPair();
  send(game,"a",{jump:true,targetSlot:5});stepMatch(game);
  for(let i=0;i<4;i++)stepMatch(game);
  assert.ok(a.jumpHeight>.22);
  send(game,"a",{heavy:true,targetSlot:5});stepMatch(game);
  assert.equal(a.clip,"jumpkick");assert.ok(b.hp<75);
  assert.ok(b.downTime>0&&b.jumpHeight>0,"An unblocked flying kick launches the rival");
  for(let i=0;i<16;i++)stepMatch(game);
  assert.equal(a.jumpHeight,0);
});

test("a close grab holds both players, throws and preserves remaining health on recovery",()=>{
  const {game,a,b}=combatPair();
  send(game,"a",{grab:true,targetSlot:5});stepMatch(game);
  assert.equal(a.grabPrepareTarget,5);assert.ok(a.grabPrepareTime>0&&a.grabPrepareTime<=.4);
  for(let i=0;i<9;i++)stepMatch(game);
  assert.equal(a.grappleTarget,5);assert.equal(b.grappleBy,0);
  assert.equal(b.clip,"slammed");assert.equal(a.clip,"slam");
  const x=b.x;
  for(let i=0;i<25;i++){send(game,"b",{x:1,heavy:true});stepMatch(game);}
  assert.ok(b.downTime>5.1&&b.hp===70&&b.clip==="fall");
  assert.equal(b.grappleBy,-1);assert.ok(b.x>=x-.1);
  for(let i=0;i<110;i++){send(game,"b",{});stepMatch(game);}
  assert.equal(b.downTime,0);assert.equal(b.hp,70);
});

test("successive grabs alternate throws and publish their animation progress",()=>{
  const {game,a,b}=combatPair();
  send(game,"a",{grab:true,targetSlot:5});stepMatch(game);
  for(let i=0;i<33;i++)stepMatch(game);
  assert.equal(b.thrownFall,true);
  for(let i=0;i<110;i++)stepMatch(game);
  Object.assign(a,{x:-.65,z:0,fx:1,fz:0,cooldown:0});
  Object.assign(b,{x:.65,z:0,fx:-1,fz:0});
  send(game,"a",{grab:true,targetSlot:5});stepMatch(game);
  for(let i=0;i<10;i++)stepMatch(game);
  assert.equal(a.clip,"nelson");assert.equal(b.clip,"nelsoned");
  const rival=snapshot(game,0).players[5];
  assert.equal(rival.grappleVariant,"nelson");assert.ok(rival.grappleProgress>0);
  for(let i=0;i<24;i++)stepMatch(game);
  assert.ok(b.downTime>5.1&&b.thrownFall);
});

test("a shield tap blocks a grab during the 400ms warning",()=>{
  const {game,a,b}=combatPair();
  send(game,"a",{grab:true,targetSlot:5});stepMatch(game);
  for(let i=0;i<5;i++)stepMatch(game);
  send(game,"b",{guard:true});stepMatch(game);
  for(let i=0;i<4;i++){send(game,"b",{guard:true});stepMatch(game);}
  assert.equal(b.grappleBy,-1);assert.equal(b.hp,100);
  assert.ok(b.guardEnergy<78&&a.stun>0);
});

test("air toss and trip use distinct paired clips and knockdowns",()=>{
  for(const [count,variant,victim] of [[2,"toss","tossed"],[3,"trip","tripped"]]){
    const {game,a,b}=combatPair();a.grappleCount=count;
    send(game,"a",{grab:true,targetSlot:5});stepMatch(game);
    for(let i=0;i<10;i++)stepMatch(game);
    assert.equal(a.clip,variant);assert.equal(b.clip,victim);
    assert.equal(snapshot(game,0).players[5].grappleVariant,variant);
    for(let i=0;i<35&&b.downTime===0;i++)stepMatch(game);
    assert.ok(b.thrownFall&&b.downTime>5.3);
  }
});

test("air toss carries the opponent through a shared throw trajectory",()=>{
  const {game,a,b}=combatPair();a.grappleCount=2;
  send(game,"a",{grab:true,targetSlot:5});stepMatch(game);
  for(let i=0;i<9;i++)stepMatch(game);
  assert.equal(a.grappleVariant,"toss");
  const start=b.x;
  for(let i=0;i<13;i++)stepMatch(game);
  assert.equal(b.grappleBy,a.slot);assert.ok(b.x>start+.4);
  const progress=snapshot(game,0).players[5].grappleProgress;
  assert.ok(progress>.4&&progress<.8);
  for(let i=0;i<20&&b.downTime===0;i++)stepMatch(game);
  assert.ok(b.downTime>5.3&&b.x>start+1.8);
});

test("touch actions select the intended strike, shot and teammate",()=>{
  const {game,a,b}=combatPair();
  send(game,"a",{headbutt:true,targetSlot:5});stepMatch(game);
  assert.equal(a.clip,"headbutt");assert.ok(b.hp<100);
  a.cooldown=0;send(game,"a",{headbutt:true,targetSlot:5});stepMatch(game);
  assert.equal(a.clip,"headbutt_turn");
  a.cooldown=0;game.ball.x=a.x+.5;game.ball.z=a.z;
  send(game,"a",{touchLeg:true});stepMatch(game);
  assert.equal(game.ball.last,0);assert.ok(Math.hypot(game.ball.vx,game.ball.vz)>10);
  a.cooldown=0;const teammate=game.players[2];
  Object.assign(teammate,{penalty:0,x:a.x,z:a.z+5});
  game.ball.x=a.x;game.ball.z=a.z;
  send(game,"a",{pass:true,passSlot:2});stepMatch(game);
  assert.ok(game.ball.vz>10&&Math.abs(game.ball.vx)<1);
});

test("a high jump clears another player while ground contacts still apply",async()=>{
  const {resolvePlayerContacts}=await import("../src/fight-club-simulation.js");
  const {game,a,b}=combatPair();
  send(game,"a",{jump:true});stepMatch(game);
  for(let i=0;i<8;i++)stepMatch(game);
  assert.ok(a.jumpHeight>1.55);
  Object.assign(a,{x:0,z:0});Object.assign(b,{x:0,z:0});
  resolvePlayerContacts(game);
  assert.equal(a.x,b.x);assert.equal(a.z,b.z);
  a.jumpHeight=0;resolvePlayerContacts(game);
  assert.ok(Math.hypot(a.x-b.x,a.z-b.z)>0);
});
test("only a moving kick slides, and a second slide works after recovery",()=>{
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"A"});
  const a=game.players[0];
  Object.assign(a,{x:0,z:0,fx:1,fz:0});
  Object.assign(game.ball,{x:8,z:5,last:-1});
  send(game,"a",{heavy:true});stepMatch(game);
  assert.equal(a.slideTime,0,"stationary kick stays a kick");
  for(let i=0;i<12;i++){send(game,"a",{x:1});stepMatch(game);}
  send(game,"a",{x:1,heavy:true});stepMatch(game);
  for(let i=0;i<6&&a.slideTime===0;i++){send(game,"a",{x:1});stepMatch(game);}
  assert.ok(a.slideTime>0);
  for(let i=0;i<40;i++){send(game,"a",{});stepMatch(game);}
  assert.equal(a.slideTime,0);
  for(let i=0;i<6;i++){send(game,"a",{x:1});stepMatch(game);}
  send(game,"a",{x:1,touchLeg:true});stepMatch(game);
  assert.ok(a.slideTime>0,"a second moving kick slides");
});

test("receiving and dribbling a ball never gives the player a jump",()=>{
  const game=createMatch();
  joinMatch(game,{playerId:"a",name:"A"});
  const a=game.players[0];
  Object.assign(a,{x:0,z:0,fx:1,fz:0});
  for(const p of game.players)if(p!==a)p.penalty=30;
  Object.assign(game.ball,{x:.7,z:0,vx:0,vz:0,last:-1});
  for(let i=0;i<12;i++){
    send(game,"a",{x:1,z:0});stepMatch(game);
    assert.equal(a.jumpHeight,0);
  }
  assert.equal(game.ball.last,a.slot);
});

test("a close kick steals possession, a front guard protects it, and a shot releases it",()=>{
  for(const guarded of [false,true]){
    const {game,a,b}=combatPair();
    Object.assign(game.ball,{x:0,z:0,vx:0,vz:0,last:b.slot,carrier:b.slot,claimLock:0});
    b.guard=guarded;b.guardTime=1;
    send(game,"b",{guard:guarded});
    send(game,"a",{heavy:true});stepMatch(game);
    assert.equal(game.ball.carrier,guarded?b.slot:a.slot);
    if(!guarded){
      assert.ok(game.ball.claimLock>0);
      a.cooldown=0;send(game,"a",{shoot:true});stepMatch(game);
      assert.equal(game.ball.carrier,-1);
    }
  }
});

test("a slide transfers possession and snapshots expose the carrier",()=>{
  const {game,a,b}=combatPair();
  Object.assign(game.ball,{x:0,z:0,vx:0,vz:0,last:b.slot,carrier:b.slot,claimLock:0});
  a.vx=4.4;send(game,"a",{x:1,heavy:true});stepMatch(game);
  stepMatch(game);
  assert.equal(game.ball.carrier,a.slot);
  assert.equal(snapshot(game,a.slot).ball.carrier,a.slot);
});

test("slides recover for half a second and require renewed running speed",()=>{
  const {game,a}=combatPair();
  Object.assign(game.ball,{x:9,z:6,carrier:-1});
  a.stamina=0;a.vx=4.4;
  send(game,"a",{x:1,heavy:true});stepMatch(game);
  assert.ok(a.slideTime>0);
  for(let i=0;i<20&&a.slideRecovery===0;i++)stepMatch(game);
  assert.ok(a.slideRecovery>.4);
  send(game,"a",{x:1,heavy:true});stepMatch(game);
  assert.equal(a.slideTime,0);
  for(let i=0;i<15;i++){send(game,"a",{x:1});stepMatch(game);}
  send(game,"a",{x:1,heavy:true});stepMatch(game);
  assert.ok(a.slideTime>0);
});

test("club abilities select their individual silhouettes",()=>{
  for(const [abilityId,model] of [["taljes-harigaste","knug"],["alltid-tvaa","martin"],["stekare","jens"],["lang-som-fan","jesper"]]){
    const game=createMatch();
    const slot=joinMatch(game,{playerId:"a",name:"Player",gameProfile:{abilityId}});
    assert.equal(game.players[slot].model,model);
    assert.equal(snapshot(game,slot).players[slot].model,model);
  }
});

test("legacy slide input alone cannot start a slide",()=>{
  const {game,a}=combatPair();
  a.vx=4.4;
  send(game,"a",{x:1,slide:true});stepMatch(game);
  assert.equal(a.slideTime,0);
});
