// Authoritative, fixed-step simulation for the 3D client. Coordinates are Godot X/Z.
const homes=[[-3,0],[-5,-4],[-7,3.8],[-9,-2],[-11.8,0]];
const models=["tony","joel","ahmet","alexander","teddy","knug","jesper","hampus","martin","roger"];
const neutral=()=>({speed:3,acceleration:3,size:3,tackling:3,abilityId:null});
function modelFor(identity) {
  const ability=identity.gameProfile?.abilityId;
  if(ability==="rom-och-cola")return "tony";
  if(ability==="kaggen")return "ahmet";
  if(ability==="frigolit")return "frigolito";
  if(ability==="taljes-harigaste")return "knug";
  if(ability==="alltid-tvaa")return "martin";
  if(ability==="stekare")return "jens";
  const aliases={storhetsvansinne:"henrik",allahbakar:"roger",muslimen:"hampus","lang-som-fan":"jesper"};
  if(aliases[ability])return aliases[ability];
  const name=String(identity.name).toLowerCase().trim().split(/\s+/)[0];
  return models.includes(name)||["chrille","henrik","jens"].includes(name)?name:name==="daniel"?"knug":name==="alex"?"alexander":null;
}
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const smooth=(a,b,v)=>{const t=clamp((v-a)/(b-a),0,1);return t*t*(3-2*t);};
const length=(x,z)=>Math.hypot(x,z);
const unit=(x,z)=>{const n=length(x,z);return n>0.0001?[x/n,z/n]:[0,0];};
const actions=["light","heavy","fightHeavy","headbutt","touchLeg","dodge","jump","grab","shoot","pass","special","switch"];
const MAX_LOCK_DISTANCE=12, DOWN_SECONDS=5.4;
// Torso widths match the character silhouettes in athlete.gd.
const widths={tony:1.12,joel:1,ahmet:1.42,alexander:.76,teddy:1.38,knug:1.40,martin:.76,jens:.96,chrille:1.16,jesper:.73,hampus:1.02,henrik:1.08,roger:1.25,frigolito:.76};
export function playerRadius(p) {
  return .37*(widths[p.model]??1)*(1+((p.profile?.size??3)-3)*.045);
}
const bounded=(p,duel)=>{
  p.x=clamp(p.x,duel?-4.6:-12.7,duel?4.6:12.7);
  p.z=clamp(p.z,duel?-3.3:-7.2,duel?3.3:7.2);
};
export function resolvePlayerContacts(game, previous=[]) {
  const duel=game.phase===2;
  if(game.phase!==0&&!duel)return;
  const active=game.players.filter(p=>p.penalty<=0&&(!duel||p.slot===game.scorer||p.slot===game.challenger));
  for(let pass=0;pass<3;pass++)for(let i=0;i<active.length;i++)for(let j=i+1;j<active.length;j++){
    const a=active[i],b=active[j],r=playerRadius(a)+playerRadius(b);
    if(a.grappleTarget===b.slot||b.grappleTarget===a.slot)continue;
    if(Math.abs((a.jumpHeight??0)-(b.jumpHeight??0))>1.55)continue;
    const dx=b.x-a.x,dz=b.z-a.z,d=length(dx,dz);let nx=0,nz=0,overlap=0;
    if(pass===0&&previous[a.slot]&&previous[b.slot]){
      // Find the first contact even if the final positions overlap.
      const ax=previous[b.slot].x-previous[a.slot].x,az=previous[b.slot].z-previous[a.slot].z;
      const vx=dx-ax,vz=dz-az,aa=vx*vx+vz*vz,bb=ax*vx+az*vz,cc=ax*ax+az*az-r*r;
      const disc=bb*bb-aa*cc;
      if(aa>.000001&&cc>=0&&bb<0&&disc>0){
        const t=(-bb-Math.sqrt(disc))/aa;
        if(t>=0&&t<=1){nx=(ax+vx*t)/r;nz=(az+vz*t)/r;overlap=Math.max(0,r-(dx*nx+dz*nz));}
      }
    }
    if(overlap<=0&&d<r){
      if(d>.00001){nx=dx/d;nz=dz/d;}else{nx=a.slot<b.slot?1:-1;}
      overlap=r-d;
    }
    if(overlap<=0)continue;
    a.x-=nx*overlap*.5;a.z-=nz*overlap*.5;
    b.x+=nx*overlap*.5;b.z+=nz*overlap*.5;
    bounded(a,duel);bounded(b,duel);
    // Transfer any correction blocked by a wall to the other player.
    let remaining=r-((b.x-a.x)*nx+(b.z-a.z)*nz);
    if(remaining>0){
      b.x+=nx*remaining;b.z+=nz*remaining;bounded(b,duel);
      remaining=r-((b.x-a.x)*nx+(b.z-a.z)*nz);
      if(remaining>0){a.x-=nx*remaining;a.z-=nz*remaining;bounded(a,duel);}
    }
  }
}

