import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NodeIO } from '@gltf-transform/core';
import { readClip, clipNames, identity, inverse, multiply, normalize } from './retarget-animations.mjs';
import { prepareSculptedBody, addCartoonDetails } from './hero-geometry.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const source = path.join(here, 'hero-source');
const destination = path.join(here, '../assets/heroes');
const io = new NodeIO();
const variants = ['parted', 'buzzed', 'bearded', 'long', 'buns', 'slickback', 'shaved', 'capbeard', 'longbeard', 'shortpart', 'shortbeard'];

async function readSource() {
  const json = JSON.parse(fs.readFileSync(path.join(source, 'Superhero_Male_FullBody.gltf'), 'utf8'));
  const resources = {};
  for (const buffer of json.buffers) resources[buffer.uri] = new Uint8Array(fs.readFileSync(path.join(source, buffer.uri)));
  delete json.images;
  delete json.textures;
  delete json.samplers;
  json.materials = json.materials.map(m => ({ name: m.name }));
  for (const mesh of json.meshes) for (const primitive of mesh.primitives) {
    for (const key of Object.keys(primitive.attributes)) {
      if (key.startsWith('COLOR_') || /^TEXCOORD_[1-9]/.test(key)) delete primitive.attributes[key];
    }
  }
  return io.readJSON({ json, resources });
}
const rgba = hex => [...hex.matchAll(/[0-9a-f]{2}/gi)].map(([s]) => {
  const c = parseInt(s, 16) / 255;
  return c <= .04045 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4;
}).concat(1);
function rotationBetween(a, b) {
  const normalizeVector = v => { const length=Math.hypot(...v); return v.map(x=>x/length); };
  const [x,y,z]=normalizeVector(a), [u,v,w]=normalizeVector(b);
  return normalize([y*w-z*v,z*u-x*w,x*v-y*u,1+x*u+y*v+z*w]);
}
function guardIdle(joints, tracks, count) {
  const byName=new Map(joints.map(n=>[n.getName(),n]));
  const difference=(a,b)=>a.map((v,i)=>v-b[i]);
  function localAt(node,frame) {
    const data=tracks.get(node);
    return data ? Array.from(data.subarray(frame*4,frame*4+4)) : node.getRotation();
  }
  function worldAt(node,frame) {
    if(!node) return identity;
    return multiply(worldAt(node.getParentNode(),frame),localAt(node,frame));
  }
  for(let frame=0;frame<count;frame++) for(const [side,s] of [['l',1],['r',-1]]) {
    const wave=Math.sin(2*Math.PI*frame/(count-1));
    for(const [name,child,direction] of [
      ['upperarm_'+side,'lowerarm_'+side,[s*.10,-.22,.12]],
      ['lowerarm_'+side,'hand_'+side,[-s*.02,.17+.012*wave,.19]],
    ]) {
      const node=byName.get(name), next=byName.get(child);
      const restDirection=difference(next.getWorldTranslation(),node.getWorldTranslation());
      const world=multiply(rotationBetween(restDirection,direction),node.getWorldRotation());
      let q=normalize(multiply(inverse(worldAt(node.getParentNode(),frame)),world));
      const track=tracks.get(node);
      if(!track) throw new Error('Missing guard track '+name);
      const previous=frame?Array.from(track.subarray((frame-1)*4,frame*4)):node.getRotation();
      if(q.reduce((sum,v,i)=>sum+v*previous[i],0)<0) q=q.map(v=>-v);
      track.set(q,frame*4);
    }
  }
}
// Paired, original poses for the short arcade throw sequence.
function addGrappleAnimations(doc,joints,buffer,idleTracks) {
  const byName=new Map(joints.map(n=>[n.getName(),n]));
  const difference=(a,b)=>a.map((v,i)=>v-b[i]);
  const at=(tracks,node,frame)=>tracks.has(node) ?
    Array.from(tracks.get(node).subarray(frame*4,frame*4+4)) : node.getRotation();
  function worldAt(tracks,node,frame) {
    return node ? multiply(worldAt(tracks,node.getParentNode(),frame),at(tracks,node,frame)) : identity;
  }
  function setWorld(tracks,node,frame,world) {
    let q=normalize(multiply(inverse(worldAt(tracks,node.getParentNode(),frame)),world));
    const values=tracks.get(node);
    if(!values) throw new Error('Missing throw track '+node.getName());
    const previous=frame?Array.from(values.subarray((frame-1)*4,frame*4)):at(tracks,node,frame);
    if(q.reduce((sum,v,i)=>sum+v*previous[i],0)<0)q=q.map(v=>-v);
    values.set(q,frame*4);
  }
  const times=[0,.16,.36,.56,.73,.86,.95];
  for(const name of ['grapple','grabbed']) {
    const tracks=new Map();
    for(const [node,base] of idleTracks) {
      const values=new Float32Array(times.length*4);
      for(let f=0;f<times.length;f++)values.set(base.subarray(0,4),f*4);
      tracks.set(node,values);
    }
    for(let f=0;f<times.length;f++) {
      const reach=[0,.55,1,1,1,.65,.15][f];
      const lean=(name==='grapple'?[0,.08,.14,.20,.46,.58,.35]:[0,.05,.14,.27,.68,1.0,1.15])[f];
      const spine=byName.get('spine_02');
      const base=worldAt(tracks,spine,f);
      setWorld(tracks,spine,f,multiply([Math.sin(lean/2),0,0,Math.cos(lean/2)],base));
      for(const [side,s] of [['l',1],['r',-1]]) {
        const directions=name==='grapple' ? [
          [0,[s*.10,-.22,.12]],[1,[s*.10,-.22+.12*reach,.12+.17*reach]],
          [2,side==='l'?[-.07,.17+.08*reach,.19]:[s*.03,.17-.10*reach,.19+.04*reach]]
        ] : [
          [0,[s*.10,-.22,.12]],[1,[s*.10,-.22-.08*reach,.12-.04*reach]],
          [2,[-s*.02,.17-.24*reach,.19-.12*reach]]
        ];
        for(const [part,direction] of [[1,directions[1][1]],[2,directions[2][1]]]) {
          const node=byName.get((part===1?'upperarm_':'lowerarm_')+side);
          const child=byName.get((part===1?'lowerarm_':'hand_')+side);
          const rest=difference(child.getWorldTranslation(),node.getWorldTranslation());
          setWorld(tracks,node,f,multiply(rotationBetween(rest,direction),node.getWorldRotation()));
        }
      }
    }
    const input=doc.createAccessor(name+' time').setType('SCALAR').setArray(new Float32Array(times)).setBuffer(buffer);
    const animation=doc.createAnimation(name);
    for(const [node,values] of tracks) {
      const output=doc.createAccessor(name+' '+node.getName()).setType('VEC4').setArray(values).setBuffer(buffer);
      const sampler=doc.createAnimationSampler().setInput(input).setOutput(output).setInterpolation('LINEAR');
      animation.addSampler(sampler).addChannel(doc.createAnimationChannel().setTargetNode(node).setTargetPath('rotation').setSampler(sampler));
    }
  }
}
// Original paired throws and aerial poses on the shared character rig.
function addMobileCombatAnimations(doc,joints,buffer,idleTracks) {
  const nodes=new Map(joints.map(n=>[n.getName(),n]));
  const durations={jump:.96,jumpkick:.55,slam:1.15,slammed:1.15,trip:.95,tripped:.95,
    headbutt:.55,headbutt_turn:.55,uppercut:.4,backfist:.4,nelson:1.15,nelsoned:1.15,toss:1.35,tossed:1.35};
  const stages=[0,.16,.34,.55,.75,.9,1];
  const clamp=x=>Math.max(0,Math.min(1,x));
  const smooth=(a,b,x)=>{const t=clamp((x-a)/(b-a));return t*t*(3-2*t);};
  const mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t);
  const sub=(a,b)=>a.map((v,i)=>v-b[i]);
  function worldAt(tracks,node,f) {
    if(!node)return identity;
    const data=tracks.get(node);
    const q=data?Array.from(data.subarray(f*4,f*4+4)):node.getRotation();
    return multiply(worldAt(tracks,node.getParentNode(),f),q);
  }
  function setWorld(tracks,node,f,world) {
    const data=tracks.get(node);
    if(!data)throw Error('Missing combat track '+node.getName());
    let q=normalize(multiply(inverse(worldAt(tracks,node.getParentNode(),f)),world));
    const prev=f?Array.from(data.subarray((f-1)*4,f*4)):Array.from(data.subarray(0,4));
    if(q.reduce((s,v,i)=>s+v*prev[i],0)<0)q=q.map(v=>-v);
    data.set(q,f*4);
  }
  function aim(tracks,f,name,child,direction) {
    const node=nodes.get(name),end=nodes.get(child);
    const rest=sub(end.getWorldTranslation(),node.getWorldTranslation());
    setWorld(tracks,node,f,multiply(rotationBetween(rest,direction),node.getWorldRotation()));
  }
  for(const [name,duration] of Object.entries(durations)) {
    const tracks=new Map();
    for(const [node,base] of idleTracks) {
      const data=new Float32Array(stages.length*4);
      for(let f=0;f<stages.length;f++)data.set(base.subarray(0,4),f*4);
      tracks.set(node,data);
    }
    for(let f=0;f<stages.length;f++) {
      const t=stages[f],arc=Math.sin(t*Math.PI);
      const slam=name==='slam'||name==='slammed', victim=['slammed','tripped','nelsoned','tossed'].includes(name);
      const aerial=name==='jump'||name==='jumpkick';
      const strike=['headbutt','headbutt_turn','uppercut','backfist'].includes(name);
      const throwLeans={slam:[0,-.22,.14,.62,.86,.27,0],slammed:[0,.12,.32,-.35,-.65,-.30,0],
        nelson:[0,-.15,-.28,.15,.46,.19,0],nelsoned:[0,-.10,.14,.43,.58,.25,0],
        toss:[0,.43,.55,-.55,-.34,.08,0],tossed:[0,-.12,-.32,-.42,.25,.38,0],
        trip:[0,.12,.27,.39,.17,-.12,0],tripped:[0,.10,.26,.45,.53,.22,0]};
      const lean=throwLeans[name]?throwLeans[name][f]:name.startsWith('headbutt')?[0,-.25,.25,.8,.42,.08,0][f]:strike?.25*arc:
        aerial?(name==='jump'?[.2,.45,.12,0,.1,.4,.2][f]:[.1,.2,.4,.55,.5,.25,.1][f]):
        victim?(slam?-.35*arc:.45*arc):(slam?.65*clamp((t-.45)*2):.28*arc);
      const spine=nodes.get('spine_02');
      setWorld(tracks,spine,f,multiply([Math.sin(lean/2),0,0,Math.cos(lean/2)],worldAt(tracks,spine,f)));
      if(name.startsWith('headbutt')) {
        const head=nodes.get('Head'), angle=.35*arc;
        setWorld(tracks,head,f,multiply([Math.sin(angle/2),0,0,Math.cos(angle/2)],worldAt(tracks,head,f)));
        if(name==='headbutt_turn') {
          const angle=.8*arc;
          setWorld(tracks,spine,f,multiply([0,Math.sin(angle/2),0,Math.cos(angle/2)],worldAt(tracks,spine,f)));
        }
      }
      for(const [side,s] of [['l',1],['r',-1]]) {
        let upper,lower,thigh,calf;
        if(strike) {
          const raised=name==='uppercut'&&side==='l', sweeping=name==='backfist'&&side==='r';
          upper=mix([s*.10,-.22,.12],raised?[s*.06,.20,.25]:sweeping?[s*.30,.02,.08]:[s*.12,-.12,.10],arc);
          lower=mix([-s*.02,.17,.19],raised?[-s*.03,.25,.08]:sweeping?[s*.20,.04,.05]:[s*.02,.16,.15],arc);
          thigh=mix([s*.02,-.40,0],[s*.06,-.34,.08],arc);
          calf=mix([0,-.38,0],[0,-.35,-.10],arc);
        } else if(aerial) {
          upper=mix([s*.10,-.22,.12],[s*.17,-.05,-.10],arc*.8);
          lower=mix([-s*.02,.17,.19],[s*.02,.12,.16],arc);
          const kick=name==='jumpkick'&&side==='l';
          thigh=mix([s*.02,-.40,0],[s*.04,kick?-.02:-.15,kick?.40:.32],arc);
          calf=mix([0,-.38,0],[0,kick?-.36:-.18,kick?.13:-.27],arc);
        } else if(victim) {
          upper=mix([s*.10,-.22,.12],name==='tossed'?[s*.23,.17,.10]:[s*.28,.04,-.10],arc);
          lower=mix([-s*.02,.17,.19],[s*.10,.12,-.14],arc);
          thigh=mix([s*.02,-.40,0],[s*.06,-.23,slam?-.20:.20],arc);
          calf=mix([0,-.38,0],[0,-.26,-.20],arc);
        } else {
          const reach=clamp(t*3)*clamp((1.12-t)*3);
          const reachUp=name==='toss', halfNelson=name==='nelson'&&side==='l';
          const lift=smooth(.28,.65,t), press=smooth(.48,.82,t);
          const upperAim=reachUp?mix([s*.08,-.14,.24],[s*.08,.20,.19],lift):
            halfNelson?[s*.15,.12,.08]:slam?mix([s*.08,.06,.26],[s*.08,-.22,.22],press):[s*.08,-.12,.28];
          const lowerAim=halfNelson?[-s*.12,.21,-.12]:reachUp?mix([-s*.04,.12,.22],[0,.25,.10],lift):[-s*.05,slam?.16:.05,.26];
          upper=mix([s*.10,-.22,.12],upperAim,reach);
          lower=mix([-s*.02,.17,.19],lowerAim,reach);
          const sweep=!slam&&side==='l';
          thigh=mix([s*.02,-.40,0],[s*.30,-.24,sweep?.16:-.06],arc);
          calf=mix([0,-.38,0],[0,-.34,sweep?.08:-.14],arc);
        }
        aim(tracks,f,'upperarm_'+side,'lowerarm_'+side,upper);
        aim(tracks,f,'lowerarm_'+side,'hand_'+side,lower);
        aim(tracks,f,'thigh_'+side,'calf_'+side,thigh);
        aim(tracks,f,'calf_'+side,'foot_'+side,calf);
      }
    }
    const input=doc.createAccessor(name+' time').setType('SCALAR')
      .setArray(new Float32Array(stages.map(t=>t*duration))).setBuffer(buffer);
    const animation=doc.createAnimation(name);
    for(const [node,values] of tracks) {
      const output=doc.createAccessor(name+' '+node.getName()).setType('VEC4').setArray(values).setBuffer(buffer);
      const sampler=doc.createAnimationSampler().setInput(input).setOutput(output).setInterpolation('LINEAR');
      animation.addSampler(sampler).addChannel(doc.createAnimationChannel().setTargetNode(node).setTargetPath('rotation').setSampler(sampler));
    }
  }
}
function materials(doc) {
  const texture = doc.createTexture('Skin detail').setMimeType('image/png')
    .setImage(new Uint8Array(fs.readFileSync(path.join(source, 'skin-color.png'))));
  const make = (name, color, roughness = .72) => doc.createMaterial(name)
    .setBaseColorFactor(rgba(color)).setMetallicFactor(0).setRoughnessFactor(roughness);
  return {
    skin: make('Skin', '#e3ad83').setBaseColorTexture(texture),
    face: make('FaceSkin', '#e3ad83'),
    blush: make('Blush', '#c37b61'),
    lid: make('Lid', '#754431'),
    white: make('EyeWhite', '#fff0dc', .32),
    iris: make('Iris', '#795037', .32),
    pupil: make('Pupil', '#211515', .25),
    mouth: make('Mouth', '#682a28'),
    hair: make('Hair', '#36221b', .58).setDoubleSided(true),
    hairLight: make('HairLight', '#604233', .58).setDoubleSided(true),
    beard: make('Beard', '#a85b32', .7).setDoubleSided(true),
    beardLight: make('BeardLight', '#c78450', .7).setDoubleSided(true),
    brow: make('Brow', '#4a3025', .7).setDoubleSided(true),
    kit: make('Kit', '#17375e'),
    panel: make('KitPanel', '#2765a5'),
    trim: make('KitTrim', '#f4c760'),
    shorts: make('Shorts', '#173651'),
    socks: make('Socks', '#e8e4d7'),
    boot: make('Boot', '#292e38', .48),
    sole: make('Sole', '#e4bc68'),
    wrap: make('Wrap', '#b94136'),
    wrapTrim: make('WrapTrim', '#e26949'),
  };
}
function addAnimations(doc) {
  const root = doc.getRoot(), skin = root.listSkins()[0], buffer = root.listBuffers()[0];
  const joints = skin.listJoints();
  const accessor = (name, type, array) => doc.createAccessor(name).setType(type).setArray(array).setBuffer(buffer);
  let idleTracks;
  for (const [name, file] of Object.entries(clipNames)) {
    const clip = readClip(file), duration = Math.max(.15, clip.duration);
    const count = Math.max(2, Math.min(72, Math.ceil(duration * 24) + 1));
    const times = new Float32Array(Array.from({ length: count }, (_, i) => duration * i / (count - 1)));
    const input = accessor(name + ' time', 'SCALAR', times), animation = doc.createAnimation(name), tracks=new Map();
    for (const node of joints) {
      const index = clip.names.get(node.getName().toLowerCase());
      // The sculpted fists and shoes are rigidly attached to the hand and foot.
      if (index === undefined || node.getName() === 'root' ||
          /leaf|^(index|middle|pinky|ring|thumb|ball)_/.test(node.getName())) continue;
      const parentIndex = clip.parent.get(index);
      const sourceParent = parentIndex === undefined ? identity : clip.restGlobal(parentIndex);
      const sourceRest = clip.rest(index);
      const targetParent = node.getParentNode()?.getWorldRotation() ?? identity;
      const targetRest = node.getRotation(), values = new Float32Array(count * 4);
      let previous = targetRest;
      for (let i = 0; i < count; i++) {
        const delta = multiply(clip.sample(index, times[i]), inverse(sourceRest));
        const world = multiply(multiply(sourceParent, delta), inverse(sourceParent));
        let q = normalize(multiply(multiply(multiply(inverse(targetParent), world), targetParent), targetRest));
        if (q.reduce((s, v, k) => s + v * previous[k], 0) < 0) q = q.map(v => -v);
        values.set(q, i * 4);
        previous = q;
      }
      tracks.set(node,values);
    }
    if(name==='idle') { guardIdle(joints,tracks,count); idleTracks=tracks; }
    for(const [node,values] of tracks) {
      const output = accessor(name + ' ' + node.getName(), 'VEC4', values);
      const sampler = doc.createAnimationSampler().setInput(input).setOutput(output).setInterpolation('LINEAR');
      const channel = doc.createAnimationChannel().setTargetNode(node).setTargetPath('rotation').setSampler(sampler);
      animation.addSampler(sampler).addChannel(channel);
    }
  }
  addGrappleAnimations(doc,joints,buffer,idleTracks);
  addMobileCombatAnimations(doc,joints,buffer,idleTracks);
  const pelvis = joints.find(n => n.getName() === 'pelvis');
  const parent = pelvis.getParentNode()?.getWorldRotation() ?? identity, rest = pelvis.getRotation();
  const times = accessor('fall time', 'SCALAR', new Float32Array([0, .25, .6, .8]));
  const rotations = [0, -.45, -1.45, -1.55].flatMap(a => {
    const world = [Math.sin(a / 2), 0, 0, Math.cos(a / 2)];
    return normalize(multiply(multiply(multiply(inverse(parent), world), parent), rest));
  });
  const output = accessor('fall rotation', 'VEC4', new Float32Array(rotations));
  const sampler = doc.createAnimationSampler().setInput(times).setOutput(output).setInterpolation('LINEAR');
  const channel = doc.createAnimationChannel().setTargetNode(pelvis).setTargetPath('rotation').setSampler(sampler);
  doc.createAnimation('fall').addSampler(sampler).addChannel(channel);
}
fs.mkdirSync(destination, { recursive: true });
for (const variant of (process.argv.slice(2).length ? process.argv.slice(2).filter(v=>variants.includes(v)) : variants)) {
  const doc = await readSource(), mats = materials(doc);
  prepareSculptedBody(doc, mats);
  addCartoonDetails(doc, mats, variant);
  addAnimations(doc);
  await io.write(path.join(destination, variant + '.glb'), doc);
  console.log('Generated', variant);
}
