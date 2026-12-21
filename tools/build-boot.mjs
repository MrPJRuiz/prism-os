// Regenerate the checked-in sprites with Node and @napi-rs/canvas.
// Only the small wrist area changes during a wave. All coordinates below
// are on the approved 1920 x 1080 preview, exported at double resolution.
import { createRequire } from 'node:module';
import fs from 'node:fs';
const {createCanvas, loadImage, Path2D} = createRequire(import.meta.url)('@napi-rs/canvas');
const output = new URL('../boot/prism/', import.meta.url);
const c = createCanvas(3840, 2160), g = c.getContext('2d');
g.scale(2, 2);
function save(name, x, y, width, height) {
    const tile = createCanvas(width * 2, height * 2);
    tile.getContext('2d').drawImage(c, -2 * x, -2 * y);
    fs.writeFileSync(new URL(name + '.png', output), tile.toBuffer('image/png'));
}
function path(d,col){g.fillStyle=col;g.fill(new Path2D(d))}
function hand(angle,im){
g.save()
g.translate(1015,309);g.rotate(angle);g.translate(-1015,-309)
g.globalCompositeOperation='lighten'
g.clip(new Path2D('M965 180 H1110 V320 H1034 L1029 318 Q1024 321 1016 316 Q1003 312 1001 303 L985 303 L965 300Z'))
g.drawImage(im,965,180,145,140,965,180,145,140)
g.restore()
}
function title(){
g.save();g.translate(785,795);g.scale(1.18,1.18);g.transform(1,0,-.13,1,0,0)
let f=g.createLinearGradient(0,0,0,39);f.addColorStop(0,'#ffffff');f.addColorStop(.59,'#e9faff');f.addColorStop(.61,'#b6d8ff');f.addColorStop(1,'#91caff')
let letters=['M0 38V0H30L38 8V18L30 26H11L15 19H28L31 16V10L28 7H7V34Z','M47 38V0H77L85 8V17L77 25H73L87 38H76L56 19H75L78 16V10L75 7H54V38Z','M95 38V0H102V38Z','M150 0L146 7H121L118 10V15H142L150 23V31L143 38H110L114 31H140L143 28V22H119L111 15V7L118 0Z','M159 38V0H166L182 20L198 0H205V38H198V12L182 32L166 12V38Z','M228 0H253L261 8V30L253 38H228L220 30V8Z M231 7L227 11V27L231 31H250L254 27V11L250 7Z','M308 0L304 7H279L276 10V15H300L308 23V31L301 38H268L272 31H298L301 28V22H277L269 15V7L276 0Z']
letters.forEach((d,i)=>{path(d,i>4?'#91dbff':f)})
g.restore()
}

const im = await loadImage(fs.readFileSync(new URL('../assets/artwork/prism-greeting.png', import.meta.url)));
const art = createCanvas(1254,1254), b = art.getContext('2d');
b.drawImage(im,0,0);
b.fillStyle = 'black';
b.fill(new Path2D('M955 170H1120V319L1032 319L1029 317Q1024 320 1016 315Q1003 311 1001 302L955 302Z'));
for (let i = 0; i <= 16; i++) {
    g.fillStyle = 'black';
    g.fillRect(0,0,1920,1080);
    g.save();
    g.translate(652,108);
    g.scale(.51,.51);
    g.drawImage(art,0,0);
    if (i === 0) {
        g.save();
        g.resetTransform();
        titleAtFullScale();
        save('greeting',660,90,600,780);
        g.restore();
    }
    hand((i-12)*.045,im);
    g.restore();
    save('wave-'+i,1128,192,120,84);
}
function titleAtFullScale() {
    g.scale(2,2);
    title();
}
g.fillStyle='#202331';
g.fillRect(756,894,408,4);
save('track',756,894,408,4);
const spectrum=g.createLinearGradient(756,0,1164,0);
['#648aff','#65eaff','#b69cff','#f79adb','#dbff00'].forEach((v,j)=>spectrum.addColorStop(j/4,v));
g.fillStyle=spectrum;
g.fillRect(756,894,408,4);
save('light',756,894,408,4);
g.fillStyle='black';
g.fillRect(0,0,16,16);
save('blink',0,0,16,16);