export function createMatch() {
  const players=Array.from({length:10},(_,slot)=>{
    const team=slot<5?0:1, role=slot%5, sign=team===0?1:-1;
    return {slot,team,role,homeX:homes[role][0]*sign,homeZ:homes[role][1],
      x:homes[role][0]*sign,z:homes[role][1],fx:sign,fz:0,vx:0,vz:0,
      owner:null,name:null,model:models[slot],profile:neutral(),hp:100,stamina:100,penalty:0,stun:0,cooldown:0,
      dodge:0,guardTime:0,guard:false,combo:0,comboTime:0,strikeCount:0,headbuttCount:0,boost:0,boostCooldown:0,
      clip:"idle",clipTime:0,input:null,inputAge:10,balance:100,balanceDelay:0,downTime:0,downDuration:0,impactX:0,impactZ:0,hitSeq:0,fallDir:-1,
      hpDelay:0,guardEnergy:100,guardDelay:0,guardLock:0,jumpHeight:0,jumpVelocity:0,airAttack:false,lockSlot:-1,
      slideTime:0,slideRecovery:0,slideX:0,slideZ:0,slideHit:false,slideBallHit:false,slideRequest:0,slideRequestX:0,slideRequestZ:0,
      grappleTime:0,grappleTarget:-1,grappleBy:-1,grappleX:0,grappleZ:0,grappleCount:0,grappleVariant:"slam",grappleDuration:0,
      grabPrepareTime:0,grabPrepareTarget:-1,thrownFall:false};
  });
  return {players,ball:{x:0,z:0,vx:0,vz:0,last:-1,carrier:-1,claimLock:0},score:[0,0],clock:180,
    phase:0,phaseTime:0,scorer:-1,challenger:-1,loser:-1,tick:0};
}
export function hydrateMatch(game) {
  game.ball.carrier??=-1;game.ball.claimLock??=0;
  for(const p of game.players){
    p.profile??=neutral();
    p.model??=models[p.slot];
    p.balance??=100;p.balanceDelay??=0;p.downTime??=0;p.downDuration??=0;
    p.impactX??=0;p.impactZ??=0;p.hitSeq??=0;p.fallDir??=-1;
    p.hpDelay??=0;p.guardEnergy??=100;p.guardDelay??=0;p.guardLock??=0;
    p.jumpHeight??=0;p.jumpVelocity??=0;p.airAttack??=false;p.lockSlot??=-1;
    p.slideTime??=0;p.slideRecovery??=0;p.slideX??=0;p.slideZ??=0;p.slideHit??=false;p.slideBallHit??=false;p.slideRequest??=0;p.slideRequestX??=0;p.slideRequestZ??=0;
    p.grappleTime??=0;p.grappleTarget??=-1;p.grappleBy??=-1;p.grappleX??=0;p.grappleZ??=0;
    p.grappleCount??=0;p.grappleVariant??="slam";p.grappleDuration??=0;
    p.grabPrepareTime??=0;p.grabPrepareTarget??=-1;
    p.strikeCount??=0;p.headbuttCount??=0;
    p.grappleOriginX??=p.x;p.grappleOriginZ??=p.z;
    const victim=game.players[p.grappleTarget];
    p.grappleVictimX??=victim?.x??p.x;p.grappleVictimZ??=victim?.z??p.z;
    p.thrownFall??=false;
  }
  return game;
}

