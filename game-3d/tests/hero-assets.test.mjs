import { test } from 'node:test';
import assert from 'node:assert/strict';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NodeIO } from '@gltf-transform/core';

const folder=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../assets/heroes');
const clips=['idle','run','punch','hook','kick','block','dodge','hit','celebrate','fall','grapple','grabbed',
  'jump','jumpkick','slam','slammed','trip','tripped','headbutt','headbutt_turn','uppercut','backfist','nelson','nelsoned','toss','tossed'];
const materials=['Skin','FaceSkin','Blush','Lid','EyeWhite','Iris','Pupil','Mouth',
  'Hair','HairLight','Brow','Kit','KitPanel','KitTrim','Shorts','Socks','Boot','Sole','Wrap','WrapTrim'];
const io=new NodeIO();
for(const variant of ['parted','buzzed','bearded','long','buns','slickback','shaved','capbeard','longbeard','shortpart','shortbeard']) {
  test(variant+' has a valid skinned cartoon rig and combat clips',async()=>{
    const root=(await io.read(path.join(folder,variant+'.glb'))).getRoot();
    assert.equal(root.listSkins().length,1);
    const skin=root.listSkins()[0], joints=skin.listJoints();
    assert.ok(joints.length>=60);
    assert.equal(skin.getInverseBindMatrices().getCount(),joints.length);
    assert.ok(joints.some(n=>n.getName()==='Head'));
    assert.deepEqual(root.listAnimations().map(a=>a.getName()).sort(),[...clips].sort());
    const used=new Set();
    for(const node of root.listNodes()) {
      const mesh=node.getMesh();
      if(!mesh) continue;
      assert.equal(node.getSkin(),skin);
      for(const p of mesh.listPrimitives()) {
        used.add(p.getMaterial().getName());
        const pos=p.getAttribute('POSITION').getArray(), normal=p.getAttribute('NORMAL').getArray();
        const joint=p.getAttribute('JOINTS_0').getArray(), weight=p.getAttribute('WEIGHTS_0').getArray();
        const ix=p.getIndices().getArray(), count=pos.length/3;
        assert.equal(normal.length,pos.length);
        assert.equal(joint.length,count*4);
        assert.equal(weight.length,count*4);
        assert.ok(pos.every(Number.isFinite) && normal.every(Number.isFinite));
        assert.ok(ix.length%3===0 && ix.every(i=>i<count));
        assert.ok(joint.every(i=>i<joints.length));
        for(let i=0;i<weight.length;i+=4) {
          assert.ok(Math.abs(weight[i]+weight[i+1]+weight[i+2]+weight[i+3]-1)<.001);
        }
      }
    }
    const expected=variant==='shaved' ? materials.filter(m=>m!=='Hair' && m!=='HairLight') : variant==='buzzed' ? materials.filter(m=>m!=='HairLight') : materials;
    assert.ok(expected.every(m=>used.has(m)),'all intended surfaces are present');
    if(variant==='shortbeard') assert.ok(used.has('Beard') && used.has('BeardLight'));
    for(const animation of root.listAnimations()) for(const channel of animation.listChannels()) {
      assert.ok(joints.includes(channel.getTargetNode()));
      const sampler=channel.getSampler(), times=sampler.getInput().getArray(), q=sampler.getOutput().getArray();
      assert.equal(times[0],0);
      assert.ok(times.every((v,i)=>i===0||v>times[i-1]));
      assert.equal(q.length,times.length*4);
      for(let i=0;i<q.length;i+=4) assert.ok(Math.abs(Math.hypot(...q.subarray(i,i+4))-1)<.001);
    }
  });
}
