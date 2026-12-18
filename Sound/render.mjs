// Terrarium · run node Sound/render.mjs to regenerate this soundscape.
// Supply an optional output path for a 20-second default stereo preview.
// Four circular beds and six independently shuffled phrases. No samples or dependencies.
const seed = 0x54455252
import { mkdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
const folder = fileURLToPath(new URL('../Resources/audio/', import.meta.url))
mkdirSync(folder, {recursive:true})
const sr = 16000, tau = Math.PI * 2
const sin = Math.sin, cos = Math.cos, exp = Math.exp, sqrt = Math.sqrt
let state = seed
function random() {
  state ^= state << 13; state ^= state >>> 17; state ^= state << 5
  return (state >>> 0) / 4294967296
}
const range = (a,b) => a + (b-a)*random()
const white = () => (random()+random()+random()-1.5)*2
const array = n => new Float32Array(n)
const stereo = n => [array(n),array(n)]
const samples = seconds => Math.round(seconds * sr)
const toDB = x => (20*Math.log10(x)).toFixed(1)

function wav(path, audio) {
  let n = audio[0].length, data = Buffer.alloc(44 + n*4)
  data.write('RIFF',0); data.writeUInt32LE(n*4+36,4); data.write('WAVEfmt ',8)
  data.writeUInt32LE(16,16); data.writeUInt16LE(1,20); data.writeUInt16LE(2,22)
  data.writeUInt32LE(sr,24); data.writeUInt32LE(sr*4,28)
  data.writeUInt16LE(4,32); data.writeUInt16LE(16,34)
  data.write('data',36); data.writeUInt32LE(n*4,40)
  for (let ch=0;ch<2;ch++) for (let i=0;i<n;i++) {
    let v = Math.round(audio[ch][i]*32768)
    if (Math.abs(v)>=32767 || !Number.isFinite(v)) throw Error(path+': invalid sample')
    data.writeInt16LE(v,44+4*i+2*ch)
    audio[ch][i]=v/32768
  }
  writeFileSync(path,data)
}

// Constant-peak bandpass, warmed up on the tail before filtering a loop.
function band(x,hz,q,wrap=false) {
  const w = tau*hz/sr, a = sin(w)/(2*q)
  const p = a/(1+a), k1 = 2*cos(w)/(1+a), k2 = (a-1)/(a+1)
  let x1=0,x2=0,y1=0,y2=0
  for(let i=wrap?-Math.min(x.length,samples(.65)):0;i<x.length;i++) {
    let j=i<0?i+x.length:i, v=x[j], y=p*(v-x2)+k1*y1+k2*y2
    x2=x1; x1=v; y2=y1; y1=y
    if(i>=0) x[j]=y
  }
}
function scale(x,target) {
  let sum=0
  for(let i=0;i<x.length;i++) sum+=x[i]*x[i]
  let gain=target/sqrt(sum/x.length)
  for(let i=0;i<x.length;i++) x[i]*=gain
}
function bed(audio, hz, q, amount, width, envelope) {
  let n=audio[0].length
  for(let channel=0; channel<3; channel++) {
    let x=array(n)
    for(let i=0;i<n;i++) x[i]=white()
    band(x,hz,q,true); band(x,hz,q*.72,true)
    scale(x, amount*(channel===2?sqrt(1-width*width):width))
    for(let i=0;i<n;i++){
      let v=x[i]*envelope(i/n)
      if(channel!==1) audio[0][i]+=v
      if(channel!==0) audio[1][i]+=v
    }
  }
}
// Each event is written into a circular buffer. The instrument keeps ringing
// at the head if it was struck near the end. Each sound has an independent pan and
// very short damped reflections.
function place(audio,x,time,amp,pan,room) {
  const n=audio[0].length
  for(let ch=0;ch<2;ch++){
    let p=(2*ch-1)*pan
    let offset=samples(time+.00031*(1-p))
    for(let k=0;k<4;k++){
      let delayed = k === 0 ? 0 : k === 1 ? .0083+.004*ch : k === 2 ? .024-.0031*ch : .047+.0067*ch
      let volume = amp * (k===0 ? sqrt(1+p) : room*[0,.34,.21,.125][k]*sqrt(1-.5*p))
      if(!volume) continue
      let j=(offset + samples(delayed)+n)%n, lp=0
      for(let i=0;i<x.length;i++){
        lp+=.36*(x[i]-lp)
        audio[ch][j]+=volume*(k===0 ? x[i] : lp)
        if(++j===n) j=0
      }
    }
  }
}
// Shape the attack and spectrum independently for brief, filtered transients.
function burst(x,hz,q,attack,decay,gain,delay=0) {
  let offset=samples(delay), l=Math.min(x.length-offset,samples(decay*7)), y=array(l)
  for(let i=0;i<l;i++) y[i]=white()
  band(y,hz,q); band(y,hz,Math.min(q,.95))
  scale(y,gain)
  for(let i=0;i<l;i++){
    const t=i/sr
    x[i+offset]+=y[i]*exp(-t/decay)*(1-exp(-t/attack))
  }
}
function ring(x,hz,attack,decay,gain,change=0,delay=0){
  let offset=samples(delay), l=Math.min(x.length-offset,samples(decay*8))
  for(let i=0;i<l;i++){
    let t=i/sr
    x[i+offset]+=gain*sin(tau*hz*(t+change*.016*(1-exp(-t/.016))))*exp(-t/decay)*(1-exp(-t/attack))
  }
}
function swell(...modes){
  const list=modes.map(([n,a])=>[tau*n,a,tau*random()])
  return t=>{let v=1;for(let i=0;i<list.length;i++) v+=list[i][1]*sin(list[i][0]*t+list[i][2]);return v}
}

function stats(audio) {
  let peak=0,squares=0,mean=0
  for(let x of audio) for(let i=0;i<x.length;i++){
    peak=Math.max(peak,Math.abs(x[i])); squares+=x[i]*x[i]; mean+=x[i]
  }
  let n=audio.length*audio[0].length
  let rms=sqrt(squares/n)
  return {peak,rms,mean:mean/n}
}
function report(name,a){
  let {peak,rms,mean}=stats(a)
  console.log(name, a[0].length/sr+' s', 'peak', toDB(peak),'rms',toDB(rms),'dBFS, DC',mean.toFixed(7))
}
function bake(name,layer,rms,knee){
  let gain=rms/stats(layer).rms
  for(let x of layer) for(let i=0;i<x.length;i++) x[i]=knee*Math.tanh(gain*x[i]/knee)
  wav(folder+name+'.wav',layer)
  report(name,layer)
  return layer
}

// Gentle multi-tap diffusion. Alternating arrival directions soften the image
// and give even the longest voices a smooth tail at the wrap point.
function scatter(a,x,at,level,pan,size=1,damping=.39) {
  place(a,x,at,level,pan,.42)
  const wet=x.slice()
  for (let i=0;i<14;i++) {
    let s=0
    if(i%3===0) for(let j=0;j<wet.length;j++) wet[j]=s+=.39*(wet[j]-s)
    let delay=(.041+i*.048+.009*i*i)*size*range(.94,1.06)
    place(a,wet,at+delay,level*damping*exp(-i*.19)*range(.7,1.18),range(-.8,.8),0)
  }
}

function render(beds,events) {
  const tracks=beds.map(([name,generate,rms,knee])=>bake(name,generate(),rms,knee))
  let top=0
  for(let n=0;n<events.length;n++){
    const a=events[n]()
    wav(folder+'echo-'+(n+1)+'.wav',a)
    top=Math.max(top,stats(a).peak)
    report('echo-'+(n+1),a)
    if(n===0) tracks.push(a)
  }
  const bound=tracks.slice(0,4).reduce((sum,t)=>sum+stats(t).peak,top)
  console.log('Upper bound at full volume',toDB(bound),'dBFS')
  if(!(bound<.985)) throw Error('Rebalance peak headroom before release.')
  if(process.argv[2]){
    let a=stereo(samples(20))
    for(let j=0;j<tracks.length;j++) for(let ch=0;ch<2;ch++){
      let y=a[ch],x=tracks[j][ch],gain=j<2?.38:.50,offset=j===4?samples(5.7):0
      for(let i=offset;i<y.length;i++){
        if(j===4 && i>=offset+x.length)break
        let v=Math.min(1,i/samples(1.3),(y.length-i)/samples(.6))
        y[i]+=v*v*(3-2*v)*x[(i-offset)%x.length]*gain
      }
    }
    wav(process.argv[2],a)
    report('preview',a)
  }
}

// The station mixer is the dusk chorus. Two populations chirp independently
// and fall quiet in patches as slower calls move around the clearing.
function crickets(){
  const duration=42.389,a=stereo(samples(duration))
  bed(a,710,.81,.24,.78,swell([2,.22],[4,.13],[9,.09]))
  bed(a,1770,5,.12,.78,swell([1,.11],[2,.14],[5,.29],[21,.15]))
  bed(a,3180,8,.165,.81,swell([1,.16],[4,.28],[9,.24],[18,.32],[60,.17]))
  for(let j=0;j<17;j++){
    const pulses=2+Math.floor(random()*5), distance=random()
    const f=range(2520,3990), pan=range(-.93,.93)
    const period=range(.36,1.2), dt=range(.023,.042)
    let now=period*random()
    const gain=range(.21,.75)*(.42+distance*distance)
    while(now<duration){
      if(random()>.13)for(let k=0;k<pulses;k++){
        const x=array(samples(.026)), omega=tau*f*range(.982,1.018)
        for(let i=0;i<x.length;i++){
          const t=i/sr,u=i/x.length
          x[i]=sin(omega*t*(1.02-.033*u))*sin(Math.PI*u)**2
        }
        place(a,x,now+k*dt,gain*range(.5,1.0),pan,.25)
      }
      now+=period*range(.93,1.11)+(random()<.22?range(1,6):0)
    }
  }
  return a
}
function whistle(duration,f0,f1,arch,trill,throat){
  let x=array(samples(duration)), phase=random()*tau
  for(let i=0;i<x.length;i++){
    let u=i/x.length,t=i/sr,v=sin(Math.PI*u)
    const f=f0+(f1-f0)*u+arch*v+trill*(sin(t*64)+.32*sin(t*92))
    phase+=tau*f/sr
    const r=1-throat*.58*(.5+.5*sin(tau*(32-6*u)*t))
    x[i]=(sin(phase)+(.033+.44*throat)*sin(phase*2+.19)+throat*.16*sin(phase*3))*v**1.65*r
  }
  return x
}
function chorus(){
  let d=57.261,a=stereo(samples(d))
  // Soft wind under the local calls keeps the quiet gaps alive.
  bed(a,194,.75,.29,.62,swell([1,.17],[2,.24],[7,.12]))
  bed(a,462,.89,.28,.73,swell([2,.14],[3,.19],[6,.2],[17,.12]))
  bed(a,873,1.54,.12,.81,swell([3,.15],[8,.22],[21,.12]))
  for(let j=0;j<24;j++){
    let pan=range(-.75,.75),at=(j+random())*d/24
    let f=range(360,675),gain=range(.65,2.29)
    for(let k=0;k<(j%4?2:3);k++){
      let x=whistle(range(.193,.542),f,f*.91,f*.115,4,.96)
      scatter(a,x,at,gain*range(.4,1),pan,.25,.21)
      at+=range(.35,.68)
    }
  }
  // Three evening birds. A sliding answer, a falling trill, a paired whistle.
  const figures=[
    [[.00,.28,1220,1490,224,10],[.259,.36,1410,1100,-127,12],[.69,.47,1190,1620,339,7]],
    [[.00,.58,1690,1280,201,12],[.71,.19,1360,1700,-91,22],[.87,.13,1490,1690,87,4],[1.03,.19,1390,1170,120,9]],
    [[.00,.36,923,1150,133,6],[.29,.56,1335,911,-56,7]]
  ]
  for(let [at,who,pan,ratio,amp] of [[2.15,0,-.54,.95,1.12],[10.06,2,.37,.98,1.3],[17.19,1,-.29,.96,.9],[26.71,2,.56,1.07,.84],[29.92,0,-.62,.85,.7],[36.98,1,.11,1.08,1.01],[48.59,2,-.35,1.13,.92]]){
    for(let [t,dur,f,g,curve,trill] of figures[who]){
      let x=whistle(dur,f*ratio,g*ratio,curve,trill,0)
      scatter(a,x,at+t,amp,pan,.47,.31)
    }
  }
  return a
}
// Streamstones. Small air cavities have a rising pitch as they break free.
function drop(f,life){
  const x=array(samples(life*8))
  ring(x,f,life*.107,life,.79,-.42)
  ring(x,f*.72,life*.55,life*.72,.29,-.23)
  burst(x,Math.min(4790,f*1.7),1.2,.001,life*.8,.49)
  return x
}
function brook(){
  const duration=39.743,a=stereo(samples(duration))
  const surge=swell([2,.12],[5,.12],[9,.14],[14,.12],[28,.09],[47,.038])
  const flow=swell([1,.07],[3,.08],[7,.16],[13,.1],[23,.05])
  for(let [f,amp] of [[142,.35],[268,.47],[480,.50],[826,.41],[1310,.35],[2360,.28],[4170,.21],[6070,.09]]){
    bed(a,f,1.1,amp,.79,f>900?surge:flow)
  }
  for(let j=0;j<7200;j++){
    const t=duration*random(),f=range(310,1470),intensity=random()**5
    const x=drop(f,range(.012,.032))
    place(a,x,t,(.14+1.1*intensity)*surge(t/duration),range(-.8,.8),0)
  }
  for(let j=0;j<148;j++){
    const t=duration*random(),f=range(231,703)
    place(a,drop(f,range(.034,.057)),t,range(.78,2.18),range(-.77,.77),.44)
  }
  return a
}
function leaves(){
  const d=48.297, a=stereo(samples(d))
  const gust=swell([1,.24],[4,.2],[7,.27],[15,.17],[26,.08])
  bed(a,104,1,.42,.45,gust)
  bed(a,202,.87,.37,.63,gust)
  bed(a,480,.76,.21,.68,gust)
  bed(a,1300,.78,.11,.79,gust)
  bed(a,2515,.93,.076,.84,gust)
  for(let j=0;j<29;j++){
    const at=(j+random())*d/29,pan=range(-.83,.83)
    for(let k=0;k<54;k++){
      let x=array(samples(.4))
      burst(x,range(900,2800),.89,.013,.061,.73)
      burst(x,range(3300,4920),1.05,.008,.04,.32)
      place(a,x,at+range(0,1.4),range(.08,.46),pan,0)
    }
  }
  return a
}
function dew(seed){
  const a=stereo(samples(4.5))
  for(let i=0;i<4+seed;i++){
    let t=range(.17,2.81),pan=range(-.62,.63)
    let f=range(435,860)
    scatter(a,drop(f,.045),t,range(.026,.055),pan,.4,.26)
    place(a,drop(f*1.52,.026),t+.11,.022,pan,.26)
  }
  return a
}
render([
  ['air',crickets,.009,.115],
  ['hull',chorus,.021,.167],
  ['drift',brook,.034,.207],
  ['hydrophone',leaves,.026,.165]
],Array.from({length:6},(_,i)=>()=>dew(i)))
