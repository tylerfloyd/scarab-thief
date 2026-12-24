// Draws the layered app icon and top shelf pictures from ../art.js. Needs Chrome: node render-icon.mjs
import {execFileSync} from 'node:child_process';
import {mkdirSync,readFileSync,rmSync,writeFileSync,mkdtempSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const here=import.meta.dirname,cat=join(here,'ScarabThief/Assets.xcassets'),tmp=mkdtempSync(join(tmpdir(),'icon-'));
const LAYERS=['Front','Middle','Back'],info={author:'xcode',version:1};
const draw=(jobs)=>jobs.map(({w,h,layers})=>{
  const c=document.createElement('canvas');c.width=w;c.height=h;g=c.getContext('2d');const u=h/240,cx=w/2;
  if(layers.includes('Back')){
    const s=g.createLinearGradient(0,0,0,h);s.addColorStop(0,'#f2703f');s.addColorStop(.75,'#ffd487');g.fillStyle=s;g.fillRect(0,0,w,h);
    for(const[x,half,top]of[[cx-150*u,130*u,96*u],[cx+165*u,120*u,112*u]]){
      const tri=(col,...p)=>{g.fillStyle=col;g.beginPath();p.forEach(([a,b],i)=>i?g.lineTo(a,b):g.moveTo(a,b));g.fill()};
      tri('#d9804a',[x-half,205*u],[x,top],[x+half,205*u]);tri('#b9623a',[x,top],[x+half*.3,205*u],[x+half,205*u])}
    g.fillStyle='#e3ae64';g.fillRect(0,204*u,w,h);g.fillStyle='#ffe0a0';g.fillRect(0,204*u,w,5*u)}
  if(layers.includes('Middle')){g.fillStyle='#fff0c2';g.beginPath();g.arc(cx,112*u,84*u,0,7);g.fill()}
  if(layers.includes('Front')){g.save();g.translate(cx,112*u);g.scale(3.9*u,3.9*u);TOMB.gold(0,0);g.restore()}
  return c.toDataURL()});
const save=(dir,json,files={})=>{mkdirSync(dir,{recursive:true});writeFileSync(join(dir,'Contents.json'),JSON.stringify({...json,info},null,2)+'\n');for(const f in files)writeFileSync(join(dir,f),files[f])};
const jobs=[];
for(const[w,h]of[[400,240],[800,480],[1280,768]])for(const l of LAYERS)jobs.push({w,h,layers:[l]});
for(const[w,h]of[[1920,720],[3840,1440],[2320,720],[4640,1440]])jobs.push({w,h,layers:LAYERS});
writeFileSync(join(tmp,'i.html'),`<body><script>const CALM=false;</script><script>${readFileSync(join(here,'../art.js'),'utf8')}</script><script>const out=(${draw})(${JSON.stringify(jobs)});document.body.textContent=out.join('\\n')</script>`);
const dom=execFileSync('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless','--no-first-run',`--user-data-dir=${join(tmp,'chrome')}`,'--dump-dom','file://'+join(tmp,'i.html')],{maxBuffer:2**28,stdio:['ignore','pipe','ignore'],timeout:60000}).toString();
const png=[...dom.matchAll(/data:image\/png;base64,([A-Za-z0-9+/=]+)/g)].map(m=>Buffer.from(m[1],'base64'));
if(png.length!==jobs.length)throw Error(`drew ${png.length} of ${jobs.length}`);
rmSync(tmp,{recursive:true,force:true,maxRetries:5});
const brand=join(cat,'App Icon & Top Shelf Image.brandassets'),img=(scales)=>({images:scales.map((_,i)=>({filename:`${i+1}x.png`,idiom:'tv',scale:`${i+1}x`}))});
const files=scales=>Object.fromEntries(scales.map((b,i)=>[`${i+1}x.png`,b]));
save(cat,{});
save(brand,{assets:[['App Icon - App Store.imagestack','primary-app-icon','1280x768'],['App Icon.imagestack','primary-app-icon','400x240'],['Top Shelf Image Wide.imageset','top-shelf-image-wide','2320x720'],['Top Shelf Image.imageset','top-shelf-image','1920x720']].map(([filename,role,size])=>({filename,idiom:'tv',role,size}))});
const stack=(name,pick)=>{const d=join(brand,name);save(d,{layers:LAYERS.map(l=>({filename:l+'.imagestacklayer'}))});
  LAYERS.forEach((l,i)=>{const s=pick(i);save(join(d,l+'.imagestacklayer'),{});save(join(d,l+'.imagestacklayer/Content.imageset'),img(s),files(s))})};
stack('App Icon.imagestack',i=>[png[i],png[3+i]]);
stack('App Icon - App Store.imagestack',i=>[png[6+i]]);
save(join(brand,'Top Shelf Image.imageset'),img([0,1]),files(png.slice(9,11)));
save(join(brand,'Top Shelf Image Wide.imageset'),img([0,1]),files(png.slice(11,13)));
