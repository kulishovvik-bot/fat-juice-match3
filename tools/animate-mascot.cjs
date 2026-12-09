// Rebuild: node tools/animate-mascot.cjs path/to/Meshy_AI_Muddy_Character_Turnaround_20261209_animate.glb
// No dependencies. Bone rotations are authored relative to this rig's rest pose.
const fs = require('fs');
const crypto = require('crypto');
const path = require('path');
const source = fs.readFileSync(process.argv[2]);
const gltf = JSON.parse(source.subarray(20, 20 + source.readUInt32LE(12)));
const binStart = 20 + source.readUInt32LE(12) + 8;
let bin = Buffer.from(source.subarray(binStart, binStart + gltf.buffers[0].byteLength));
const qmul = (a,b) => [a[3]*b[0]+a[0]*b[3]+a[1]*b[2]-a[2]*b[1],a[3]*b[1]-a[0]*b[2]+a[1]*b[3]+a[2]*b[0],a[3]*b[2]+a[0]*b[1]-a[1]*b[0]+a[2]*b[3],a[3]*b[3]-a[0]*b[0]-a[1]*b[1]-a[2]*b[2]];
const inv = q => [-q[0],-q[1],-q[2],q[3]];
const rotate = (q,v) => qmul(qmul(q,[...v,0]),inv(q)).slice(0,3);
const axis = (i,a) => [0,1,2].map(k=>k===i?Math.sin(a/2):0).concat(Math.cos(a/2));
function slerp(a,b,t) {
    let d=a.reduce((s,v,i)=>s+v*b[i],0);
    if(d<0){b=b.map(v=>-v);d=-d;}
    let r;
    if(d>0.9995) r=a.map((v,i)=>v+(b[i]-v)*t);
    else {const angle=Math.acos(Math.min(1,d));r=a.map((v,i)=>(v*Math.sin((1-t)*angle)+b[i]*Math.sin(t*angle))/Math.sin(angle));}
    const n=Math.hypot(...r);return r.map(v=>v/n);
}
const parent = [];
gltf.nodes.forEach((n,i)=>(n.children||[]).forEach(c=>parent[c]=i));
const rest = gltf.nodes.map(n=>({r:n.rotation||[0,0,0,1],t:n.translation||[0,0,0],s:n.scale||[1,1,1]}));
const restWorld = [];
function worldRot(i){return restWorld[i] ||= parent[i]===undefined?rest[i].r:qmul(worldRot(parent[i]),rest[i].r);}
gltf.nodes.forEach((_,i)=>worldRot(i));
const joints = gltf.skins[0].joints;
const names = Object.fromEntries(joints.map(i=>[gltf.nodes[i].name.replace('mixamorig:',''),i]));
const width = {SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16};
function readAccessor(i) {
    const a=gltf.accessors[i],v=gltf.bufferViews[a.bufferView];
    const bytes={5121:1,5123:2,5126:4}[a.componentType],w=width[a.type],out=[];
    if(!bytes||a.sparse)throw Error('Unsupported accessor');
    for(let k=0;k<a.count;k++){const row=[];for(let c=0;c<w;c++){const o=(v.byteOffset||0)+(a.byteOffset||0)+k*(v.byteStride||w*bytes)+c*bytes;row.push(a.componentType===5126?bin.readFloatLE(o):a.componentType===5123?bin.readUInt16LE(o):bin.readUInt8(o));}out.push(row);}
    return out;
}
function append(rows,type) {
    const flat=rows.flat(),buf=Buffer.alloc(flat.length*4);flat.forEach((v,i)=>buf.writeFloatLE(v,i*4));
    const pad=(4-bin.length%4)%4;bin=Buffer.concat([bin,Buffer.alloc(pad)]);
    const view=gltf.bufferViews.length;gltf.bufferViews.push({buffer:0,byteOffset:bin.length,byteLength:buf.length});bin=Buffer.concat([bin,buf]);
    const a={bufferView:view,componentType:5126,count:rows.length,type};
    if(type==='SCALAR'){a.min=[Math.min(...flat)];a.max=[Math.max(...flat)];}
    gltf.accessors.push(a);return gltf.accessors.length-1;
}
// Meshy assigned some trouser vertices to nearby fingers in the arms-down pose.
// Remove only arm-chain influences inside the lower-body silhouette; retain
// existing pelvis/leg weights and normalize. Hands outside this region survive.
const attrs=gltf.meshes[0].primitives[0].attributes;
// Read the embedded RGB/RGBA PNG without external packages. Texture evidence
// distinguishes fingertips touching the trousers from the grey cloth itself.
function readPng(bytes){
    let o=8,w,h,channels;const chunks=[];
    while(o<bytes.length){const n=bytes.readUInt32BE(o),type=bytes.toString('ascii',o+4,o+8),data=bytes.subarray(o+8,o+8+n);if(type==='IHDR'){w=data.readUInt32BE(0);h=data.readUInt32BE(4);channels=data[9]===2?3:data[9]===6?4:0;if(data[8]!==8||!channels||data[12])throw Error('Unsupported PNG format');}if(type==='IDAT')chunks.push(data);o+=12+n;}
    const raw=require('zlib').inflateSync(Buffer.concat(chunks)),pixels=Buffer.alloc(w*h*channels),stride=w*channels;
    const paeth=(a,b,c)=>{const p=a+b-c,pa=Math.abs(p-a),pb=Math.abs(p-b),pc=Math.abs(p-c);return pa<=pb&&pa<=pc?a:pb<=pc?b:c;};
    for(let y=0;y<h;y++){const f=raw[y*(stride+1)];for(let x=0;x<stride;x++){const i=y*stride+x,a=x>=channels?pixels[i-channels]:0,b=y?pixels[i-stride]:0,c=y&&x>=channels?pixels[i-stride-channels]:0;pixels[i]=(raw[y*(stride+1)+1+x]+(f===0?0:f===1?a:f===2?b:f===3?Math.floor((a+b)/2):paeth(a,b,c)))&255;}}
    return (u,v)=>{const x=Math.max(0,Math.min(w-1,Math.floor(u*w))),y=Math.max(0,Math.min(h-1,Math.floor(v*h))),i=(y*w+x)*channels;return [...pixels.subarray(i,i+3)];};
}
const baseTexture=gltf.materials[0].pbrMetallicRoughness.baseColorTexture.index;
const imageView=gltf.bufferViews[gltf.images[gltf.textures[baseTexture].source].bufferView];
const colorAt=readPng(bin.subarray(imageView.byteOffset,imageView.byteOffset+imageView.byteLength));
const texcoords=readAccessor(attrs.TEXCOORD_0);
const repairPositions=readAccessor(attrs.POSITION),repairIndices=readAccessor(attrs.JOINTS_0),repairWeights=readAccessor(attrs.WEIGHTS_0);
let repairedVertices=0;
for(let k=0;k<repairPositions.length;k++){
    const [x,y]=repairPositions[k];
    if(y>=1.08||Math.abs(x)> (y<1?0.36:0.34))continue;
    const [r,g,b]=colorAt(...texcoords[k]);
    if(y>=0.70&&r>g*1.12&&r>b*1.2&&r-g>12)continue;
    let changed=false;
    for(let c=0;c<4;c++){const name=gltf.nodes[joints[repairIndices[k][c]]].name;if(/Shoulder|Arm|Hand/.test(name)&&repairWeights[k][c]>0){repairWeights[k][c]=0;changed=true;}}
    if(!changed)continue;
    let total=repairWeights[k].reduce((a,b)=>a+b,0);
    if(total<0.001){repairIndices[k][0]=joints.indexOf(names[y>0.88?'Hips':x>0?'LeftUpLeg':'RightUpLeg']);repairWeights[k]=[1,0,0,0];total=1;}
    repairWeights[k]=repairWeights[k].map(v=>v/total);repairedVertices++;
}
const jointsView=gltf.bufferViews[gltf.accessors[attrs.JOINTS_0].bufferView];
for(let k=0;k<repairIndices.length;k++)for(let c=0;c<4;c++)bin.writeUInt8(repairIndices[k][c],jointsView.byteOffset+k*4+c);
attrs.WEIGHTS_0=append(repairWeights,'VEC4');
function track(anim,node,property,times,values,type){const input=append(times.map(t=>[t]),'SCALAR'),output=append(values,type);anim.channels.push({sampler:anim.samplers.length,target:{node,path:property}});anim.samplers.push({input,output,interpolation:'LINEAR'});}
const clonePose=()=>rest.map(p=>({r:p.r.slice(),t:p.t.slice(),s:p.s.slice()}));
function pose(name,t,duration){
    const p=clonePose(),u=t/duration,e=Math.sin(Math.PI*u)**2,beat=Math.sin(t*Math.PI*4),sway=Math.sin(t*Math.PI*2);
    // Axes in the rest parent's coordinate frame; preserve the imported bind rotations.
    function turn(bone,x=0,y=0,z=0){const i=names[bone],pq=restWorld[parent[i]]||[0,0,0,1];const dq=qmul(qmul(axis(2,z),axis(1,y)),axis(0,x));p[i].r=qmul(qmul(qmul(inv(pq),dq),pq),rest[i].r);}
    function arms(l,r){turn('LeftArm',0,0,l);turn('RightArm',0,0,-r);}
    turn('Spine',0.018*Math.sin(t*Math.PI),0,0.025*sway*e);
    turn('Head',0,0.045*sway*e,0);
    switch(name){
    case 'Idle':
        turn('Spine2',0.025*Math.sin(t*Math.PI),0,0.015*Math.sin(t*Math.PI/2));
        turn('Head',0.025*Math.sin(t*Math.PI/2),0.08*Math.sin(t*Math.PI/2),0);
        arms(0.035*Math.sin(t*Math.PI),0.035*Math.sin(t*Math.PI));break;
    case 'Greeting':
        arms(0.08*e,2.3*e);turn('RightForeArm',0.2*e,0,-0.25*e);
        turn('RightHand',0.12*e,0,0.45*Math.sin(t*11)*e);turn('Head',0,0,-0.1*e);break;
    case 'Happy':
        arms((0.55+0.25*beat)*e,(0.55-0.25*beat)*e);
        turn('Hips',0,0,0.09*sway*e);turn('LeftUpLeg',0.17*sway*e);turn('RightUpLeg',-0.17*sway*e);
        p[names.Hips].t[1]+=0.12*(1-Math.cos(t*Math.PI*4))*e;break;
    case 'Celebrate':
        arms((2.35+0.18*beat)*e,(2.35-0.18*beat)*e);
        turn('LeftForeArm',0,0,0.25*e);turn('RightForeArm',0,0,-0.25*e);
        turn('Spine2',-0.12*e,0.13*sway*e);p[names.Hips].t[1]+=0.10*(1-Math.cos(t*Math.PI*4))*e;break;
    case 'Super Combo': {
        const jump=Math.max(0,Math.sin((u-0.18)/0.64*Math.PI));
        const crouch=Math.sin(Math.PI*Math.min(1,u/0.18))**2*(u<0.18?1:0);
        arms(2.6*e,2.6*e);turn('Spine',-0.12*e);
        turn('LeftUpLeg',-0.3*crouch);turn('RightUpLeg',-0.3*crouch);
        turn('LeftLeg',0.55*crouch);turn('RightLeg',0.55*crouch);
        p[names.Hips].t[1]+=0.50*jump-0.07*crouch;break;}
    case 'Surprise':
        arms(0.95*e,0.95*e);turn('LeftForeArm',-1.0*e);turn('RightForeArm',-1.0*e);
        turn('Head',-0.22*e);turn('Spine',-0.10*e);break;
    case 'Sad':
        turn('Head',0.38*e);turn('Neck',0.12*e);turn('Spine2',0.16*e);
        turn('LeftShoulder',0,0,-0.12*e);turn('RightShoulder',0,0,0.12*e);arms(-0.15*e,-0.15*e);break;
    case 'Victory':
        arms((2.25+0.3*sway)*e,(2.25-0.3*sway)*e);turn('Hips',0,0.22*sway*e,0.08*beat*e);
        turn('LeftUpLeg',0.25*sway*e);turn('RightUpLeg',-0.25*sway*e);
        turn('LeftLeg',0.2*Math.max(0,sway)*e);turn('RightLeg',0.2*Math.max(0,-sway)*e);
        p[names.Hips].t[1]+=0.09*(1-Math.cos(t*Math.PI*4))*e;break;
    }
    return p;
}
const sequence=[['Idle',4],['Greeting',3.2],['Happy',3],['Celebrate',3.4],['Super Combo',3.6],['Surprise',2.4],['Sad',3.2],['Victory',4]];
const originalAnimations=gltf.animations;
gltf.animations=[];
for(const [name,duration] of sequence){
    const anim={name,channels:[],samplers:[]},count=Math.round(duration*30),times=Array.from({length:count+1},(_,i)=>i*duration/count),poses=times.map(t=>pose(name,t,duration));
    for(const i of joints){track(anim,i,'rotation',times,poses.map(p=>p[i].r),'VEC4');track(anim,i,'translation',times,poses.map(p=>p[i].t),'VEC3');track(anim,i,'scale',times,poses.map(p=>p[i].s),'VEC3');}
    gltf.animations.push(anim);
}
// Retain the supplied locomotion, but pin horizontal root travel to prevent drift.
for(const name of ['Walking','Running']){
    const anim=originalAnimations.find(a=>a.name===name);if(!anim)throw Error('Missing '+name);
    for(const ch of anim.channels){if(ch.target.node===names.Hips&&ch.target.path==='translation'){
        const sampler=anim.samplers[ch.sampler],values=readAccessor(sampler.output);
        for(const v of values){v[0]=rest[names.Hips].t[0];v[2]=rest[names.Hips].t[2];}
        sampler.output=append(values,'VEC3');
    }}
    gltf.animations.push(anim);
}
// CPU skin every vertex at 60 Hz and throughout every cross-fade. This includes
// limb deformation, unlike Mesh.get_aabb(), which only reports the rest mesh.
const animations=gltf.animations.map(a=>({name:a.name,channels:a.channels.map(c=>{const s=a.samplers[c.sampler];return {...c,times:readAccessor(s.input).flat(),values:readAccessor(s.output)};})}));
for(const a of animations)a.duration=Math.max(...a.channels.map(c=>c.times.at(-1)));
function sample(a,t){const p=clonePose();for(const c of a.channels){const ts=c.times;let hi=ts.findIndex(v=>v>=t);if(hi<0)hi=ts.length-1;const lo=Math.max(0,hi-1),f=hi===lo?0:(t-ts[lo])/(ts[hi]-ts[lo]);const v=c.target.path==='rotation'?slerp(c.values[lo],c.values[hi],f):c.values[lo].map((x,i)=>x+(c.values[hi][i]-x)*f);p[c.target.node][{rotation:'r',translation:'t',scale:'s'}[c.target.path]]=v;}return p;}
const primitive=gltf.meshes[0].primitives[0],positions=readAccessor(primitive.attributes.POSITION),weights=readAccessor(primitive.attributes.WEIGHTS_0),indices=readAccessor(primitive.attributes.JOINTS_0),ibm=readAccessor(gltf.skins[0].inverseBindMatrices);
const bindPoints=positions.map((v,k)=>indices[k].map((joint,c)=>{const m=ibm[joint];return [0,1,2].map(i=>m[i]*v[0]+m[4+i]*v[1]+m[8+i]*v[2]+m[12+i]);}));
const minimum=[Infinity,Infinity,Infinity],maximum=[-Infinity,-Infinity,-Infinity];let samples=0;
function include(p,collect=false){
    const collected=[];
    const worlds=[];
    function world(i){if(worlds[i])return worlds[i];const n=p[i];if(n.s.some(v=>Math.abs(v-1)>0.0001))throw Error('Unexpected nonunit bone scale');if(parent[i]===undefined)return worlds[i]={r:n.r,t:n.t};const par=world(parent[i]);return worlds[i]={r:qmul(par.r,n.r),t:rotate(par.r,n.t).map((v,k)=>v+par.t[k])};}
    const w=joints.map(world);
    for(let k=0;k<positions.length;k++){const v=[0,0,0];for(let c=0;c<4;c++){if(!weights[k][c])continue;const b=w[indices[k][c]],r=rotate(b.r,bindPoints[k][c]);for(let d=0;d<3;d++)v[d]+=(r[d]+b.t[d])*weights[k][c];}for(let d=0;d<3;d++){if(!Number.isFinite(v[d]))throw Error('Invalid skinned position');minimum[d]=Math.min(minimum[d],v[d]);maximum[d]=Math.max(maximum[d],v[d]);}}
    if(collect){for(let k=0;k<positions.length;k++){const v=[0,0,0];for(let c=0;c<4;c++){const b=w[indices[k][c]],r=rotate(b.r,bindPoints[k][c]);for(let d=0;d<3;d++)v[d]+=(r[d]+b.t[d])*weights[k][c];}collected.push(v);}}
    samples++;return collected;
}
if(process.env.AUDIT_RIG){const deformed=include(sample(animations[3],1.7),true),triangles=readAccessor(primitive.indices).flat(),bad=[];for(let i=0;i<triangles.length;i+=3){const t=triangles.slice(i,i+3);let stretch=0;for(let c=0;c<3;c++){const a=t[c],b=t[(c+1)%3];stretch=Math.max(stretch,Math.hypot(...deformed[a].map((v,d)=>v-deformed[b][d]))-Math.hypot(...positions[a].map((v,d)=>v-positions[b][d])));}if(stretch>.2)bad.push({stretch,vertices:t.map(k=>({k,p:positions[k],rgb:colorAt(...texcoords[k]),weights:indices[k].map((j,c)=>[gltf.nodes[joints[j]].name,weights[k][c]])}))});}bad.sort((a,b)=>b.stretch-a.stretch);console.log(JSON.stringify(bad.slice(0,8),null,2));process.exit();}
include(clonePose());
for(let i=0;i<animations.length;i++){
    const a=animations[i],next=animations[(i+1)%animations.length];
    for(let t=0;t<a.duration+1/60;t+=1/60)include(sample(a,Math.min(t,a.duration)));
    // Fade starts at the end of one-shot clips; looped walk/run retain their phase.
    for(let k=0;k<=24;k++){const t=k/24*0.35,f=k/24,p=sample(a,Math.max(0,a.duration-0.35+t)),q=sample(next,Math.min(t,next.duration));include(p.map((n,j)=>({r:slerp(n.r,q[j].r,f),t:n.t.map((v,d)=>v+(q[j].t[d]-v)*f),s:[1,1,1]})));}
}
const margin=0.12;
const report={source_sha256:crypto.createHash('sha256').update(source).digest('hex'),bones:joints.length,vertices:positions.length,repaired_vertices:repairedVertices,samples,blend_seconds:0.35,animation_bounds:{position:minimum.map(v=>v-margin),size:maximum.map((v,i)=>v-minimum[i]+2*margin)},clips:animations.map(a=>({name:a.name,seconds:a.duration,tracks:a.channels.length}))};
fs.writeFileSync(path.join(__dirname,'../mascot/animation_bounds.gd'),'# Generated by tools/animate-mascot.cjs; includes deformation and cross-fades.\nextends RefCounted\nconst ENVELOPE := AABB(Vector3('+report.animation_bounds.position.join(', ')+'), Vector3('+report.animation_bounds.size.join(', ')+'))\n');
gltf.buffers[0].byteLength=bin.length;
let json=Buffer.from(JSON.stringify(gltf));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)]);bin=Buffer.concat([bin,Buffer.alloc((4-bin.length%4)%4)]);
const header=Buffer.alloc(12),jh=Buffer.alloc(8),bh=Buffer.alloc(8);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+bin.length,8);jh.writeUInt32LE(json.length);jh.writeUInt32LE(0x4e4f534a,4);bh.writeUInt32LE(bin.length);bh.writeUInt32LE(0x004e4942,4);
const root=path.join(__dirname,'..');fs.writeFileSync(path.join(root,'mascot/character.glb'),Buffer.concat([header,jh,json,bh,bin]));fs.writeFileSync(path.join(root,'mascot/animation_manifest.json'),JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify(report,null,2));
