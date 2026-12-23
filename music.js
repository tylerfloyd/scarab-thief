// An endless desert band: oud, hand drums, tiptoeing bass, a drone and a reed flute.
// It writes a new eight-bar section each time, so it never loops.
function tombBand(ac){
  const STEP=60/92/4,HIJAZ=[0,1,4,5,7,8,10],note=d=>12*Math.floor(d/7)+HIJAZ[(d%7+7)%7];
  const ROOTS=[[0,0,1,0],[0,3,1,0],[0,0,-1,0],[0,1,3,0]],CELLS=[[0,3,6,8,12],[0,2,4,6,8,12],[0,4,6,7,8,12],[0,6,8,10,12],[2,4,6,8,11,12]],CREEP=[[0,6,8,14],[0,3,6,10],[0,4,8,11,14],[0,8,10,12]];
  const chance=p=>Math.random()<p,pick=a=>a[Math.random()*a.length|0],hz=m=>440*2**((m-69)/12);
  const gain=(v,to)=>{const n=ac.createGain();n.gain.value=v;n.connect(to);return n},filter=(type,f,to)=>{const n=ac.createBiquadFilter();n.type=type;n.frequency.value=f;n.connect(to);return n};
  const bus=gain(0,ac.destination),echo=ac.createDelay(2),back=gain(.38,echo),wet=gain(.4,filter('lowpass',1500,bus));
  echo.delayTime.value=STEP*3;echo.connect(back);echo.connect(wet);
  const wave=ac.createOscillator(),sway=ac.createGain();wave.frequency.value=5.2;sway.gain.value=16;wave.connect(sway);wave.start();
  const hiss=ac.createBuffer(1,ac.sampleRate,ac.sampleRate),h=hiss.getChannelData(0);for(let i=0;i<h.length;i++)h[i]=Math.random()*2-1;
  const hum=[0,7.02,12.04].map((_,i)=>{const o=ac.createOscillator();o.type='sawtooth';o.connect(gain([.02,.011,.007][i],filter('lowpass',330,bus)));o.start();return o});
  const fade=(t,d,v,to,a=.004)=>{const n=ac.createGain();n.gain.setValueAtTime(.0001,t);n.gain.exponentialRampToValueAtTime(v,t+a);n.gain.exponentialRampToValueAtTime(.0001,t+d);n.connect(to);return n};
  const osc=(type,f,t,d,to,cents=0)=>{const o=ac.createOscillator();o.type=type;o.frequency.setValueAtTime(f,t);o.detune.value=cents;o.connect(to);o.start(t);o.stop(t+d);return o};
  const oud=(m,t,v,d=.6)=>{const n=fade(t,d,v,bus);n.connect(echo);const q=filter('lowpass',2600,n);q.frequency.setValueAtTime(2800,t);q.frequency.exponentialRampToValueAtTime(520,t+d*.6);osc('sawtooth',hz(m),t,d,q,-5);osc('triangle',hz(m),t,d,q,6)};
  const bass=(m,t,v)=>{osc('triangle',hz(m),t,.34,fade(t,.34,v,bus,.008));osc('sine',hz(m),t,.42,fade(t,.42,v,bus,.008))};
  const ney=(m,t,d,v)=>{const n=ac.createGain();n.gain.setValueAtTime(0,t);n.gain.linearRampToValueAtTime(v,t+.13);n.gain.setValueAtTime(v,t+d*.7);n.gain.linearRampToValueAtTime(0,t+d);n.connect(bus);n.connect(echo);
    for(const[type,k]of[['sine',1],['triangle',.35]]){const o=osc(type,hz(m-1),t,d,gain(k,n));o.frequency.exponentialRampToValueAtTime(hz(m),t+.11);sway.connect(o.detune)}
    const s=ac.createBufferSource();s.buffer=hiss;s.loop=true;s.connect(filter('bandpass',hz(m)*2,gain(.22,n)));s.start(t);s.stop(t+d)};
  const tap=(t,d,v,f)=>{const s=ac.createBufferSource();s.buffer=hiss;s.connect(filter('bandpass',f,fade(t,d,v,bus,.002)));s.start(t,Math.random()*.7,d)};
  const dum=(t,v)=>osc('sine',125,t,.34,fade(t,.34,v,bus)).frequency.exponentialRampToValueAtTime(62,t+.07);
  const tek=(t,v)=>{tap(t,.07,v,2900);osc('sine',430,t,.06,fade(t,.06,v*.35,bus))};
  let next=0,step=0,key,roots,creep,phrases,drums,flute,first=true;
  // A phrase is a rhythm plus a melody that mostly moves by neighbouring notes.
  const phrase=(from,end)=>{let d=from;const beats=pick(CELLS);return beats.map((s,i)=>{const last=i===beats.length-1;if(i)d=Math.max(0,Math.min(9,d+pick([-2,-1,-1,-1,1,1,2])));return[s,last&&end!==undefined?end:d]})};
  const section=k=>{key=k;roots=pick(ROOTS);creep=pick(CREEP);const a=phrase(pick([4,4,5,7]));phrases=[a,phrase(4),a,phrase(3,0)];drums=!first;flute=!first&&chance(.5);first=false;
    hum.forEach((o,i)=>o.frequency.setTargetAtTime(hz(key+[0,7,12][i]),next,.5))};
  // Writes notes up to the given time. `busy` is for angry tombs: more hand drum fills.
  function play(until,k,busy){if(next<ac.currentTime)next=ac.currentTime+.06;
    for(;next<until;next+=STEP,step++){if(step%128===0)section(k);
      const s=step%16,bar=(step/16|0)%8,t=next+(s%2?STEP*.12:0)+Math.random()*.008,root=roots[bar%4],answer=bar>3;
      if(creep.includes(s))bass(key-12+note(root)+(s>8&&chance(.35)?7:0),t,s?.075:.1);
      if(!(flute&&answer))for(const[at,d]of phrases[bar%4])if(at===s){const m=key+12+note(d);if(chance(.2))oud(m+1,t-.055>ac.currentTime?t-.055:t,.03,.12);oud(m,t,s===0?.085:.07,s===12?1.1:.6);if(s===12&&chance(.35))for(let i=1;i<4;i++)oud(m,t+i*STEP*.5,.04,.3)}
      if(flute&&answer&&s%8===0&&(bar%2===0||s===0)){const p=phrases[bar%4];ney(key+24+note(p[s?p.length-1:0][1]%7),t,STEP*(bar%2?12:7.5),.035)}
      if(s===0&&bar%4===0)[0,7,12].forEach((m,i)=>oud(key+m,t+i*.035,.05,1.4));
      if(drums){if(s===0||s===8)dum(t,.2);else if(s===2||s===6||s===12)tek(t,.13);else if(chance(busy?.4:.13))tek(t,.045);if(s%4===2)tap(t,.05,.03,7500);if(bar===7&&s>11&&chance(.6))tek(t+STEP/2,.07)}}}
  return{bus,play}}
