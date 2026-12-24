// Plays the engine packed inside index.html: every run the bot wins must win again when replayed.
import fs from 'fs';import {lab} from './lab.mjs';
const page=fs.readFileSync('index.html','utf8'),packed=page.match(/const WASM="([^"]+)"/)?.[1];
if(packed!==fs.readFileSync('out/tomb.wasm').toString('base64'))throw Error('index.html does not contain out/tomb.wasm');
const L=await lab(30);let won=0,tried=0;
for(const d of[0,20,40,60,80,100])for(let s=1;s<=5;s++){tried++;const seed=s*104729+d;L.carve(seed,d);const r=L.hunt();if(!r)continue;
  L.carve(seed,d);for(let i=0;i<r.path.length*12;i++)L.x.t_tick(L.P.w,900,r.path[i/12|0]);
  const w=L.I(L.P.w,900);if(w[1]!==1||w[0]!==r.ticks)throw Error(`replay differs: seed ${seed}, difficulty ${d}`);won++}
console.log(`bot won ${won} of ${tried}, every win replayed exactly`);
// The same with a cursed scarab, and with sand where it suits the chamber.
let sandy=0;for(let s=1;s<=12;s++){const seed=s*7919,d=s*5;L.carve(seed,d,2);const r=L.hunt();if(!r)continue;const fill=L.fill(seed,d,6,r);if(fill)sandy++;
  L.carve(seed,d,fill?6:2,fill);for(let i=0;i<r.path.length*12;i++)L.x.t_tick(L.P.w,900,r.path[i/12|0]);if(L.I(L.P.w,900)[1]!==1)throw Error(`twisted replay lost: seed ${seed}, difficulty ${d}`)}
// And with each kind of mummy.
for(const k of[8,16,24,32,33]){let n=0;for(let s=1;s<=4;s++){const seed=s*6101+k,d=s*18;L.carve(seed,d,k);const r=L.hunt();if(!r)continue;L.carve(seed,d,k);for(let i=0;i<r.path.length*12;i++)L.x.t_tick(L.P.w,900,r.path[i/12|0]);if(L.I(L.P.w,900)[1]!==1)throw Error(`replay lost: twist ${k}, seed ${seed}`);n++}if(!n)throw Error(`the bot never beat twist ${k}`)}
console.log(`twisted chambers replayed, ${sandy} with sand`);if(!sandy)throw Error('no chamber suits sand');
if(won<tried/2)throw Error('the bot wins too few chambers');
