// Simulate both Plymouth scripts. VM tests cover the actual parser and framebuffer.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const theme = read('packages/prismos-branding/files/plymouth/prismos/prismos.script');
const preview = read('boot/prism/prism.script');
const block = script => script.slice(script.indexOf('# Prism greeting.'), script.indexOf('\n}',script.indexOf('fun draw_greeting'))+2);
assert.equal(block(preview),block(theme));
const noop = () => {};
for (const script of [theme, preview]) {
    for (const height of [720,1080,1440,2160]) {
        const handlers = {};
        const visited = new Set();
        const windows = {GetWidth:()=>height*16/9, GetHeight:()=>height,
            GetX:()=>0, GetY:()=>0, SetBackgroundBottomColor:noop, SetBackgroundTopColor:noop};
        function Image(name) {
            if (!visited.has(name) && !name.includes('/')) {
                assert.equal(read('boot/prism/'+name).slice(1,4),'PNG');
                visited.add(name);
            }
            return {Scale(w,h) {
                assert(w>0 && h>0);
                return {name,w,h};
            }};
        }
        Image.Text = text => ({text, GetWidth:()=>200});
        const context = {
            Window:windows, Image, waves:[], bullets:[], placed:[], placed_x:[], placed_y:[],
            scales:[], dirs:[], placed_file:[], NULL:null,
            Math:{Int:Math.trunc, Max:Math.max, Min:Math.min, Abs:Math.abs, Sin:Math.sin, Cos:Math.cos, Pi:Math.PI},
            Sprite:()=>({SetOpacity(value){this.opacity=Number(value)},SetPosition:noop,
                SetX:noop, SetY:noop, SetZ:noop, SetImage(image){this.image=image}}),
            Plymouth:new Proxy({GetMode:()=> 'boot', GetCapslockState:()=>false},
                {get:(obj,name)=>obj[name] ?? (fn=>{handlers[name]=fn})})
        };
        context.global = context;
        runInNewContext('String.prototype.SubString=String.prototype.substring;\n'+
            script.replace(/^#.*|^ +#.*/gm,'').replaceAll('fun ','function '),context);
        const frames = new Set();
        handlers.SetBootProgressFunction(0,.4);
        for(let i=0;i<360;i++) {
            handlers.SetRefreshFunction();
            frames.add(context.wrist.image.name);
        }
        assert(frames.size>=14);
        assert.equal(context.portrait.opacity,1);
        handlers.SetBootProgressFunction(8,1);
        handlers.SetRefreshFunction();
        assert.equal(context.spectrum.image.w,context.px(340));
        handlers.SetDisplayPasswordFunction('Unlock',4);
        for(let i=0;i<25;i++) handlers.SetRefreshFunction();
        if(script===theme) {
            assert.equal(context.portrait.opacity,0);
            assert.equal(context.wrist.opacity,0);
            assert.equal(context.bullets[3].opacity,1);
            assert.equal(context.bullets[4].opacity,0);
            handlers.SetDisplayNormalFunction();
            handlers.SetUpdateStatusFunction('sysroot.mount');
            for(let i=0;i<50;i++) handlers.SetRefreshFunction();
            assert.equal(context.portrait.opacity,1);
            assert.equal(context.field.opacity,0);
        } else {
            assert.equal(context.label.image.text,'Unlock ****');
        }
    }
}
console.log('Boot greeting, progress and unlock passed at four resolutions');