export function joinMatch(game,identity) {
  const existing=game.players.find(p=>p.owner===identity.playerId);
  if(existing)return existing.slot;
  for(const slot of [0,5,1,6,2,7,3,8,4,9]) {
    const p=game.players[slot];
    if(p.owner!==null)continue;
    const model=modelFor(identity);
    if(model&&model!==p.model){
      const current=game.players.find(q=>q.model===model);
      if(!current||current.owner===null){
        if(current)current.model=p.model;
        p.model=model;
      }
    }
    p.owner=identity.playerId;p.name=String(identity.name).slice(0,60);
    p.profile={...neutral(),...identity.gameProfile};
    p.input=null;p.inputAge=10;
    return slot;
  }
  return -1;
}
export function leaveMatch(game,owner) {
  const p=game.players.find(p=>p.owner===owner);
  if(p){p.owner=null;p.name=null;p.input=null;p.inputAge=10;p.guard=false;p.lockSlot=-1;p.profile=neutral();}
}
export function acceptInput(game,owner,message) {
  const p=game.players.find(p=>p.owner===owner);
  if(!p||!message||message.type!=="input")return false;
  const x=Number(message.x),z=Number(message.z);
  if(!Number.isFinite(x)||!Number.isFinite(z))return false;
  const scale=Math.max(1,length(x,z));
  const input={x:x/scale,z:z/scale,guard:message.guard===true,sprint:message.sprint===true,grabHeld:message.grabHeld===true,
    passSlot:message.pass===true?message.passSlot:(p.input?.passSlot??-1),
    targetSlot:Number.isInteger(message.targetSlot)?message.targetSlot:-1};
  // Preserve button presses received between simulation ticks.
  for(const key of actions)input[key]=message[key]===true||p.input?.[key]===true;
  p.input=input;p.inputAge=0;
  return true;
}
function clip(p,name,duration){p.clip=name;p.clipTime=duration;}
function startSlide(p,dx,dz){
  if(p.cooldown>0||p.slideTime>0||p.slideRecovery>0||p.stun>0||p.downTime>0||p.jumpHeight>0||p.grappleBy>=0||p.grappleTarget>=0||p.grabPrepareTarget>=0||length(dx,dz)<.1)return false;
  [p.slideX,p.slideZ]=unit(dx,dz);p.slideTime=.52;p.slideHit=false;p.slideBallHit=false;
  p.stamina=Math.max(0,p.stamina-8);p.cooldown=.52;clip(p,"kick",.52);return true;
}
function claimBall(game,p,stolen=false){
  const b=game.ball;
  b.carrier=p.slot;b.last=p.slot;
  if(stolen){
    b.x=p.x+p.fx*.78;b.z=p.z+p.fz*.78;
    b.vx=p.fx*3.2;b.vz=p.fz*3.2;b.claimLock=.35;
  }
}
function stealBall(game,p,target){
  const b=game.ball;
  if(!target||target.team===p.team||b.carrier!==target.slot||b.claimLock>0||length(b.x-p.x,b.z-p.z)>2.1)return false;
  const [dx,dz]=unit(p.x-target.x,p.z-target.z);
  if(target.guard&&target.fx*dx+target.fz*dz>.1)return false;
  claimBall(game,p,true);
  return true;
}
function slideContact(game,p){
  if(p.slideTime<=0||p.stun>0)return;
  const ball=game.ball,bx=ball.x-p.x,bz=ball.z-p.z;
  if(!p.slideBallHit&&length(bx,bz)<1.45&&bx*p.slideX+bz*p.slideZ>-.15){
    if(ball.carrier<0){
      p.slideBallHit=true;ball.vx=p.slideX*13;ball.vz=p.slideZ*13;ball.last=p.slot;ball.claimLock=.25;
    }else if(stealBall(game,p,game.players[ball.carrier]))p.slideBallHit=true;
  }
  if(p.slideHit)return;
  for(const q of game.players){
    if(q.team===p.team||q.penalty>0||q.downTime>0||q.dodge>0||q.jumpHeight>.5||q.grappleBy>=0||q.grappleTarget>=0)continue;
    const dx=q.x-p.x,dz=q.z-p.z;
    if(length(dx,dz)>1.75||dx*p.slideX+dz*p.slideZ<-.1||Math.abs(dx*p.slideZ-dz*p.slideX)>1)continue;
    p.slideHit=true;
    let blocked=false;
    if(q.guard&&q.fx*(-p.slideX)+q.fz*(-p.slideZ)>.1){
      q.guardDelay=.85;blocked=q.guardEnergy>=22;q.guardEnergy=Math.max(0,q.guardEnergy-22);
      if(!blocked||q.guardEnergy<=0){q.guardLock=2.4;q.guard=false;}
    }
    const m=blocked?.3:1;
    if(!blocked)stealBall(game,p,q);
    q.hp=Math.max(0,q.hp-(19+(p.profile.tackling??3))*m);q.hpDelay=4;
    q.impactX+=p.slideX*7*m;q.impactZ+=p.slideZ*7*m;q.stun=Math.max(q.stun,.65*m);
    q.balance=Math.max(0,q.balance-54*m);q.balanceDelay=1.5;q.hitSeq++;q.fallDir=-1;
    if(!blocked||q.hp<=0){q.downTime=q.hp<=0?DOWN_SECONDS:1.15;q.downDuration=q.downTime;q.stun=q.downTime;q.jumpHeight=q.hp>0?.12:0;q.jumpVelocity=q.hp>0?3.2:0;q.guard=false;q.slideTime=0;clip(q,"fall",q.downTime);}
    else clip(q,"hit",.32);
    return;
  }
}
function beginGrab(p,target,duel) {
  if(p.cooldown>0||p.stun>0||p.downTime>0||p.jumpHeight>0||p.stamina<24||p.grappleBy>=0||p.grappleTarget>=0||p.grabPrepareTarget>=0)return;
  if(!target||target.penalty>0||target.downTime>0||target.dodge>0||target.jumpHeight>.22||
    target.grappleBy>=0||target.grappleTarget>=0)return;
  const dx=target.x-p.x,dz=target.z-p.z,d=length(dx,dz);
  const [ux,uz]=d>.001?unit(dx,dz):[p.fx,p.fz];
  if(d>1.55||(d>.001&&p.fx*ux+p.fz*uz<-.1))return;
  p.stamina-=24;p.cooldown=1.8;p.grabPrepareTime=.4;p.grabPrepareTarget=target.slot;clip(p,"grapple",.4);
}
function commitGrab(p,target,duel) {
  if(!target||target.penalty>0||target.downTime>0||target.dodge>0||target.jumpHeight>.22||
    target.grappleBy>=0||target.grappleTarget>=0)return;
  const dx=target.x-p.x,dz=target.z-p.z,d=length(dx,dz);
  if(d>1.55)return;
  const [ux,uz]=d>.001?unit(dx,dz):[p.fx,p.fz];
  const guarding=target.owner!==null?(target.inputAge<.4&&target.input?.guard===true):target.guard;
  if(guarding&&target.guardLock<=0&&target.guardEnergy>=22){
    target.guardEnergy-=22;target.guardDelay=.85;p.stun=.55;p.vx=-ux*3;p.vz=-uz*3;clip(p,"hit",.35);return;
  }
  const approach=Math.max(0,d-playerRadius(p)-playerRadius(target)-.10);
  p.x+=ux*approach;p.z+=uz*approach;bounded(p,duel);
  const variant=["slam","nelson","toss","trip","toss"][p.grappleCount++%5],duration=variant==="toss"?1.35:variant==="trip"?.95:1.15;
  p.grappleTime=duration;p.grappleDuration=duration;p.grappleVariant=variant;
  p.grappleTarget=target.slot;p.grappleX=ux;p.grappleZ=uz;
  p.grappleOriginX=p.x;p.grappleOriginZ=p.z;p.grappleVictimX=target.x;p.grappleVictimZ=target.z;
  p.fx=ux;p.fz=uz;target.fx=ux;target.fz=uz;target.grappleBy=p.slot;
  p.guard=false;target.guard=false;target.vx=0;target.vz=0;
  clip(p,variant,duration);clip(target,{slam:"slammed",nelson:"nelsoned",toss:"tossed",trip:"tripped"}[variant],duration);
}
function moveGrabPair(p,target,progress,duel) {
  const windup=Math.sin(Math.PI*clamp(progress/.38,0,1)),travel=smooth(.18,.98,progress);
  let advance=1.15,lateral=.25,step=.08*windup;
  if(p.grappleVariant==="nelson"){advance=.75;lateral=.70;step=-.12*travel;}
  if(p.grappleVariant==="toss"){advance=2.10;lateral=.18;step=.10*windup-.18*travel;}
  if(p.grappleVariant==="trip"){advance=.65;lateral=.80;step=-.22*travel;}
  p.x=p.grappleOriginX+p.grappleX*step;p.z=p.grappleOriginZ+p.grappleZ*step;
  target.x=p.grappleVictimX+(p.grappleX*advance-p.grappleZ*lateral)*travel;
  target.z=p.grappleVictimZ+(p.grappleZ*advance+p.grappleX*lateral)*travel;
  bounded(p,duel);bounded(target,duel);
}
function tickGrabs(game,dt) {
  for(const p of game.players){
    if(p.grabPrepareTarget<0)continue;
    p.grabPrepareTime=Math.max(0,p.grabPrepareTime-dt);
    if(p.grabPrepareTime>0)continue;
    const target=game.players[p.grabPrepareTarget];p.grabPrepareTarget=-1;
    if(p.stun<=0&&p.downTime<=0&&p.grappleBy<0&&p.grappleTarget<0)commitGrab(p,target,game.phase===2);
  }
  for(const p of game.players){
    if(p.grappleTarget<0)continue;
    p.grappleTime=Math.max(0,p.grappleTime-dt);
    const target=game.players[p.grappleTarget];
    if(target&&target.grappleBy===p.slot)moveGrabPair(p,target,1-p.grappleTime/Math.max(.01,p.grappleDuration),game.phase===2);
    if(p.grappleTime>0)continue;
    if(target&&target.grappleBy===p.slot){
      target.grappleBy=-1;target.hp=Math.max(0,target.hp-30);target.hpDelay=4;
      target.downTime=DOWN_SECONDS;target.downDuration=DOWN_SECONDS;target.stun=DOWN_SECONDS;
      target.impactX+=p.grappleX*6;target.impactZ+=p.grappleZ*6;
      target.thrownFall=true;
      target.fallDir=p.grappleVariant==="trip"?1:-1;target.hitSeq++;clip(target,"fall",DOWN_SECONDS);
    }
    p.grappleTarget=-1;p.grappleTime=0;
  }
}
function heldGrab(p,target,duel) {
  if(!target||p.cooldown>0||p.grabPrepareTarget>=0)return;
  const dx=target.x-p.x,dz=target.z-p.z;
  if(length(dx,dz)>1.55)return;
  if(length(dx,dz)>.001)[p.fx,p.fz]=unit(dx,dz);
  beginGrab(p,target,duel);
}
function nearest(game,x,z,team,includeKeeper=false,except=null) {
  let best=null,dist=Infinity;
  for(const p of game.players) {
    if(p===except||p.team!==team||p.penalty>0||(!includeKeeper&&p.role===4))continue;
    const d=length(p.x-x,p.z-z);if(d<dist){best=p;dist=d;}
  }
  return best;
}
function switchOwner(game,p) {
  const candidates=game.players.filter(q=>q!==p&&q.team===p.team&&q.role!==4&&q.penalty<=0&&q.owner===null);
  candidates.sort((a,b)=>length(a.x-game.ball.x,a.z-game.ball.z)-length(b.x-game.ball.x,b.z-game.ball.z));
  const next=candidates[0];
  if(!next)return;
  [p.model,next.model]=[next.model,p.model];
  next.profile=p.profile;p.profile=neutral();
  next.owner=p.owner;next.name=p.name;next.input=p.input;next.inputAge=p.inputAge;
  p.owner=null;p.name=null;p.input=null;p.inputAge=10;
}
function attack(p,target,heavy,duel,style="",game=null) {
  if(p.cooldown>0||p.stun>0||p.grappleBy>=0||p.grappleTarget>=0||p.grabPrepareTarget>=0||p.stamina<(heavy?14:5))return;
  p.stamina-=heavy?14:5;p.cooldown=heavy?.78:.38;
  p.combo=Math.min(3,p.combo+1);p.comboTime=1.1;
  p.strikeCount++;
  const airKick=heavy&&style!=="headbutt"&&p.jumpHeight>.22&&!p.airAttack;
  if(airKick)p.airAttack=true;
  const headMove=style==="headbutt"?(++p.headbuttCount%2?"headbutt":"headbutt_turn"):null;
  clip(p,headMove??(airKick?"jumpkick":heavy?"kick":["punch","hook","uppercut","backfist"][(p.strikeCount-1)%4]),heavy?.55:.4);
  if(!target||target.penalty>0||target.dodge>0||target.downTime>0||target.grappleBy>=0||target.grappleTarget>=0)return;
  const dx=target.x-p.x,dz=target.z-p.z,d=length(dx,dz),[ux,uz]=unit(dx,dz);
  if(d>(airKick?2.25:heavy?1.95:1.65)||(d>.001&&p.fx*ux+p.fz*uz<-.2))return;
  if(Math.abs(p.jumpHeight-target.jumpHeight)>(airKick?2.1:.7))return;
  const inGuard=target.guard&&(-ux*target.fx-uz*target.fz>.1);
  let blocked=false;
  if(inGuard){
    const cost=airKick?26:heavy?22:14;
    if(target.guardEnergy>=cost){
      target.guardEnergy-=cost;target.guardDelay=.85;blocked=true;
      if(target.guardEnergy<=0){target.guardLock=2.4;target.guard=false;}
      if(target.guardTime<.16){p.stun=.55;p.vx=-ux*3;p.vz=-uz*3;return;}
    }else{
      target.guardEnergy=0;target.guardLock=2.4;target.guard=false;target.stun=Math.max(target.stun,.65);
      target.guardDelay=.85;
    }
  }
  if(game&&!duel&&!blocked)stealBall(game,p,target);
  const mitigation=blocked?.3:1;
  const damage=((airKick?30:heavy?23:12)+(p.profile.tackling??3)+p.combo*1.5)*(p.boost>0&&p.profile.abilityId==="kaggen"?1.2:1);
  target.hp=Math.max(0,target.hp-damage*mitigation);target.hpDelay=4;
  const force=((airKick?11:heavy?7.5:4.2)+(p.profile.size??3)*.4)*(target.profile.abilityId==="frigolit"?1.2:1);
  target.impactX+=ux*force*mitigation;target.impactZ+=uz*force*mitigation;
  target.stun=Math.max(target.stun,(heavy?.65:.28)*mitigation);
  target.balance=Math.max(0,target.balance-(heavy?54:27)*mitigation);
  target.balanceDelay=1.5;target.hitSeq++;
  target.fallDir=ux*target.fx+uz*target.fz>0?1:-1;
  if(airKick&&!blocked&&target.hp>0){
    target.downDuration=1.4;target.downTime=1.4;target.stun=1.4;
    target.jumpHeight=.12;target.jumpVelocity=4.5;target.guard=false;target.slideTime=0;
    clip(target,"fall",1.4);
  }else if(target.hp<=0){
    target.slideTime=0;
    target.thrownFall=false;
    target.downDuration=DOWN_SECONDS;target.downTime=DOWN_SECONDS;target.stun=DOWN_SECONDS;
    target.jumpHeight=0;target.jumpVelocity=0;target.guard=false;
    clip(target,"fall",DOWN_SECONDS);
  }else if(!blocked)clip(target,"hit",heavy?.58:.32);
}
function resetPositions(game) {
  for(const p of game.players){
    p.x=p.homeX;p.z=p.homeZ;p.fx=p.team===0?1:-1;p.fz=0;p.vx=0;p.vz=0;
    p.hp=100;p.stun=0;p.cooldown=0;p.dodge=0;p.guard=false;clip(p,"idle",0);
    p.balance=100;p.balanceDelay=0;p.downTime=0;p.downDuration=0;p.impactX=0;p.impactZ=0;
    p.hpDelay=0;p.guardEnergy=100;p.guardDelay=0;p.guardLock=0;
    p.jumpHeight=0;p.jumpVelocity=0;p.airAttack=false;p.lockSlot=-1;
    p.slideTime=0;p.slideRecovery=0;p.slideRequest=0;p.slideHit=false;p.slideBallHit=false;
    p.grappleTime=0;p.grappleTarget=-1;p.grappleBy=-1;
    p.grabPrepareTime=0;p.grabPrepareTarget=-1;
    p.thrownFall=false;
  }
  game.ball={x:0,z:0,vx:0,vz:0,last:-1,carrier:-1,claimLock:0};game.phase=0;game.phaseTime=0;
  game.scorer=-1;game.challenger=-1;game.loser=-1;
}
function startDuel(game) {
  const a=game.players[game.scorer],b=game.players[game.challenger];
  if(!a||!b){resetPositions(game);return;}
  for(const p of [a,b]){
    p.x=p.team===0?-1.85:1.85;p.z=0;p.fx=p.team===0?1:-1;p.fz=0;
    p.hp=100;p.stamina=100;p.vx=0;p.vz=0;p.cooldown=0;p.stun=0;
    p.balance=100;p.balanceDelay=0;p.downTime=0;p.downDuration=0;p.impactX=0;p.impactZ=0;
    p.hpDelay=0;p.guardEnergy=100;p.guardDelay=0;p.guardLock=0;
    p.jumpHeight=0;p.jumpVelocity=0;p.airAttack=false;p.lockSlot=-1;
    p.slideTime=0;p.slideHit=false;p.slideBallHit=false;
    p.grappleTime=0;p.grappleTarget=-1;p.grappleBy=-1;
    p.grabPrepareTime=0;p.grabPrepareTarget=-1;
    p.thrownFall=false;
  }
  game.phase=2;game.phaseTime=22;
}
function finishDuel(game) {
  const a=game.players[game.scorer],b=game.players[game.challenger];
  if(!a||!b){resetPositions(game);return;}
  const loser=a.hp<=b.hp?a:b;
  loser.penalty=30;game.loser=loser.slot;clip(loser,"fall",.75);
  clip(loser===a?b:a,"celebrate",1.5);
  game.phase=3;game.phaseTime=2.1;
}
function botInput(game,p) {
  const ball=game.ball;
  if(game.phase===2) {
    const other=game.players[p.slot===game.scorer?game.challenger:game.scorer];
    if(!other)return {};
    const [x,z]=unit(other.x-p.x,other.z-p.z),d=length(other.x-p.x,other.z-p.z);
    return {x:d>1.3?x:0,z:d>1.3?z:0,guard:d<1.8&&p.cooldown>0,
      heavy:d<1.8&&p.cooldown<=0&&game.tick%3===0,light:d<1.6&&p.cooldown<=0};
  }
  const chaser=nearest(game,ball.x,ball.z,p.team);
  const ballDistance=length(ball.x-p.x,ball.z-p.z);
  const carrying=(ball.carrier===p.slot&&ballDistance<1.85)||
    (p===chaser&&ballDistance<.95&&length(ball.vx,ball.vz)<2);
  const attackX=p.team===0?1:-1;
  let x=p.homeX+clamp(ball.x*.32,-3,3),z=p.homeZ+clamp(ball.z*.24,-2,2);
  if(p.role===4){x=p.team===0?-11.9:11.9;z=clamp(ball.z,-1.45,1.45);}
  else if(p===chaser){x=ball.x;z=ball.z;}
  if(carrying&&p.role!==4){x=attackX*12;z=clamp(p.z*.72,-1.2,1.2);}
  const [dx,dz]=unit(x-p.x,z-p.z),d=length(x-p.x,z-p.z);
  const rival=nearest(game,p.x,p.z,1-p.team,true);
  const contact=rival&&length(rival.x-p.x,rival.z-p.z)<1.65&&length(ball.x-p.x,ball.z-p.z)<2.3;
  return {x:d>.2?dx:0,z:d>.2?dz:0,sprint:p===chaser,
    shoot:length(ball.x-p.x,ball.z-p.z)<1.25&&
      (p.role===4||p.x*attackX>5.5),
    light:!!contact&&(game.tick+p.slot*3)%17===0,heavy:!!contact&&(game.tick+p.slot*5)%43===0};
}

