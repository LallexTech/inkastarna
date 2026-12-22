import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const folder = path.join(root,'assets/players');
const clips = ['idle','run','punch','kick','celebrate','block','hit','fall'];
const filenames = fs.readdirSync(folder).filter(n=>n.endsWith('.glb'));
test('all ten roster athletes plus both Frigolito kit variants exist',()=>{
 assert.deepEqual(filenames.sort(),['ahmet','alexander','chrille','frigolito-blue','frigolito-red','hampus','henrik','jesper','joel','roger','teddy','tony'].map(n=>n+'.glb').sort());
});
function parse(file){
 const b=fs.readFileSync(path.join(folder,file));
 assert.equal(b.toString('ascii',0,4),'glTF');assert.equal(b.readUInt32LE(4),2);assert.equal(b.readUInt32LE(8),b.length);
 const jl=b.readUInt32LE(12);assert.equal(b.readUInt32LE(16),0x4e4f534a);
 const j=JSON.parse(b.toString('utf8',20,20+jl));
 const bl=b.readUInt32LE(20+jl);assert.equal(b.readUInt32LE(24+jl),0x004e4942);
 const bin=b.subarray(28+jl);
 assert.equal(bl,bin.length);assert.equal(j.buffers[0].byteLength,bin.length);
 return {j,bin};
}
for(const file of filenames){
 test(file+' : valid skin, geometry and eight animations',()=>{
  const {j,bin}=parse(file);
  const widths={SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16};
  const sizes={5126:4,5123:2,5125:4};
  function values(i){
   const a=j.accessors[i],v=j.bufferViews[a.bufferView],size=sizes[a.componentType];
   assert.ok(v.byteOffset%4===0);
   assert.ok(v.byteOffset+v.byteLength<=bin.length);
   const length=a.count*widths[a.type];
   assert.ok(length*size<=v.byteLength);
   return Array.from({length},(_,i)=>{
    const at=v.byteOffset+(a.byteOffset??0)+i*size;
    return a.componentType===5126?bin.readFloatLE(at):a.componentType===5123?bin.readUInt16LE(at):bin.readUInt32LE(at);
   });
  }
  assert.equal(j.skins.length,1);
  const skin=j.skins[0];assert.equal(skin.joints.length,16);
  assert.equal(j.accessors[skin.inverseBindMatrices].count,skin.joints.length);
  assert.equal(j.nodes.filter(n=>n.skin===0).length,1);
  assert.ok(j.nodes.some(n=>n.name==='Head'));
  for(const a of j.accessors.keys()) assert.ok(values(a).every(Number.isFinite));
  for(const p of j.meshes[0].primitives){
   const position=values(p.attributes.POSITION);
   const joint=values(p.attributes.JOINTS_0),weight=values(p.attributes.WEIGHTS_0);
   assert.equal(joint.length/4,position.length/3);assert.equal(weight.length,joint.length);
   assert.ok(joint.every(i=>i<skin.joints.length));
   for(let i=0;i<weight.length;i+=4)assert.ok(Math.abs(weight.slice(i,i+4).reduce((a,b)=>a+b,0)-1)<1e-5);
   const indices=values(p.indices);assert.ok(indices.every(i=>i<position.length/3));assert.equal(indices.length%3,0);
  }
  assert.deepEqual(j.animations.map(a=>a.name).sort(),[...clips].sort());
  for(const animation of j.animations)for(const channel of animation.channels){
   assert.ok(skin.joints.includes(channel.target.node));
   const sampler=animation.samplers[channel.sampler],times=values(sampler.input),rotations=values(sampler.output);
   assert.equal(times[0],0);assert.ok(times.every((t,i)=>i===0||t>times[i-1]));
   assert.equal(rotations.length,times.length*4);
   for(let i=0;i<rotations.length;i+=4)assert.ok(Math.abs(Math.hypot(...rotations.slice(i,i+4))-1)<1e-5);
  }
 });
}
test('Tony has a very light blond material and taller rig',()=>{
 const t=parse('tony.glb').j, a=parse('alexander.glb').j;
 const blond=t.materials[1].pbrMetallicRoughness.baseColorFactor;
 assert.ok(blond[0]>.95&&blond[1]>.9&&blond[2]>.5);
 assert.ok(t.nodes[0].translation[1]>a.nodes[0].translation[1]);
});
test('Godot project references the correct main scene and single-threaded Web preset',()=>{
 const project=fs.readFileSync(path.join(root,'project.godot'),'utf8');
 const preset=fs.readFileSync(path.join(root,'export_presets.cfg'),'utf8');
 assert.match(project,/run\/main_scene="res:\/\/scenes\/match.tscn"/);
 assert.match(project,/renderer\/rendering_method="gl_compatibility"/);
 assert.match(preset,/variant\/thread_support=false/);
 assert.match(preset,/export_path="..\/public\/fight-club\/index.html"/);
 for(const script of fs.readdirSync(path.join(root,'scripts')))assert.ok(fs.statSync(path.join(root,'scripts',script)).size>0);
});
