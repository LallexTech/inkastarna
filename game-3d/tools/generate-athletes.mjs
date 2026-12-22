import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const dest = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../assets/players');
fs.mkdirSync(dest,{recursive:true});
const roster = [
 ['tony', '#efc3a0','#fff0a0',1.10,1.14,0,'#1c3556',9],
 ['joel','#87513b','#211714',1.01,0.99,0,'#1c3556',7],
 ['ahmet','#bd855f','#30211e',1.02,1.19,1,'#1c3556',10],
 ['alexander','#dbab86','#513b29',1.06,1.01,1,'#1c3556',8],
 ['teddy','#e2b693','#6b4a32',0.98,1.04,1,'#1c3556',5],
 ['chrille','#e6b994','#8d5838',1.04,0.98,1,'#b7473e',4],
 ['jesper','#ddb18d','#b99b63',1.02,0.94,0,'#b7473e',6],
 ['hampus','#d6a17b','#43342e',0.99,1.02,0,'#b7473e',11],
 ['henrik','#e6b28c','#7e5031',1.07,1.02,1,'#b7473e',3],
 ['roger','#d5a180','#553b32',0.97,1.12,1,'#b7473e',1],
 ['frigolito-blue','#e2b491','#8d5033',1.14,.91,1,'#1c3556',12],
 ['frigolito-red','#e2b491','#8d5033',1.14,.91,1,'#b7473e',12],
];
const hex=s=>[...s.matchAll(/[0-9a-f]{2}/gi)].map(x=>parseInt(x[0],16)/255).concat(1);
const quat=(axis,a)=>[axis[0]*Math.sin(a/2),axis[1]*Math.sin(a/2),axis[2]*Math.sin(a/2),Math.cos(a/2)];
for (const [name,skin,hair,h,w,beard,shirt,num] of roster) {
 const chunks=[], views=[], acc=[], nodes=[], joints=[], offsets=[], groups=new Map();
 let bytes=0;
 function accessor(data,type,component=5126,target=undefined,limits=false) {
  const size={SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16}[type];
  const arr=component===5126?new Float32Array(data):component===5123?new Uint16Array(data):new Uint32Array(data);
  const buffer=Buffer.from(arr.buffer); const padded=(buffer.length+3)&~3;
  const block=Buffer.alloc(padded);buffer.copy(block);chunks.push(block);
  const v=views.push({buffer:0,byteOffset:bytes,byteLength:buffer.length,...(target?{target}:{})})-1; bytes+=padded;
  const a={bufferView:v,componentType:component,count:data.length/size,type};
  if(limits){a.min=Array(size).fill(Infinity);a.max=Array(size).fill(-Infinity);data.forEach((v,i)=>{a.min[i%size]=Math.min(a.min[i%size],v);a.max[i%size]=Math.max(a.max[i%size],v);});}
  return acc.push(a)-1;
 }
 function bone(n,p,t) {
  const index=nodes.length; const scaled=[t[0]*w,t[1]*h,t[2]*w];
  nodes.push({name:n,translation:scaled,children:[]}); joints.push(index);
  offsets.push(p<0?scaled:scaled.map((v,i)=>v+offsets[p][i]));
  if(p>=0) nodes[p].children.push(index);
  return index;
 }
 const hips=bone('Hips',-1,[0,0.94,0]), spine=bone('Spine',hips,[0,0.20,0]), chest=bone('Chest',spine,[0,0.28,0]), head=bone('Head',chest,[0,0.19,0]);
 const limbs=[];
 for(const sign of [-1,1]){
  const side=sign<0?'L':'R';
  const arm=bone('UpperArm'+side,chest,[sign*.235,.055,0]), fore=bone('Forearm'+side,arm,[0,-.29,0]), hand=bone('Hand'+side,fore,[0,-.255,0]);
  const thigh=bone('Thigh'+side,hips,[sign*.115,-.04,0]), shin=bone('Shin'+side,thigh,[0,-.43,0]), foot=bone('Foot'+side,shin,[0,-.39,.015]);
  limbs.push({sign,arm,fore,hand,thigh,shin,foot});
 }
 const palette=[skin,hair,shirt,'#101e31','#e9e9dc','#101318','#ffffff','#402e29','#d9af55','#cf4d47'];
 const materials=palette.map((c,i)=>({name:'Material_'+i,pbrMetallicRoughness:{baseColorFactor:hex(c),metallicFactor:0,roughnessFactor:.83}}));
 function group(mat){if(!groups.has(mat))groups.set(mat,{p:[],n:[],j:[],weights:[],ix:[]});return groups.get(mat);}
 // Custom smooth lofts. Each ring defines height, width, depth and forward offset.
 function loft(j,mat,rings,center=[0,0,0],segments=12) {
  const g=group(mat), start=g.p.length/3, o=offsets[j];
  for(let k=0;k<rings.length;k++){
   const [y,rx,rz,z=0]=rings[k];
   for(let i=0;i<segments;i++){
    const a=2*Math.PI*i/segments, x=Math.cos(a), zz=Math.sin(a);
    const prev=rings[Math.max(0,k-1)], next=rings[Math.min(rings.length-1,k+1)];
    const slope=(next[1]-prev[1])/Math.max(.001,next[0]-prev[0]);
    const n=[x,-slope,zz];const l=Math.hypot(...n);
    g.p.push(o[0]+(center[0]+rx*x)*w,o[1]+(center[1]+y)*h,o[2]+(center[2]+z+rz*zz)*w);
    g.n.push(...n.map(v=>v/l));g.j.push(j,0,0,0);g.weights.push(1,0,0,0);
   }
  }
  for(let k=0;k<rings.length-1;k++)for(let i=0;i<segments;i++){
   const a=start+k*segments+i,b=start+k*segments+(i+1)%segments,c=a+segments,d=b+segments;
   g.ix.push(a,c,b,b,c,d);
  }
  // Flat end caps; tiny terminal rings hide most seams.
  for(let i=1;i<segments-1;i++){g.ix.push(start,start+i,start+i+1);const t=start+(rings.length-1)*segments;g.ix.push(t,t+i+1,t+i);}
 }
 function ell(j,mat,c,r,segments=12){const rings=[];for(let i=0;i<=8;i++){const a=-Math.PI/2+Math.PI*i/8; rings.push([r[1]*Math.sin(a),Math.max(.001,r[0]*Math.cos(a)),Math.max(.001,r[2]*Math.cos(a))]);}loft(j,mat,rings,c,segments);}
 // Jersey, shorts, skin, kit detailing. All meshes bind to the shared bone layout.
 loft(hips,3,[[-.18,.18,.11],[-.10,.22,.13],[.05,.21,.13],[.14,.18,.115]]);
 loft(spine,2,[[-.15,.20,.125],[-.03,.185,.115],[.12,.205,.135],[.26,.24,.14],[.33,.21,.12]]);
 loft(chest,2,[[-.06,.235,.14],[.035,.25,.135],[.10,.20,.11],[.145,.12,.08]]);
 loft(chest,0,[[.09,.075,.075],[.21,.067,.067]]);
 // Face: jaw, cheekbones, brow, ears, nose, eyes and hair.
 loft(head,0,[[.005,.055,.06,.015],[.035,.088,.083,.012],[.09,.105,.094,.006],[.155,.108,.096],[.22,.095,.085],[.265,.05,.05],[.28,.001,.001]], [0,0,0],20);
 ell(head,0,[0,.12,.095],[.026,.041,.045]);
 for(const s of [-1,1]){
  ell(head,0,[s*.105,.12,0],[.025,.04,.027]);
  ell(head,6,[s*.043,.16,.09],[.026,.013,.012]);
  ell(head,7,[s*.043,.16,.101],[.009,.010,.006]);
  ell(head,1,[s*.043,.183,.091],[.029,.008,.013]);
 }
 ell(head,7,[0,.066,.094],[.04,.008,.008]);
 if(beard)loft(head,1,[[.008,.052,.059,.02],[.033,.085,.08,.019],[.073,.099,.085,-.004],[.084,.089,.078,-.01]]);
 loft(head,1,[[.18,.109,.098,-.015],[.22,.112,.099,-.005],[.26,.092,.084],[.295,.058,.052],[.308,.001,.001]], [0,0,0],20);
 // Asymmetric swept strands rather than a flat cap.
 for(let i=0;i<5;i++)ell(head,1,[-.065+i*.03,.25+(i%2)*.012,.045],[.035,.065,.065]);
 for(const {sign,arm,fore,hand,thigh,shin,foot} of limbs){
  loft(arm,2,[[-.13,.079,.077],[-.07,.095,.09],[.04,.10,.10],[.075,.055,.06]]);
  loft(arm,0,[[-.29,.047,.049],[-.20,.06,.059],[-.12,.075,.07]]);
  loft(fore,0,[[-.255,.033,.035],[-.15,.048,.045],[-.055,.055,.057],[.015,.046,.048]]);
  ell(hand,0,[0,-.055,.025],[.043,.071,.032]);
  ell(hand,0,[-sign*.036,-.04,.046],[.020,.045,.02]);
  loft(thigh,3,[[-.24,.088,.087],[-.12,.102,.107],[.045,.113,.11]]);
  loft(thigh,0,[[-.44,.064,.066],[-.31,.08,.075],[-.22,.086,.084]]);
  loft(shin,0,[[-.17,.071,.067],[-.05,.077,.07],[.02,.066,.064]]);
  loft(shin,4,[[-.39,.041,.043],[-.26,.056,.055],[-.13,.069,.065]]);
  loft(shin,2,[[-.17,.071,.068],[-.135,.071,.068]]);
  ell(foot,5,[0,-.035,.055],[.072,.053,.136]);
  ell(foot,4,[0,-.065,.055],[.074,.020,.135]);
  ell(foot,8,[0,-.018,.085],[.045,.012,.075]);
 }
 // Shirt bib and stripes are modeled on the front.
 ell(chest,8,[-.11,.025,.13],[.035,.038,.007]);
 ell(chest,4,[.11,.025,.13],[.035,.011,.008]);
 const primitives=[];
 for(const [mat,g] of groups){
  primitives.push({attributes:{POSITION:accessor(g.p,'VEC3',5126,34962,true),NORMAL:accessor(g.n,'VEC3',5126,34962),JOINTS_0:accessor(g.j,'VEC4',5123,34962),WEIGHTS_0:accessor(g.weights,'VEC4',5126,34962)},indices:accessor(g.ix,'SCALAR',5123,34963),material:mat});
 }
 const ibm=accessor(offsets.flatMap(([x,y,z])=>[1,0,0,0,0,1,0,0,0,0,1,0,-x,-y,-z,1]),'MAT4');
 const animations=[];
 function animation(n,d,fn){
  const times=[0,d*.25,d*.5,d*.75,d],input=accessor(times,'SCALAR',5126,undefined,true),samplers=[],channels=[];
  for(const [j,axis,angles] of fn()){
   const output=accessor(angles.flatMap(a=>quat(axis,a)),'VEC4');
   const sampler=samplers.push({input,output,interpolation:'LINEAR'})-1;channels.push({sampler,target:{node:j,path:'rotation'}});
  }
  animations.push({name:n,samplers,channels});
 }
 const X=[1,0,0],Z=[0,0,1],Y=[0,1,0];
 animation('idle',2,()=>[[chest,Z,[0,.018,0,-.018,0]],[head,Y,[0,.035,0,-.035,0]],...limbs.map(l=>[l.arm,Z,[l.sign*.10,l.sign*.13,l.sign*.10,l.sign*.08,l.sign*.10]])]);
 animation('run',.64,()=>limbs.flatMap(l=>[[l.thigh,X,[-.65*l.sign,0,.65*l.sign,0,-.65*l.sign]],[l.shin,X,[.1,.60,.1,.60,.1]],[l.arm,X,[.65*l.sign,0,-.65*l.sign,0,.65*l.sign]],[l.fore,X,[-.8,-.9,-.8,-.9,-.8]]]));
 animation('punch',.42,()=>[[chest,Y,[0,-.4,.42,.15,0]],[limbs[1].arm,X,[-.65,-1.2,-1.58,-.8,0]],[limbs[1].fore,X,[-1.2,-1.2,-.12,-.9,0]],[limbs[0].fore,X,[-.9,-1,-1,-.8,0]]]);
 animation('kick',.55,()=>[[limbs[1].thigh,X,[0,.45,-1.35,-.65,0]],[limbs[1].shin,X,[0,1.05,.05,.18,0]],[chest,X,[0,-.16,.22,.1,0]],[limbs[0].arm,X,[0,-.5,.4,.1,0]]]);
 animation('celebrate',1.6,()=>{const style=num%3; return [[chest,Y,style===0?[0,.55,-.55,.55,0]:[0,.25,-.25,.25,0]],[head,Y,[0,.42,-.42,.42,0]],...limbs.flatMap(l=>[[l.arm,Z,style===1?[0,l.sign*1.9,l.sign*2.7,l.sign*1.9,0]:style===2?[0,l.sign*2.7,l.sign*1.2,l.sign*2.5,0]:[0,l.sign*1.5,l.sign*1.9,l.sign*1.5,0]],[l.fore,X,style===0?[0,-1.4,-1.8,-1.4,0]:[0,-.45,-.75,-.45,0]]])];});
 animation('block',.8,()=>limbs.flatMap(l=>[[l.arm,X,[-.8,-.9,-.8,-.9,-.8]],[l.fore,X,[-1.55,-1.65,-1.55,-1.65,-1.55]]]));
 animation('hit',.4,()=>[[spine,X,[0,-.38,-.2,.1,0]],[head,X,[0,-.4,-.2,.1,0]]]);
 animation('fall',.8,()=>[[hips,X,[0,-.5,-1.25,-1.5,-1.5]]]);
 const meshNode=nodes.push({name:'AthleteMesh',mesh:0,skin:0})-1;
 for(const n of nodes)if(n.children?.length===0)delete n.children;
 const doc={asset:{version:'2.0',generator:'Inkastarna original athlete generator'},scene:0,scenes:[{nodes:[hips,meshNode]}],nodes,meshes:[{primitives}],materials,skins:[{joints,skeleton:hips,inverseBindMatrices:ibm}],animations,accessors:acc,bufferViews:views,buffers:[{byteLength:bytes}]};
 const json=Buffer.from(JSON.stringify(doc));const jpad=Buffer.alloc((json.length+3)&~3,0x20);json.copy(jpad);
 const bin=Buffer.concat(chunks);const header=Buffer.alloc(12);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(12+8+jpad.length+8+bin.length,8);
 function chunkHeader(len,type){const b=Buffer.alloc(8);b.writeUInt32LE(len);b.writeUInt32LE(type,4);return b;}
 fs.writeFileSync(path.join(dest,name+'.glb'),Buffer.concat([header,chunkHeader(jpad.length,0x4e4f534a),jpad,chunkHeader(bin.length,0x004e4942),bin]));
}
console.log('Generated',roster.length,'original skinned GLB athletes (including alternate kits).');

