import {mkdirSync,writeFileSync} from 'node:fs';
import {crc32,deflateSync} from 'node:zlib';
import {join} from 'node:path';
const dir=process.argv[2];
if(!dir) throw Error('Pass a staging directory');
mkdirSync(join(dir,'icons'),{recursive:true});
function u32(n){const b=Buffer.alloc(4); b.writeUInt32BE(n);return b}
function chunk(type,bytes){
  const data=Buffer.concat([Buffer.from(type),bytes]);
  return Buffer.concat([u32(bytes.length),data,u32(crc32(data))]);
}
function png(name,w,h,pixel,samples=1){
  const raw=Buffer.alloc((w*4+1)*h);
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const c=[0,0,0,0];
    for(let i=0;i<samples;i++)for(let j=0;j<samples;j++){
      const p=pixel(x+(i+.5)/samples,y+(j+.5)/samples);
      if(p) for(let k=0;k<4;k++)c[k]+=p[k]??255;
    }
    raw.set(c.map(v=>Math.round(v/samples**2)),y*(4*w+1)+1+x*4);
  }
  writeFileSync(join(dir,name+'.png'),Buffer.concat([
    Buffer.from('89504e470d0a1a0a','hex'),
    chunk('IHDR',Buffer.concat([u32(w),u32(h),Buffer.from([8,6,0,0,0])])),
    chunk('IDAT',deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]));
}
png('sky',1280,720,(x,y)=>{
  const glow=(a,b,r)=>Math.exp(-(((x-a)/r)**2+((y-b)/r)**2));
  const a=glow(245,0,360), b=glow(1050,790,320), c=glow(640,365,240);
  return [5+21*a+44*b+14*c,7+32*a+18*b+11*c,14+66*a+30*b+33*c];
});
const white=[247,250,255];
function mark(x,y){
  if(x>4&&x<15&&y>9+(x-4)*.48&&y<44-(x-4)*.54)return white;
  if(x>4&&x<40&&y>Math.abs(x-18)*.5+1&&y<8+(x-4)*.5&&y<10+(40-x)*.5)return white;
  if(x>16&&x<40&&y>11+(40-x)*.5&&y<21+(40-x)*.5)return white;
  if(x>22&&x<38&&y>34&&y<38)return [210,253,48];
}
png('mark',44,44,mark,4);
const radius=(x,y,r)=>Math.hypot(Math.max(0,Math.abs(x)-r),Math.max(0,Math.abs(y)-r));
for(const name of ['prism','console','rescue']){
  png('icons/'+name,112,112,(x,y)=>{
    const u=x-56,v=y-56,d=radius(u,v,29),t=y/112;
    if(d>27)return;
    if(name==='prism')return mark(u*.7+22,v*.7+22)||
      (d>26?[94,113,155]:[12+54*(1-t)**3,16+57*(1-t)**3,30+69*(1-t)**3]);
    if(name==='console'){
      if((Math.abs(Math.abs(v)+u+8)<5&&u< -4&&u> -27)||(u>=0&&u<26&&v>13&&v<20))return white;
      return [95-79*t,189-96*t,255-49*t];
    }
    const r=Math.hypot(u,v);
    if((r>23&&r<28&&!(u< -13&&v<0&&v> -15))||
       (u>=-30&&u< -13&&v>=-20&&v< -2&&(u< -25||v> -7))||
       (Math.abs(u)<2.5&&v>=-16&&v<=1)||(u>=-1&&u<=13&&Math.abs(v-u*.65)<3))return white;
    return [170-86*t,140-92*t,255-58*t];
  },4);
}
for(const [ix,h] of ['w','','e'].entries())for(const [iy,v] of ['n','','s'].entries()){
  const coord=(i,x)=>i===1?0:i===0?x-66:x+32;
  png('focus_'+((v+h)||'c'),ix===1?1:34,iy===1?1:34,(x,y)=>{
    const d=radius(coord(ix,x),coord(iy,y),32);
    if(d<=34)return d>32?[139,170,255]:[23,27,49];
  },4);
}
