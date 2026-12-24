import fs from 'fs';
export async function lab(width){const x=(await WebAssembly.instantiate(fs.readFileSync(new URL('out/tomb.wasm',import.meta.url)))).instance.exports;const N=900,i32=n=>x.blood_alloc(n*4,8);
const P={w:i32(N),t:i32(N),beam:i32(N*width),pool:i32(N*width*7),log:i32(700*width),out:i32(8),map:x.blood_alloc(384,8),path:x.blood_alloc(700,8)};const I=(p,n)=>new Int32Array(x.memory.buffer,p,n),B=(p,n)=>new Uint8Array(x.memory.buffer,p,n);
return{x,P,I,B,carve(seed,d,kinds=0,fill=0){const pace=x.t_carve(seed,d,P.map,384);x.t_begin(P.w,N,P.map,384,pace,seed);x.t_twist(P.w,N,kinds,fill);return pace},text(){const s=Buffer.from(B(P.map,384)).toString();return s.match(/.{24}/g).join('\n')},
hunt(){const ok=x.t_hunt(P.w,N,width,P.t,N,P.beam,N*width,P.pool,N*width*7,P.log,700*width,P.path,700,P.out,8);const o=[...I(P.out,8)];return ok?{ticks:o[0],close:o[1],digs:o[2],dead:o[3],beats:o[4],path:[...B(P.path,o[4])]}:null},
// How fast sand may rise for the run just found, or 0 if it does not suit this chamber.
fill(seed,d,kinds,r){this.carve(seed,d,kinds);return x.t_fill(P.w,N,P.t,N,P.path,700,r.beats)}}}
