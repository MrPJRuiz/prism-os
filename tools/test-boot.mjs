// Exercise the arithmetic and callbacks with mock sprites. This does not
// validate the Plymouth parser, renderer, or initramfs integration.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';
const read=path=>readFileSync(new URL('../boot/'+path,import.meta.url),'utf8');
const script=read('prism/prism.script').replaceAll('fun ','function ');
const html=read('preview.html');
const noop=()=>{};
for(const height of [1080,1440,2160]){
  const assets=new Set();
  function Image(name){
    assets.add(name);
    assert.equal(read('prism/'+name).slice(1,4),'PNG');
    return {Scale(w,h){assert(w>0 && h>0);return {w,h}}};
  }
  Image.Text=text=>({text,GetWidth:()=>200});
  const handlers={};
  const context={
    Window:{GetX:()=>0,GetY:()=>0,GetWidth:()=>height*16/9,GetHeight:()=>height,
      SetBackgroundTopColor:noop,SetBackgroundBottomColor:noop},
    Math:{Int:Math.trunc},Image,
    Sprite:image=>({image,opacity:1,SetPosition(x,y,z){this.position=[x,y,z]},
      SetOpacity(value){this.opacity=value},SetImage(value){this.image=value}}),
    Plymouth:new Proxy({},{get:(_,name)=>callback=>{handlers[name]=callback}})
  };
  context.global=context;
  runInNewContext(script,context);
  assert.equal(assets.size,6);
  const images=Array.from({length:4},()=>({style:{}}));
  const preview={window:{},document:{images,querySelector:()=>({style:{}})}};
  runInNewContext(html.split('<script>')[1].split('</script>')[0],preview);
  for(const p of [0,.18,.32,.48,.64,.79,.94,1]){
    handlers.SetBootProgressFunction(0,p);
    for(let frame=0;frame<60;frame++)handlers.SetRefreshFunction();
    assert.equal(context.shown,p);
    preview.render(p);
    for(const [i,name] of ['day','dusk','night'].entries()){
      assert(Math.abs(context[name].opacity-images[i+1].style.opacity)<1e-6);
    }
  }
  handlers.SetBootProgressFunction(0,.1);
  handlers.SetRefreshFunction();
  assert.equal(context.shown,1);
  assert.equal(context.bar.image.w,context.width);
  handlers.SetDisplayPasswordFunction('Unlock',4);
  assert.equal(context.label.image.text,'Unlock ****');
  handlers.SetDisplayNormalFunction();
  assert.equal(context.label.opacity,0);
  console.log(height+'p simulation passed');
}