export function stepMatch(game,dt=1/20) {
  if(!Number.isFinite(dt)||dt<=0||dt>.1)return;
  hydrateMatch(game);
  game.tick++;
  if(game.phase!==0&&game.phase!==2){
    game.phaseTime-=dt;
    if(game.phaseTime<=0){
      if(game.phase===1)startDuel(game);
      else if(game.phase===3)resetPositions(game);
      else if(game.phase===4){const fresh=createMatch();fresh.players.forEach((p,i)=>{
        p.owner=game.players[i].owner;p.name=game.players[i].name;p.model=game.players[i].model;p.profile=game.players[i].profile;
      });Object.assign(game,fresh);}
    }
  }
  if(game.phase===0){
    game.clock=Math.max(0,game.clock-dt);
    if(game.clock===0){game.phase=4;game.phaseTime=8;return;}
  }else if(game.phase===2)game.phaseTime=Math.max(0,game.phaseTime-dt);
  const ballState=game.ball;
  ballState.claimLock=Math.max(0,ballState.claimLock-dt);
  const carrier=game.players[ballState.carrier];
  if(carrier&&(carrier.penalty>0||carrier.downTime>0||length(ballState.x-carrier.x,ballState.z-carrier.z)>1.85))ballState.carrier=-1;
  const previous=game.players.map(p=>({x:p.x,z:p.z}));
  tickGrabs(game,dt);
  for(const p of game.players){
    const wasDown=p.downTime>0;
    for(const key of ["balanceDelay","downTime"])p[key]=Math.max(0,p[key]-dt);
    if(wasDown&&p.downTime===0){p.balance=65;p.stun=0;if(p.hp<=0)p.hp=100;p.hpDelay=1;}
    if(!p.balanceDelay&&!p.downTime)p.balance=Math.min(100,p.balance+13*dt);
    const wasSliding=p.slideTime>0;
    p.slideRecovery=Math.max(0,p.slideRecovery-dt);
    for(const key of ["penalty","stun","cooldown","dodge","comboTime","clipTime","boost","boostCooldown","hpDelay","guardDelay","guardLock","slideTime"])
      p[key]=Math.max(0,p[key]-dt);
    if(wasSliding&&p.slideTime===0){p.slideRecovery=.5;p.cooldown=Math.max(p.cooldown,.5);}
    if(!p.hpDelay&&!p.downTime&&game.phase!==2)p.hp=Math.min(100,p.hp+7*dt);
    if(!p.comboTime)p.combo=0;
    if(!p.clipTime)p.clip="idle";
    if(game.phase!==0&&game.phase!==2)continue;
    if(p.penalty>0||(game.phase===2&&p.slot!==game.scorer&&p.slot!==game.challenger))continue;
    if(p.grappleBy>=0||p.grappleTarget>=0){
      if(p.owner!==null&&p.input)for(const key of actions)p.input[key]=false;
      continue;
    }
    p.inputAge+=dt;
    const input=p.downTime>0?{}:p.owner!==null?(p.inputAge<.4?{...p.input}:{}):botInput(game,p);
    // Button presses are edges. Keep movement and guard until the next input.
    if(p.owner!==null&&p.input)for(const key of actions)p.input[key]=false;
    if(input.switch&&p.owner!==null&&game.phase===0)switchOwner(game,p);
    if(p.owner!==null)p.lockSlot=Number.isInteger(input.targetSlot)?input.targetSlot:-1;
    let locked=game.players[p.lockSlot];
    if(!locked||locked.team===p.team||locked.penalty>0||length(locked.x-p.x,locked.z-p.z)>MAX_LOCK_DISTANCE){
      p.lockSlot=-1;locked=null;
    }
    if(game.phase===2)locked=game.players[p.slot===game.scorer?game.challenger:game.scorer];
    const wantsGuard=input.guard===true&&p.stun<=0&&!p.downTime;
    if(wantsGuard&&p.guardLock<=0&&p.guardEnergy>0){
      p.guardEnergy=Math.max(0,p.guardEnergy-26*dt);p.guardDelay=.85;
      if(p.guardEnergy===0){p.guardLock=2.4;p.stun=Math.max(p.stun,.35);}
    }else if(!p.guardDelay){
      p.guardEnergy=Math.min(100,p.guardEnergy+24*dt);
    }
    const guard=wantsGuard&&p.guardLock<=0&&p.guardEnergy>0;
    p.guardTime=guard&&p.guard?p.guardTime+dt:0;p.guard=guard;
    if(input.jump&&p.jumpHeight<=0&&p.cooldown<=0&&p.stun<=0&&p.stamina>=18){
      p.stamina-=18;p.jumpVelocity=9.6;p.jumpHeight=.01;p.airAttack=false;
      clip(p,"jump",.96);
    }
    if(p.jumpHeight>0){
      p.jumpVelocity-=20*dt;p.jumpHeight=Math.max(0,p.jumpHeight+p.jumpVelocity*dt);
      if(p.jumpHeight===0){p.jumpVelocity=0;p.airAttack=false;}
    }
    if(input.dodge&&p.cooldown<=0&&p.stamina>=12){
      p.stamina-=12;p.dodge=.22;p.cooldown=.38;clip(p,"dodge",.24);
      const [x,z]=unit(input.x||-p.fx,input.z||-p.fz);p.vx+=x*8;p.vz+=z*8;
    }
    if(input.special&&p.boostCooldown<=0){p.boost=4;p.boostCooldown=60;}
    const [dx,dz]=unit(input.x??0,input.z??0);
    if(locked&&p.stun<=0&&p.slideTime<=0){[p.fx,p.fz]=unit(locked.x-p.x,locked.z-p.z);}
    else if((dx||dz)&&p.stun<=0&&p.clipTime<=0&&p.slideTime<=0){p.fx=dx;p.fz=dz;}
    const running=input.sprint===true&&p.stamina>1&&p.slideRecovery<=0&&(dx!==0||dz!==0);
    p.stamina=clamp(p.stamina+(running?-22:16)*dt,0,100);
    let pace=(4.4+((p.profile.speed??3)-3)*.35)*(running?1.47:1)*(guard?.5:1)*(p.clipTime>0&&p.clip!=="jump"?.55:1)*(p.boost>0?(p.profile.abilityId==="rom-och-cola"?1.4:1.25):1);
    if(p.stun>0||p.slideRecovery>0)pace=0;
    // Velocity decays quickly after hits and dodges.
    const decay=Math.exp(-10*dt);
    const slidePace=p.slideTime>0&&p.stun<=0?7.5+5*p.slideTime/.52:0;
    p.vx=p.vx*decay+(slidePace?p.slideX*slidePace:dx*pace)*(1-decay);
    p.vz=p.vz*decay+(slidePace?p.slideZ*slidePace:dz*pace)*(1-decay);
    p.x=clamp(p.x+(p.vx+p.impactX)*dt,game.phase===2?-4.6:-12.7,game.phase===2?4.6:12.7);
    p.z=clamp(p.z+(p.vz+p.impactZ)*dt,game.phase===2?-3.3:-7.2,game.phase===2?3.3:7.2);
    const impactDecay=Math.exp(-5*dt);p.impactX*=impactDecay;p.impactZ*=impactDecay;
    if(game.phase===2){
      const other=game.players[p.slot===game.scorer?game.challenger:game.scorer];
      if(other){
        if(!dx&&!dz){[p.fx,p.fz]=unit(other.x-p.x,other.z-p.z);}
        if(input.grab)beginGrab(p,other,true);
        else if(input.grabHeld)heldGrab(p,other,true);
        if(input.headbutt)attack(p,other,true,true,"headbutt");
        else if(input.touchLeg)attack(p,other,true,true);
        else if(input.light)attack(p,other,false,true);
        if(input.heavy||input.fightHeavy)attack(p,other,true,true);
      }
    }else{
      const ball=game.ball,d=length(ball.x-p.x,ball.z-p.z);
      slideContact(game,p);
      const controlled=ball.carrier===p.slot;
      const canSlide=length(p.vx,p.vz)>=3.2&&length(input.x??0,input.z??0)>=.65&&p.jumpHeight<=0;
      if(!controlled&&canSlide&&p.slideTime<=0&&(input.heavy||input.fightHeavy||input.touchLeg)){
        p.slideRequest=1.1;
        [p.slideRequestX,p.slideRequestZ]=dx||dz?[dx,dz]:[p.fx,p.fz];
      }
      if(controlled||!canSlide)p.slideRequest=0;
      const started=p.slideRequest>0&&startSlide(p,p.slideRequestX,p.slideRequestZ);
      p.slideRequest=started?0:Math.max(0,p.slideRequest-dt);
      const sliding=started||p.slideRequest>0||p.slideTime>0;
      if(input.grabHeld){
        let near=locked;
        if(!near||length(near.x-p.x,near.z-p.z)>1.55)near=nearest(game,p.x,p.z,1-p.team,true);
        heldGrab(p,near,false);
      }
      if(sliding){
        // The slide makes contact over its duration, including with the ball.
      }else if(input.grab){
        beginGrab(p,locked??nearest(game,p.x,p.z,1-p.team,true),false);
      }else if(ball.carrier>=0&&ball.carrier!==p.slot&&d<1.42&&
        (ball.x-p.x)*p.fx+(ball.z-p.z)*p.fz>-.1&&(input.shoot||input.heavy||input.touchLeg)&&
        p.cooldown<=0&&p.stun<=0&&p.jumpHeight<=1.3&&stealBall(game,p,game.players[ball.carrier])){
        p.cooldown=.35;clip(p,"kick",.4);
      }else if((ball.carrier<0||ball.carrier===p.slot)&&(input.shoot||input.pass||input.heavy||input.touchLeg)&&p.jumpHeight<=1.3&&d<1.42&&p.cooldown<=0&&p.stun<=0){
        let tx=p.team===0?13.5:-13.5,tz=0;
        if(input.pass){
          const requested=Number.isInteger(input.passSlot)?game.players[input.passSlot]:null;
          const teammate=requested&&requested!==p&&requested.team===p.team&&requested.penalty<=0?requested:nearest(game,p.x,p.z,p.team,false,p);
          if(teammate){tx=teammate.x;tz=teammate.z;}
        }
        const [fx,fz]=unit(tx-ball.x,tz-ball.z),power=input.pass?11:18;
        ball.vx=fx*power;ball.vz=fz*power;ball.last=p.slot;ball.carrier=-1;ball.claimLock=.22;p.cooldown=.35;clip(p,"kick",.5);
      }else if(input.light||input.heavy||input.fightHeavy||input.headbutt||input.touchLeg||(input.shoot&&p.jumpHeight>.22)){
        attack(p,locked??nearest(game,p.x,p.z,1-p.team,true),!!(input.heavy||input.fightHeavy||input.headbutt||input.touchLeg||input.shoot),false,input.headbutt?"headbutt":"",game);
      }
      const inFront=(ball.x-p.x)*p.fx+(ball.z-p.z)*p.fz>=-.2;
      if(d<(ball.carrier===p.slot?1.65:1.0)&&p.cooldown<=0&&p.stun<=0&&p.slideTime<=0&&
         (ball.carrier===p.slot||(ball.carrier<0&&ball.claimLock<=0&&length(ball.vx,ball.vz)<=18&&inFront))){
        claimBall(game,p);
        const pace=dx||dz?3.2:0;
        ball.vx+=(p.x+p.fx*.78-ball.x)*dt*7+p.fx*dt*pace;
        ball.vz+=(p.z+p.fz*.78-ball.z)*dt*7+p.fz*dt*pace;
      }
    }
    if(p.owner!==null&&p.input)for(const key of actions)p.input[key]=false;
    if(p.clipTime<=0)p.clip=(dx||dz)?"run":guard?"block":"idle";
  }
  resolvePlayerContacts(game,previous);
  if(game.phase===2){
    const a=game.players[game.scorer],b=game.players[game.challenger];
    if(!a||!b||a.hp<=0||b.hp<=0||game.phaseTime<=0)finishDuel(game);
  }
  if(game.phase!==0)return;
  const b=game.ball;
  b.x+=b.vx*dt;b.z+=b.vz*dt;b.vx*=Math.exp(-.35*dt);b.vz*=Math.exp(-.35*dt);
  if(Math.abs(b.z)>7.5){b.z=clamp(b.z,-7.5,7.5);b.vz*=-.7;}
  if(Math.abs(b.x)>13){
    if(Math.abs(b.z)<1.5){
      const side=b.x>0?0:1;
      const scorer=game.players[b.last]?.team===side?game.players[b.last]:nearest(game,b.x,b.z,side,true);
      const rival=nearest(game,b.x,b.z,1-side,true);
      if(scorer&&rival){
        for(const p of game.players){p.grappleTime=0;p.grappleTarget=-1;p.grappleBy=-1;p.lockSlot=-1;p.grabPrepareTarget=-1;p.grabPrepareTime=0;}
        game.score[side]++;game.scorer=scorer.slot;game.challenger=rival.slot;
        game.phase=1;game.phaseTime=2.25;clip(scorer,"celebrate",2);
      }
    }else{b.x=clamp(b.x,-13,13);b.vx*=-.7;}
  }
}
export function snapshot(game,slot) {
  return {type:"state",slot,tick:game.tick,phase:game.phase,phaseTime:game.phaseTime,
    clock:game.clock,score:game.score,scorer:game.scorer,challenger:game.challenger,
    targetSlot:game.players[slot]?.lockSlot??-1,
    players:game.players.map(p=>{
      const {slot,team,x,z,fx,fz,hp,stamina,penalty,clip,clipTime,owner,name,model,boostCooldown,stun,downTime,downDuration,hitSeq,balance,fallDir,guardEnergy,guardLock,jumpHeight,slideTime,slideRecovery,grappleTarget,grappleBy}=p;
      const source=grappleBy>=0?game.players[grappleBy]:p;
      const grappleVariant=source?.grappleVariant??"slam";
      const grappleProgress=source?.grappleTarget>=0?clamp(1-source.grappleTime/Math.max(.01,source.grappleDuration),0,1):0;
      return {canSlide:length(p.vx,p.vz)>=3.2&&jumpHeight<=0,slot,team,x,z,fx,fz,hp,stamina,penalty,clip,clipTime,human:owner!==null,name,model,boostCooldown,stun,downTime,downDuration,hitSeq,balance,fallDir,guardEnergy,guardLock,jumpHeight,slideTime,slideRecovery,grappleTarget,grappleBy,grappleVariant,grappleProgress,grabPrepareTime:p.grabPrepareTime,grabPrepareTarget:p.grabPrepareTarget,thrownFall:p.thrownFall};
    }),
    ball:{...game.ball}};
}
