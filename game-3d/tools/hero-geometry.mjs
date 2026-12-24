// Geometry is authored in the source rig's bind-pose coordinates.
const clamp = x => Math.max(0, Math.min(1, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const sub = (a, b) => a.map((v, i) => v - b[i]);
const cross = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
const unit = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); };

function sculpt([x, y, z]) {
  const leg = (1 - smooth(.94, 1.12, y)) * smooth(.10, .22, y);
  const side = Math.sign(x) || 1;
  x = side * .115 + (x - side * .115) * (1 + .38 * leg);
  z = -.05 + (z + .05) * (1 + .32 * leg);
  const torso = smooth(.95, 1.16, y) * (1 - smooth(1.48, 1.60, y)) * (1 - smooth(.19, .36, Math.abs(x)));
  x *= 1 + .22 * torso;
  z = -.035 + (z + .035) * (1 + .25 * torso);
  const arm = smooth(.24, .38, Math.abs(x)) * (1 - smooth(.69, .76, Math.abs(x))) * (1 - smooth(1.53, 1.60, y));
  y = 1.46 + (y - 1.46) * (1 + .55 * arm);
  z = -.07 + (z + .07) * (1 + .58 * arm);
  return [x, y, z];
}
function blendVertex(a, b, t) {
  const weights = new Map();
  for (const [v, f] of [[a, 1-t], [b, t]]) for (let k=0;k<4;k++) {
    weights.set(v.j[k], (weights.get(v.j[k]) ?? 0) + v.w[k] * f);
  }
  const pairs = [...weights].sort((a,b)=>b[1]-a[1]).slice(0,4);
  while (pairs.length < 4) pairs.push([0,0]);
  const sum = pairs.reduce((s,p)=>s+p[1],0) || 1;
  return { p:mix(a.p,b.p,t), n:unit(mix(a.n,b.n,t)), uv:mix(a.uv,b.uv,t),
    j:pairs.map(p=>p[0]), w:pairs.map(p=>p[1]/sum) };
}
function split(poly, plane) {
  const distance = v => plane[0]*v.p[0]+plane[1]*v.p[1]+plane[2]*v.p[2]+plane[3];
  const ds = poly.map(distance);
  if (ds.every(d=>d>=-1e-7) || ds.every(d=>d<=1e-7)) return [poly];
  const positive=[], negative=[];
  for (let i=0;i<poly.length;i++) {
    const a=poly[i], b=poly[(i+1)%poly.length], da=ds[i], db=ds[(i+1)%poly.length];
    if (da>=-1e-7) positive.push(a);
    if (da<=1e-7) negative.push(a);
    if ((da>1e-7 && db< -1e-7) || (da< -1e-7 && db>1e-7)) {
      const v=blendVertex(a,b,da/(da-db)); positive.push(v); negative.push(v);
    }
  }
  return [positive,negative].filter(p=>p.length>=3);
}
function clothing([x,y,z]) {
  const ax=Math.abs(x);
  if (y<.15 || y>1.565 || ax>.72) return null;
  if (y<.45) return (y>.39 && y<.42) ? 'trim' : 'socks';
  if (y>=.70 && y<1.035) return ax>.17 ? 'trim' : 'shorts';
  if (y>=1.035 && y<1.54 && ax<.235) {
    const neckline = z>-.015 ? 1.43+.4*ax : (ax<.095 ? 1.50 : 1.54);
    if (y>neckline) return 'skin';
    if (y>neckline-.016 || (ax>.205 && y>1.32) || y<1.075) return 'trim';
    const stripe=y-.55*x-1.29;
    if (stripe>-.045 && stripe<.045 && z>-.015) return stripe<-.033 ? 'trim' : 'panel';
    return 'kit';
  }
  return 'skin';
}
export function prepareSculptedBody(doc, mats) {
  const root=doc.getRoot(), buffer=root.listBuffers()[0], meshes=root.listMeshes();
  for (const node of root.listNodes()) if (node.getName()==='Eyebrows' || node.getName()==='Eyes') node.setMesh(null);
  meshes[0].dispose(); meshes[1].dispose();
  const mesh=meshes[2], original=mesh.listPrimitives()[0], attrs={};
  for (const [key, name, size] of [['p','POSITION',3],['n','NORMAL',3],['uv','TEXCOORD_0',2],['j','JOINTS_0',4],['w','WEIGHTS_0',4]]) {
    const data=original.getAttribute(name).getArray();
    attrs[key]=Array.from({length:data.length/size},(_,i)=>Array.from(data.slice(i*size,(i+1)*size)));
  }
  const vertices=attrs.p.map((p,i)=>({p,n:attrs.n[i],uv:attrs.uv[i],j:attrs.j[i],w:attrs.w[i]}));
  const planes=[
    ...[.15,.39,.42,.45,.70,1.035,1.075,1.32,1.50,1.54,1.565].map(y=>[0,1,0,-y]),
    ...[.095,.17,.205,.235,.72].flatMap(x=>[[1,0,0,-x],[1,0,0,x]]),
    [0,0,1,.015],
    ...[-1,1].flatMap(s=>[0,-.016].map(d=>[-s*.4,1,0,-1.43-d])),
    ...[-.045,-.033,.045].map(d=>[-.55,1,0,-1.29-d]),
  ];
  const groups=new Map();
  const indices=original.getIndices().getArray();
  for(let i=0;i<indices.length;i+=3) {
    let polys=[[vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]]]];
    for (const plane of planes) polys=polys.flatMap(p=>split(p,plane));
    for(const poly of polys) {
      const center=[0,1,2].map(k=>poly.reduce((s,v)=>s+v.p[k],0)/poly.length);
      const key=clothing(center);
      if(!key) continue;
      if(!groups.has(key)) groups.set(key,{p:[],n:[],uv:[],j:[],w:[],ix:[]});
      const g=groups.get(key), start=g.p.length/3;
      for (const v of poly) {
        g.p.push(...sculpt(v.p)); g.n.push(...v.n); g.uv.push(...v.uv); g.j.push(...v.j); g.w.push(...v.w);
      }
      for(let k=1;k+1<poly.length;k++) g.ix.push(start,start+k,start+k+1);
    }
  }
  mesh.removePrimitive(original);
  const acc=(name,type,array)=>doc.createAccessor(name).setType(type).setArray(array).setBuffer(buffer);
  for(const [key,g] of groups) {
    const p=doc.createPrimitive().setMaterial(mats[key])
      .setIndices(acc(key+' indices','SCALAR',new Uint32Array(g.ix)))
      .setAttribute('POSITION',acc(key+' position','VEC3',new Float32Array(g.p)))
      .setAttribute('NORMAL',acc(key+' normal','VEC3',new Float32Array(g.n)))
      .setAttribute('TEXCOORD_0',acc(key+' uv','VEC2',new Float32Array(g.uv)))
      .setAttribute('JOINTS_0',acc(key+' joints','VEC4',new Uint16Array(g.j)))
      .setAttribute('WEIGHTS_0',acc(key+' weights','VEC4',new Float32Array(g.w)));
    mesh.addPrimitive(p);
  }
  original.dispose();
}

