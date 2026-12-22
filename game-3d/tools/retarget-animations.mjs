import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { MeshoptDecoder } from 'meshoptimizer/decoder';
await MeshoptDecoder.ready;

const folder=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../assets/animation-source');
const identity=[0,0,0,1];
const inverse=([x,y,z,w])=>[-x,-y,-z,w];
const multiply=([a,b,c,d],[x,y,z,w])=>[
 d*x+a*w+b*z-c*y,d*y-a*z+b*w+c*x,d*z+a*y-b*x+c*w,d*w-a*x-b*y-c*z
];
const normalize=q=>{const n=Math.hypot(...q)||1;return q.map(v=>v/n);};
export { identity, inverse, multiply, normalize, clipNames };
export function readClip(name) {
 const b=fs.readFileSync(path.join(folder,name+'.glb'));
 const length=b.readUInt32LE(12);
 const doc=JSON.parse(b.toString('utf8',20,20+length)), bin=b.subarray(28+length);
 const decoded=doc.bufferViews.map(v=>{
  const ext=v.extensions?.EXT_meshopt_compression;
  if(!ext)return bin.subarray(v.byteOffset??0,(v.byteOffset??0)+v.byteLength);
  const target=new Uint8Array(ext.count*ext.byteStride);
  const start=ext.byteOffset??0;
  MeshoptDecoder.decodeGltfBuffer(target,ext.count,ext.byteStride,bin.subarray(start,start+ext.byteLength),ext.mode,ext.filter);
  return Buffer.from(target);
 });
 function values(index) {
  const a=doc.accessors[index],v=doc.bufferViews[a.bufferView];
  if(a.componentType!==5126&&a.componentType!==5122)throw new Error('Unsupported animation component');
  const size={SCALAR:1,VEC4:4}[a.type];
  const width=a.componentType===5126?4:2;
  const step=v.byteStride??size*width;
  return Array.from({length:a.count},(_,i)=>Array.from({length:size},(_,k)=>{
   const offset=(a.byteOffset??0)+i*step+k*width;
   return width===4?decoded[a.bufferView].readFloatLE(offset):Math.max(-1,decoded[a.bufferView].readInt16LE(offset)/32767);
  }));
 }
 const animation=doc.animations[0], tracks=new Map(), parent=new Map();
 doc.nodes.forEach((n,i)=>(n.children??[]).forEach(c=>parent.set(c,i)));
 for(const c of animation.channels) {
  if(c.target.path!=='rotation')continue;
  const s=animation.samplers[c.sampler],times=values(s.input).flat(),rotations=values(s.output);
  tracks.set(c.target.node,{times,rotations});
 }
 function sample(i,t) {
  const track=tracks.get(i);
  if(!track)return doc.nodes[i].rotation??identity;
  const {times,rotations}=track;
  let k=0;
  while(k+1<times.length&&times[k+1]<t)k++;
  if(k+1===times.length||t<=times[k])return normalize(rotations[k]);
  const f=(t-times[k])/(times[k+1]-times[k]), a=rotations[k], b=rotations[k+1];
  const sign=a.reduce((s,v,j)=>s+v*b[j],0)<0?-1:1;
  return normalize(a.map((v,j)=>v*(1-f)+b[j]*sign*f));
 }
 const names=new Map(doc.nodes.map((n,i)=>[n.name,i]));
 const duration=Math.max(...[...tracks.values()].map(t=>t.times.at(-1)));
 const rest=i=>doc.nodes[i].rotation??identity;
 const restGlobal=i=>parent.has(i)?multiply(restGlobal(parent.get(i)),rest(i)):rest(i);
 return {sample,rest,restGlobal,parent,names,duration};
}
const clipNames={idle:'idle-a',run:'jog',punch:'fighting-right-jab',hook:'melee-hook',
 kick:'kick-roundhouse',block:'defend',dodge:'dodge-back',hit:'hit-head',celebrate:'victory'};
