// Prints the web build's fingerprint. The app prints its own when launched with -fingerprint.
import {lab} from '../lab.mjs';
const L=await lab(30),{x,P}=L;let h=2166136261,won=0;const mix=v=>h=Math.imul(h^v,16777619);
for(let s=1;s<=24;s++){const seed=s*104729,d=s*4,pace=L.carve(seed,d),foes=L.I(P.w,900)[4],r=L.hunt(),grade=r?x.t_grade(P.out,8,foes,pace):0;
  mix(L.carve(seed,d));for(const b of L.B(P.map,384))mix(b);if(!r){mix(-1);continue}won++;mix(r.ticks);mix(grade);
  for(let i=0;i<r.path.length*12;i++){x.t_tick(P.w,900,r.path[i/12|0]);if(i%60===0)for(const v of L.I(P.w,900))mix(v)}for(const v of L.I(P.w,900))mix(v)}
console.log(`won ${won} of 24, fingerprint ${(h>>>0).toString(16)}`);