// Each piece is rigidly skinned to a joint, and shares the source skeleton.
export function addCartoonDetails(doc, mats, variant) {
  const root=doc.getRoot(), skin=root.listSkins()[0], buffer=root.listBuffers()[0];
  const joints=skin.listJoints(), parent=root.listNodes().find(n=>n.getName()==='Armature');
  const jointIndices=new Map(joints.map((n,i)=>[n.getName(),i]));
  const batches=new Map();
  function geometry(material,joint,points,triangles) {
    const index=jointIndices.get(joint);
    if(index===undefined) throw new Error('Missing detail joint '+joint);
    if(!batches.has(material)) batches.set(material,{material,p:[],n:[],ix:[],j:[]});
    const b=batches.get(material), start=b.p.length/3, normals=points.map(()=>[0,0,0]);
    for(let i=0;i<triangles.length;i+=3) {
      const [a,c,d]=triangles.slice(i,i+3);
      const n=cross(sub(points[c],points[a]),sub(points[d],points[a]));
      for(const v of [a,c,d]) for(let k=0;k<3;k++) normals[v][k]+=n[k];
    }
    b.p.push(...points.flat()); b.n.push(...normals.map(unit).flat()); b.ix.push(...triangles.map(i=>i+start));
    for(let i=0;i<points.length;i++) b.j.push(index,0,0,0);
  }
  function rings(material,joint,rows,segments=32) {
    const pts=rows.flat(), ix=[];
    for(let r=0;r<rows.length-1;r++) for(let i=0;i<segments;i++) {
      const a=r*segments+i,b=r*segments+(i+1)%segments,c=a+segments,d=b+segments;
      ix.push(a,b,c,b,d,c);
    }
    geometry(material,joint,pts,ix);
  }
  function ellipsoid(material,joint,center,radii,tilt=0,yaw=0) {
    const rows=[], co=Math.cos(tilt), si=Math.sin(tilt), cy=Math.cos(yaw), syaw=Math.sin(yaw);
    const ringsCount=Math.max(...radii)>.14?10:6, segments=Math.max(...radii)>.14?16:12;
    for(let i=0;i<=ringsCount;i++) {
      const phi=Math.PI*(.001+.998*i/ringsCount), sy=Math.cos(phi), r=Math.sin(phi), row=[];
      for(let j=0;j<segments;j++) {
        const a=2*Math.PI*j/segments, x=radii[0]*r*Math.cos(a), y=radii[1]*sy, z=radii[2]*r*Math.sin(a);
        const tx=co*x-si*y;
        row.push([center[0]+cy*tx+syaw*z,center[1]+si*x+co*y,center[2]-syaw*tx+cy*z]);
      }
      rows.push(row);
    }
    rings(material,joint,rows,segments);
  }
  function bezier(points,t) {
    const s=1-t;
    return [0,1,2].map(k=>s*s*s*points[0][k]+3*s*s*t*points[1][k]+3*s*t*t*points[2][k]+t*t*t*points[3][k]);
  }
  function lock(material,joint,points,width,depth,axis=[1,0,0]) {
    const rows=[];
    const steps=12, sides=8;
    for(let i=0;i<=steps;i++) {
      const t=i/steps, c=bezier(points,t), tangent=unit(sub(bezier(points,Math.min(1,t+.001)),bezier(points,Math.max(0,t-.001))));
      const u=unit(sub(axis,tangent.map(v=>v*axis.reduce((s,x,k)=>s+x*tangent[k],0))));
      const v=unit(cross(tangent,u)), f=Math.max(.006,Math.pow(Math.sin(Math.PI*(.12+.88*t)),.72));
      const row=[];
      for(let j=0;j<sides;j++) {
        const a=2*Math.PI*j/sides;
        row.push(c.map((x,k)=>x+u[k]*width*f*Math.cos(a)+v[k]*depth*f*Math.sin(a)));
      }
      rows.push(row);
    }
    // The local frame follows the curve.
    const pts=rows.flat(), ix=[];
    for(let r=0;r<rows.length-1;r++) for(let i=0;i<sides;i++) {
      const a=r*sides+i,b=r*sides+(i+1)%sides,c=a+sides,d=b+sides;
      ix.push(a,b,c,b,d,c);
    }
    geometry(material,joint,pts,ix);
  }
  const head='Head';
  const profile=[
    [1.50,.025,.045,.015],[1.53,.105,.112,.015],[1.58,.152,.151,.012],
    [1.64,.191,.177,.008],[1.70,.222,.196,.006],[1.77,.237,.204,.004],
    [1.84,.231,.200,.003],[1.91,.213,.183,-.005],[1.97,.167,.145,-.012],
    [2.01,.095,.086,-.015],[2.025,.012,.012,-.015],
  ];
  function profileAt(t) {
    const i=Math.min(profile.length-2,Math.floor(t)), f=t-i;
    const p0=profile[Math.max(0,i-1)],p1=profile[i],p2=profile[i+1],p3=profile[Math.min(profile.length-1,i+2)];
    return p1.map((v,k)=>.5*((2*v)+(-p0[k]+p2[k])*f+(2*p0[k]-5*v+4*p2[k]-p3[k])*f*f+(-p0[k]+3*v-3*p2[k]+p3[k])*f*f*f));
  }
  const headRows=[];
  for(let i=0;i<=36;i++) {
    const [y,rx,rz,zc]=profileAt((profile.length-1)*i/36), row=[];
    for(let j=0;j<36;j++) {
      const a=2*Math.PI*j/36, cs=Math.cos(a), sn=Math.sin(a);
      row.push([rx*Math.sign(cs)*Math.pow(Math.abs(cs),.88),y,zc+rz*Math.sign(sn)*Math.pow(Math.abs(sn),.88)]);
    }
    headRows.push(row);
  }
  // Head rings run bottom to top, matching the outward winding of the ellipsoids.
  const hp=headRows.flat(), hi=[];
  for(let r=0;r<headRows.length-1;r++) for(let i=0;i<36;i++) {
    const a=r*36+i,b=r*36+(i+1)%36,c=a+36,d=b+36;
    hi.push(a,c,b,b,c,d);
  }
  geometry('face',head,hp,hi);
  for(const s of [-1,1]) {
    ellipsoid('face',head,[s*.231,1.755,-.006],[.057,.079,.043],s*-.13);
    ellipsoid('blush',head,[s*.263,1.756,.022],[.027,.049,.019],s*-.13);
    ellipsoid('lid',head,[s*.096,1.806,.187],[.075,.052,.022],s*.10,s*.23);
    ellipsoid('white',head,[s*.096,1.804,.193],[.069,.043,.023],s*.10,s*.23);
    ellipsoid('iris',head,[s*.090,1.804,.214],[.030,.034,.008],0,s*.14);
    ellipsoid('pupil',head,[s*.090,1.804,.221],[.016,.023,.005],0,s*.14);
    ellipsoid('white',head,[s*.090-.008,1.817,.226],[.006,.007,.003]);
    lock('brow',head,[[s*.024,1.849,.211],[s*.073,1.864,.218],[s*.142,1.891,.190],[s*.187,1.867,.145]],.025,.018,[0,1,0]);
  }
  ellipsoid('face',head,[0,1.744,.207],[.052,.043,.063]);
  for(const s of [-1,1]) ellipsoid('blush',head,[s*.036,1.730,.222],[.024,.018,.024]);
  function faceZ(x,y) {
    let i=0; while(i<profile.length-2 && profile[i+1][0]<y) i++;
    const a=profile[i],b=profile[i+1],f=clamp((y-a[0])/(b[0]-a[0]));
    const [,rx,rz,zc]=mix(a,b,f);
    return zc+rz*Math.pow(Math.max(0,1-Math.pow(Math.abs(x)/rx,2/.88)),.88/2);
  }
  for(const [mat,teeth] of [['mouth',false],['white',true]]) {
    const pts=[],ix=[];
    for(let i=0;i<=24;i++) {
      const u=-1+2*i/24,x=.106*u,top=1.656+.032*u*u,full=1-u*u;
      const y1=top-(teeth?.004:0)*full, y2=top-(teeth?.018:.039)*full;
      for(const y of [y1,y2]) pts.push([x,y,faceZ(x,y)+.015+(teeth?.005:0)]);
      if(i<24) {const a=i*2;ix.push(a,a+1,a+2,a+1,a+3,a+2);}
    }
    geometry(mat,head,pts,ix);
  }
  if(!['shaved','capbeard','longbeard','shortpart','shortbeard'].includes(variant)) {
  ellipsoid('hair',head,[0,1.962,-.038],[.228,.145,.207]);
  ellipsoid('hair',head,[0,1.86,-.126],[.217,.195,.119]);
  if(variant==='slickback') {
    // Combed locks sweep from the hairline toward the nape.
    for(let i=0;i<7;i++) {
      const x=-.18+i*.06, arc=1-Math.abs(x)/.24;
      const path=[[x,1.94,.145],[x-.025,2.08+arc*.045,.13],[x-.035,2.13,-.10],[x-.02,1.96,-.225]];
      lock('hair',head,path,.047,.049);
      if(i%2===0) lock('hairLight',head,path.map(p=>[p[0]-.008,p[1]+.023,p[2]]),.006,.005);
    }
  } else if(variant!=='buzzed') {
    const tufts=[
      [[-.19,1.93,.105],[-.25,2.02,.15],[-.22,2.14,.11],[-.16,2.18,.025],.068,.064],
      [[-.13,1.93,.15],[-.19,2.07,.20],[-.12,2.21,.13],[-.045,2.245,.025],.095,.073],
      [[-.04,1.93,.16],[-.12,2.08,.22],[-.01,2.24,.13],[.075,2.275,.015],.105,.078],
      [[.065,1.94,.15],[.018,2.07,.20],[.12,2.20,.12],[.19,2.23,-.005],.095,.072],
      [[.155,1.94,.11],[.14,2.04,.16],[.21,2.13,.08],[.24,2.16,-.035],.073,.063],
    ];
    for(let i=0;i<tufts.length;i++) {
      const [a,b,c,d,w,h]=tufts[i];
      lock('hair',head,[a,b,c,d],w,h);
      if(i===1 || i===2 || i===3) {
        const shift=p=>[p[0]-.009,p[1]+.003,p[2]+.025];
        lock('hairLight',head,[shift(a),shift(b),shift(c),d],.007,.006);
      }
    }
  }
  if(variant==='bearded') {
    ellipsoid('hair',head,[0,1.558,.057],[.108,.050,.105]);
    for(const s of [-1,1]) lock('hair',head,[[s*.195,1.73,.062],[s*.17,1.66,.102],[s*.13,1.59,.131],[s*.067,1.555,.14]],.025,.027,[1,0,0]);
  }
  if(variant==='long' || variant==='buns') {
    ellipsoid('hair',head,[0,1.78,-.158],[.216,.255,.095]);
    if(variant==='buns') for(const s of [-1,1]) ellipsoid('hair',head,[s*.174,2.035,-.126],[.089,.091,.087]);
  }
  }
  if(variant==='shortpart' || variant==='shortbeard') {
    ellipsoid('hair',head,[0,1.973,-.035],[.225,.112,.202]);
    ellipsoid('hair',head,[0,1.86,-.143],[.212,.177,.09]);
    for(let i=0;i<8;i++) {
      const x=-.19+i*.052, lift=1-Math.abs(x)/.25;
      const path=[[x,1.944,.143],[x-.03,2.025+lift*.025,.11],[x-.07,2.06,-.07],[x-.07,1.973,-.18]];
      lock('hair',head,path,.041,.035);
      if(i%2===0) lock('hairLight',head,path.map(p=>[p[0],p[1]+.014,p[2]+.01]),.004,.003);
    }
  }
  if(variant==='capbeard' || variant==='longbeard' || variant==='shortbeard') {
    // A fitted beard follows the jaw surface, leaving the smile clear.
    const pts=[], ix=[], rows=9, columns=32;
    function beardPoint(u,t) {
      const bottom=1.515+.043*Math.pow(Math.abs(u),1.5);
      const top=1.629+.12*Math.pow(Math.abs(u),2);
      const y=bottom+(top-bottom)*t;
      let i=0; while(i<profile.length-2 && profile[i+1][0]<y) i++;
      const a=profile[i],b=profile[i+1],f=clamp((y-a[0])/(b[0]-a[0]));
      const rx=mix(a,b,f)[1], x=u*rx*.985;
      return [x,y,faceZ(x,y)+.008];
    }
    for(let r=0;r<=rows;r++) for(let c=0;c<=columns;c++) {
      pts.push(beardPoint(-1+2*c/columns,r/rows));
      if(r<rows && c<columns) {
        const a=r*(columns+1)+c,b=a+1,d=a+columns+1,e=d+1;
        ix.push(a,b,d,b,e,d);
      }
    }
    geometry(variant==='shortbeard'?'beard':'hair',head,pts,ix);
    for(let i=0;i<9;i++) {
      const u=-.78+i*.195;
      const path=[.92,.68,.38,.12].map(t=>beardPoint(u*(.88+.12*t),t));
      lock(variant==='shortbeard'?'beardLight':'hairLight',head,path,.004,.003,[1,0,0]);
    }
    if(variant==='longbeard') {
      ellipsoid('hair',head,[0,1.49,.115],[.147,.13,.087]);
      for(let i=0;i<7;i++) {
        const x=(i-3)*.035, end=1.30+Math.abs(i-3)*.027;
        const path=[[x,1.57,.14],[x*1.1,1.49,.20],[x*.75,1.40,.17],[x*.6,end,.14]];
        lock('hair',head,path,.038,.035);
        if(i%2===0) lock('hairLight',head,path.map(p=>[p[0],p[1],p[2]+.025]),.005,.004);
      }
    }
  }
  for(const s of [-1,1]) {
    const side=s>0?'l':'r', hand='hand_'+side, fore='lowerarm_'+side, foot='foot_'+side;
    ellipsoid('face',hand,[s*.824,1.455,-.070],[.115,.102,.127]);
    for(let i=0;i<4;i++) {
      const z=-.158+i*.058, x=.888-.012*Math.abs(i-1);
      ellipsoid('face',hand,[s*x,1.483,z],[.058,.064,.039]);
    }
    ellipsoid('face',hand,[s*.805,1.426,.032],[.074,.052,.050],s*.25);
    for(const [x,r,mat] of [[.615,.095,'wrap'],[.636,.100,'wrapTrim'],[.660,.103,'wrap'],[.684,.105,'wrap'],[.706,.100,'wrapTrim']]) {
      const rows=[];
      for(const dx of [-.013,.013]) {
        const row=[];
        for(let i=0;i<24;i++) {
          const a=2*Math.PI*i/24;
          row.push([s*(x+dx),1.46+r*Math.cos(a),-.07+r*1.14*Math.sin(a)]);
        }
        rows.push(row);
      }
      rings(mat,fore,rows,24);
    }
    const fx=s*.115;
    ellipsoid('sole',foot,[fx,.035,-.004],[.112,.045,.211]);
    ellipsoid('boot',foot,[fx,.092,-.002],[.106,.084,.195]);
    ellipsoid('boot',foot,[fx,.130,-.078],[.089,.089,.092]);
    for(let i=0;i<3;i++) {
      const z=.012+i*.036, y=.168-i*.011;
      ellipsoid('trim',foot,[fx,y,z],[.065,.009,.012]);
    }
  }
  const acc=(name,type,array)=>doc.createAccessor(name).setType(type).setArray(array).setBuffer(buffer);
  const mesh=doc.createMesh('Cartoon details');
  for(const b of batches.values()) {
    const count=b.p.length/3, ws=new Float32Array(count*4);
    for(let i=0;i<count;i++) ws[i*4]=1;
    const primitive=doc.createPrimitive().setMaterial(mats[b.material])
      .setIndices(acc('detail indices','SCALAR',new Uint32Array(b.ix)))
      .setAttribute('POSITION',acc('detail positions','VEC3',new Float32Array(b.p)))
      .setAttribute('NORMAL',acc('detail normals','VEC3',new Float32Array(b.n)))
      .setAttribute('JOINTS_0',acc('detail joints','VEC4',new Uint16Array(b.j)))
      .setAttribute('WEIGHTS_0',acc('detail weights','VEC4',ws));
    mesh.addPrimitive(primitive);
  }
  parent.addChild(doc.createNode('Cartoon details').setMesh(mesh).setSkin(skin));
}
