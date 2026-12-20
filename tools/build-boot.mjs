/* Build four registered Plymouth layers from the approved RGB concept. */
import { readFileSync, writeFileSync } from 'node:fs';
import { deflateSync, inflateSync, crc32 } from 'node:zlib';
import assert from 'node:assert/strict';
const file = path => new URL('../'+path,import.meta.url);
const source=readFileSync(file('assets/artwork/prism-city.png'));
const W=1672,H=941;
assert.equal(source.readUInt32BE(16),W);
assert.equal(source.readUInt32BE(20),H);
assert.equal(source.subarray(24,29).toString('hex'),'0802000000');
const parts=[];
for(let i=8;i<source.length;){
  const n=source.readUInt32BE(i), chunk=source.subarray(i+4,i+8+n);
  assert.equal(crc32(chunk),source.readUInt32BE(i+8+n));
  if(chunk.toString('ascii',0,4)==='IDAT') parts.push(chunk.subarray(4));
  i+=12+n;
}
const raw=inflateSync(Buffer.concat(parts)), stride=3*W+1;
assert.equal(raw.length,stride*H);
for(let y=0;y<H;y++){
  const f=raw[y*stride];
  assert(f<=4);
  for(let j=1;j<stride;j++){
    const i=y*stride+j,a=j>3?raw[i-3]:0,b=y?raw[i-stride]:0,c=y&&j>3?raw[i-stride-3]:0;
    const pa=Math.abs(b-c),pb=Math.abs(a-c),pc=Math.abs(a+b-2*c);
    const pred=pa<=pb&&pa<=pc?a:pb<=pc?b:c;
    raw[i]+=f===0?0:f===1?a:f===2?b:f===3?(a+b)>>1:pred;
  }
}
function chunk(tag,data){
  const buf=Buffer.alloc(data.length+12);
  buf.writeUInt32BE(data.length); buf.write(tag,4);data.copy(buf,8);
  buf.writeUInt32BE(crc32(buf.subarray(4,-4)),buf.length-4);
  return buf;
}
function save(name,w,h,pixel){
  const head=Buffer.from(source.subarray(16,29));
  head.writeUInt32BE(w);head.writeUInt32BE(h,4);
  const body=Buffer.alloc((3*w+1)*h);
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const rgb=pixel(x,y);
    for(let k=0;k<3;k++)body[y*(3*w+1)+1+3*x+k]=Math.max(0,Math.min(255,Math.round(rgb[k])));
  }
  const png=Buffer.concat([source.subarray(0,8),chunk('IHDR',head),chunk('IDAT',deflateSync(body)),chunk('IEND',Buffer.alloc(0))]);
  const out=file('boot/prism/'+name+'.png');
  if(process.argv.includes('--check'))assert(readFileSync(out).equals(png),name);
  else writeFileSync(out,png);
}
const clamp=t=>Math.max(0,Math.min(1,t));
const mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*clamp(t));
const sky={
  sunrise:[[49,66,151],[247,118,113],[255,220,134]],
  sunset:[[40,15,104],[204,42,114],[255,119,35]],
  night:[[2,4,26],[10,18,64],[43,58,129]]
};
function render(stage,x,y){
  const i=(160+y)*stride+1+3*(580+x);
  const rgb=Array.from(raw.subarray(i,i+3)),[r,g,b]=rgb;
  const edge=Math.min((y-96)*.574-Math.abs(x-256),373-y);
  if(edge<=0||stage==='day')return rgb;
  const night=stage==='night', dawn=stage==='sunrise', t=(y-96)/277;
  const [top,mid,low]=sky[stage];
  let color=t<.65?mix(top,mid,t/.65):mix(mid,low,(t-.65)/.35);
  const cloud=clamp((r-12)/233);
  color=mix(color,night?[81,111,185]:dawn?[255,243,203]:[255,169,100],cloud*(night?.45:.88));
  const d=Math.hypot(x-(dawn?206:320),y-(dawn?308:316));
  if(!night)color=mix(color,[255,249,188],.85*Math.exp(-d/34)+clamp(10-d));
  if(night && cloud<.28 && ((x*193+y*139+x*y*7)%397===1))color=[194,226,255];
  // Preserve the original skyline, including fine antennas and lit windows.
  const buildings=y<248?0:clamp((212-b)/65);
  let city=rgb.map((v,k)=>v*(night?.38:.62)+[9,5,12][k]);
  if(g>109 && b<g*.92)city=mix(city,[255,221,126],night?1:.6);
  else if(night && y>314 && b<115 && x%5<2 && y%6<2 && (x*y)%17<6)city=[248,186,95];
  return mix(rgb,mix(color,city,buildings),edge/2);
}
for(const stage of ['sunrise','day','sunset','night']) save(stage,512,512,(x,y)=>render(stage,x,y));
save('track',4,4,()=>[39,45,70]);
save('light',4,4,()=>[139,218,255]);
