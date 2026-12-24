// Records ../music.js into one seamless loop per chamber key, because Apple TV has no Web Audio.
// Needs macOS and Chrome. Run again after changing music.js: node render-music.mjs
import {createServer} from 'node:http';
import {readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs';
import {spawn,execFileSync} from 'node:child_process';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const here=import.meta.dirname,tmp=mkdtempSync(join(tmpdir(),'tomb-')),KEYS=[45,48,43,50],RATE=44100;
const record=async(i,key,RATE)=>{
  const SECTION=128*60/92/4,ac=new OfflineAudioContext(1,Math.ceil((9*SECTION+1)*RATE),RATE),band=tombBand(ac);
  band.bus.gain.value=1.8;band.play(1,key,false);
  for(let t=.5;t<9*SECTION;t+=.5)ac.suspend(t).then(()=>{band.play(t+1,key,false);ac.resume()});
  const all=(await ac.startRendering()).getChannelData(0);
  // Drop the drumless first section, then blend the end into the moment before the start.
  const from=Math.round(SECTION*RATE),n=Math.round(8*SECTION*RATE),fade=Math.round(.03*RATE),out=all.slice(from,from+n);
  for(let k=0;k<fade;k++){const a=k/fade;out[n-fade+k]=out[n-fade+k]*(1-a)+all[from-fade+k]*a}
  await fetch('/done?'+i,{method:'POST',body:out});
};
const page=`<script>${readFileSync(join(here,'../music.js'),'utf8')};const record=${record};${KEYS.map((k,i)=>`record(${i},${k},${RATE})`).join(';')}</script>`;
let left=KEYS.length;
const server=createServer((req,res)=>{
  if(req.method!=='POST')return res.setHeader('content-type','text/html').end(req.url==='/'?page:'');
  const i=req.url.split('?')[1],parts=[];
  req.on('data',d=>parts.push(d)).on('end',()=>{res.end();
    const pcm=Buffer.concat(parts),head=Buffer.alloc(44),wav=join(tmp,i+'.wav');
    head.write('RIFF');head.writeUInt32LE(36+pcm.length,4);head.write('WAVEfmt ',8);head.writeUInt32LE(16,16);head.writeUInt16LE(3,20);head.writeUInt16LE(1,22);
    head.writeUInt32LE(RATE,24);head.writeUInt32LE(RATE*4,28);head.writeUInt16LE(4,32);head.writeUInt16LE(32,34);head.write('data',36);head.writeUInt32LE(pcm.length,40);
    writeFileSync(wav,Buffer.concat([head,pcm]));
    execFileSync('afconvert',['-f','m4af','-d','aac','-b','96000',wav,join(here,`ScarabThief/music${i}.m4a`)]);
    const f=new Float32Array(pcm.buffer.slice(pcm.byteOffset,pcm.byteOffset+pcm.length));let peak=0,sum=0,jump=0;for(let k=0;k<f.length;k++){peak=Math.max(peak,Math.abs(f[k]));sum+=f[k]**2}
    console.log(`music${i}: ${(f.length/RATE).toFixed(1)} s, peak ${peak.toFixed(2)}, rms ${Math.sqrt(sum/f.length).toFixed(3)}, seam ${Math.abs(f[0]-f.at(-1)).toFixed(4)}`);
    if(--left===0){chrome.kill();server.close()}});
}).listen(0,'127.0.0.1',()=>{chrome=spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless','--no-first-run',`--user-data-dir=${join(tmp,'chrome')}`,`http://127.0.0.1:${server.address().port}/`],{stdio:'ignore'});
  chrome.on('exit',()=>setTimeout(()=>{rmSync(tmp,{recursive:true,force:true,maxRetries:5});process.exit(left?1:0)},500))});
let chrome;
