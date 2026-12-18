// Terrarium. The room and the slowly growing garden are painted onto a
// persistent plate. The insects, dew, swaying fronds and snail live above it.
function makeArt() {
  const backing = document.createElement('canvas');
  const plate = backing.getContext('2d',{alpha:false});
  const {PI,cos,sin,atan2,pow,min,max} = Math, tau = PI*2;
  let g, scale, margin, headroom, sun, age, seed, oldKey;
  const random = () => ((seed = (Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
  const noise = i => { const q = sin(i*738.727+95.5321)*4219.1; return q-Math.floor(q); };
  const clamp = t => max(0,min(t,1));
  const grow = (start,span) => {const t=clamp((age-start)/span); return t*t*(3-2*t);};
  function tint(a,b,k) {
    const channel=s=>Math.round((a>>s&255)+( (b>>s&255)-(a>>s&255) )*k);
    return 'rgb('+channel(16)+','+channel(8)+','+channel(0)+')';
  }
  function wash(fill,...stops) {
    stops.forEach((c,i)=>fill.addColorStop(i/(stops.length-1),c));
    return fill;
  }
  const across = (x,w,...colors) => wash(g.createLinearGradient(x,0,x+w,0),...colors);
  const down = (y,h,...colors) => wash(g.createLinearGradient(0,y,0,y+h),...colors);
  const radial = (x,y,r,...colors) => wash(g.createRadialGradient(x,y,0,x,y,r),...colors);
  function rect(c,x,y,w,h) {g.fillStyle=c;g.fillRect(x,y,w,h);}
  function oval(c,x,y,w,h,a=0) {
    g.beginPath();g.ellipse(x,y,w,h,a,0,tau); g.fillStyle=c;g.fill();
  }
  function trace(points) {
    g.beginPath();
    for(let i=0;i<points.length;i+=2)g.lineTo(points[i],points[i+1]);
  }
  function stroke(c,w,...pts){trace(pts);g.strokeStyle=c;g.lineWidth=w;g.stroke();}
  function bez(p) {
    g.beginPath();g.moveTo(p[0],p[1]);
    for(let i=2;i<p.length;i+=6)g.bezierCurveTo(...p.slice(i,i+6));
  }
  function curve(c,w,...pts) {bez(pts);g.strokeStyle=c;g.lineWidth=w;g.stroke();}
  function shape(c,...pts) {bez(pts);g.fillStyle=c;g.fill();}
  function glow(x,y,w,h,c) {
    g.save();g.translate(x,y);g.scale(w,h);
    g.globalCompositeOperation='lighter';
    rect(radial(0,0,1,c,c+'86',c+'35',c+'0e',c+'00'),-1,-1,2,2);
    g.restore();
  }
  function arch(){
    // Slightly flattened bottom and bulging shoulders of blown glass.
    bez([-184,139,-201,216,-409,223,-409,517,
      -409,678,-326,829,-195,880,
      -114,916,114,916,195,880,
      326,829,409,678,409,517,
      409,223,201,216,184,139,
      103,120,-103,120,-184,139]);
    g.closePath();
  }
  function leaf(x,y,dx,dy,breadth,dark,light,vein) {
    const r=Math.hypot(dx,dy);
    g.save();g.translate(x,y);g.rotate(atan2(dy,dx));
    shape(dark,0,0,r*.25,-breadth*1.13,r*.67,-breadth*.9,r,0,r*.63,breadth*.57,r*.35,breadth,0,0);
    shape(light,0,0,r*.24,-breadth*1.13,r*.67,-breadth*.9,r,0,r*.6,-.09*breadth,r*.43,-.3*breadth,0,0);
    if(vein)curve(vein,1.9,0,0,r*.4,-breadth*.28,r*.66,-breadth*.03,r,0);
    g.restore();
  }
  function bower(x,y,facing,sz,c,c2) {
    g.save();g.translate(x,y);g.scale(facing*sz,sz);
    curve(c,16,-400,420,-270,340,-180,10,0,0);
    for(let i=0;i<11;i++) {
      const u=i/11, t=u*u;
      const baseX=-315*u,baseY=338*t;
      let w=155-98*pow(1-u,2)+random()*51;
      leaf(baseX,baseY,w*1.12,-20+w*.73,52+u*41,c,c2);
      leaf(baseX,baseY,-24-w*.38,-w*1.37,57+u*37,c,c2);
    }
    leaf(-16,5,120,-46,56,c,c2);
    g.restore();
  }
  function room(){
    const top=-headroom, w=margin*2;
    const horizon=tint(0x193140,0x79512b,sun);
    rect(down(top,852-top,'#030d19',tint(0x0c2332,0x1e372e,sun),horizon,'#101c1c'),-margin,top,w,852-top);
    // Diffused light from high on the right. The colors follow local time.
    glow(408,201,910,687,tintHex(0x193d61,0x704019,sun));
    glow(-388,491,503,637,tintHex(0x0c2843,0x183522,sun));
    for(let i=0;i<18;i++){
      let x=margin*(random()*2-1),w=random()*80+56;
      rect(across(x,w,'#04132400','#051b207c','#06172a00'),x,top,w,846-top);
    }
    for(let i=0;i<53;i++){
      const x=(random()-.5)*max(w,1690),y=61+random()*673,sz=random()**1.5*72+7;
      const c=i%4===0?'#6ddfbb':i%5===0?'#dc7a56':'#ffd175';
      const opacity=.076+random()*.13;
      g.globalAlpha=opacity;
      oval(c,x,y,sz,sz);
      glow(x,y,2.3*sz,2.3*sz,c);g.globalAlpha=1;
    }
    for(const s of [-1,1]){
      bower(s*(margin*.56+114),616,-s,1.21,'#092027','#183932');
      bower(s*(margin*.75+131),337,-s,1.38,'#09202a','#0f3a37');
      bower(s*(margin*.73),156,-s,-1.25,'#081a1e','#0a2020');
    }
    // A dark wooden table with reflected light and long grain.
    rect(down(846,209,'#71442c','#412122','#2f1719','#090f19'),-margin,846,w,254+headroom);
    glow(0,864,804,102,'#914b18');
    for(let i=0;i<226;i++) {
      const x=(random()-.5)*w,y=846+random()*194;
      stroke(i%3?'#170d1c76':'#ffc57121',.7+random()*3,x-99,y,x+random()*381,y+random()*3);
    }
    oval('#0d0817b2',-4,928,473,38);
    oval('#0d0915',0,925,342,22);
    // Stepped brass and rosewood plinth.
    const wood=across(-282,564,'#432120','#d89146','#604027','#3e1918','#8b4824','#ed9146','#4c1f17');
    oval(wood,0,910,281,32);
    rect(wood,-281,873,562,37);
    oval('#e79e50',0,879,281,30);
    oval('#361a16',0,871,281,33);
    oval('#d27b37',0,866,270,30);
    oval('#25131a',0,864,263,28);
    curve('#1f0e1c',7,-278,899,-257,936,250,939,278,899);
    curve('#f8ae5b',3,-269,913,-201,950,205,950,269,913);
    for(let side of [-1,1]) {
      bower(side*(margin-64),709,-side,.97,'#031018','#07181d');
      bower(side*(margin-191),776,-side,.75,'#06111a','#0b2021');
    }
    let vign=g.createRadialGradient(0,510,margin*.41,0,488,Math.max(713,margin*1.14));
    rect(wash(vign,'#01041000','#01051134','#010410a7'),-margin,top,w,1000+headroom*2);
  }
  function tintHex(a,b,k){
    return '#'+[16,8,0].map(s=>Math.round((a>>s&255)+((b>>s&255)-(a>>s&255))*k).toString(16).padStart(2,'0')).join('');
  }

  // A curved rachis with paired, tapering leaflets.
  function fern(x,y,dx,dy,b,light,dark,edge,n=10) {
    curve(dark,10,x,y,x+dx*.08,y+dy*.9,x+dx*.5,y+dy*1.17,x+dx,y+dy);
    const px=t=>x+dx*(.24*t+.76*t*t);
    const py=t=>y+dy*(2.7*t-2.19*t*t+.49*t*t*t);
    for(let i=0;i<n;i++){
      const t=.11+.88*(i/n),a=px(t),l=py(t);
      const direction=atan2(py(t+.01)-l,px(t+.01)-a);
      const r=b*(.23+sin(pow(t,.71)*PI)*.77);
      for(let s of [-1,1]){
        const angle=direction+s*(1.12-.54*t);
        leaf(a,l,r*cos(angle),r*sin(angle),r*(.21+.056*i/n),dark,light,edge);
      }
    }
    const ang=atan2(py(1)-py(.985),px(1)-px(.985));
    leaf(px(.98),py(.98),b*.41*cos(ang),b*.41*sin(ang),.12*b,dark,light,edge);
    let path=[];
    for(let i=0;i<=24;i++)path.push(px(i/24),py(i/24));
    stroke(edge,3.1,...path);
  }
  const floor = x => 724-0.00045*x*x+9*sin(x*.018);
  function ground() {
    const base=[];
    for(let x=-410;x<=410;x+=5)base.push(x,floor(x));
    trace(base.concat([420,933,-425,934]));
    g.fillStyle=down(694,203,'#1e1c13','#46331e','#2b191c','#1b101b');g.fill();
    g.save();g.clip();
    for(let i=0;i<820;i++) {
      const x=random()*822-411, y=670+random()*252;
      let r=4+random()**3*21;
      const a=random()-.5;
      oval(i%3===0?'#7f4c2488':'#0e101a92',x,y,r,r*.71,a);
      if(i%3===1)oval('#e791432b',x,y-r*.48,r*.83,r*.25,a);
    }
    for(let i=0;i<19;i++){
      let x=37*i-330,y=floor(x)-32;
      let depth=73+noise(i+35)*88+49*grow(i*.6,18);
      const root='#aa703ccd';
      for(let j=0;j<10;j++){
        let oldX=x,oldY=y;
        x+=23*(noise(i*100+j)-.5);
        y+=depth*.1;
        stroke(root,5.7-j*.46,oldX,oldY,x,y);
        if(j%3===0){
          const sign=j%2?-1:1;
          curve('#eec67794',2,x,y,x+sign*18,y+2,x+sign*24,y+23,x+sign*40,y+19);
        }
      }
    }
    g.restore();
    // Pepper the lower bank with wet oval pebbles and moss tufts.
    for (let i=0;i<128;i++){
      const x=-365+i*5.86,y=floor(x)+random()*23;
      const a=14+random()*24,b=9+random()*13;
      oval(radial(x+4,y-b*.63,a,i%3?'#46746b':'#708876','#233939','#0f1a23'),x,y,a,b,random()-.5);
    }
    for(let i=0;i<157;i++){
      const x=random()*764-382,y=floor(x)-14+random()*25;
      const a=19+random()*35,b=13+random()*27;
      oval(down(y-b,2*b,i%2?'#94bb36':'#78ba34','#327734','#153c29'),x,y,a,b);
    }
    for(let j=0;j<760;j++) {
      const x=random()*738-369,y=floor(x)-39+random()*70;
      stroke(j%3===0?'#abc74381':'#5191218c',1+random()*3,x,y,x+random()*9-4,y-random()*12-3);
    }
  }
  function mushroom(x,y,size,lean,spot=0) {
    g.save();g.translate(x,y);g.scale(size,size);g.rotate(lean);
    oval('#162417ab',0,8,63,16);
    const stem=across(-33,66,'#804024','#eee298','#fff9cc','#d38739','#623325');
    shape(stem,-11,-136,-12,-96,-16,-52,-31,-22,-42,19,35,19,31,-16,24,-63,11,-91,20,-147);
    shape(down(-104,37,'#6f3523','#ffeba4','#de9443'),-16,-102,-16,-83,-43,-72,-34,-70,-15,-58,30,-64,35,-71,36,-78,17,-85,16,-104);
    rect(down(-124,34,'#68322a99','#7f2e1d00'),-14,-124,31,33);
    oval(down(-150,44,'#b56227','#ffdc79','#a65330'),2,-137,102,24);
    for(let i=-8;i<=8;i++)curve('#662e24ab',1.7,5+i,-132,i*4,-122,i*10,-115.2-i*i*.22,i*12,-116-i*i*.2);
    const cap=radial(42,-207,168,spot?'#ffb247':'#ff9666',spot?'#f57619':'#ff3524','#c81e11','#551128');
    const edge=[-108,-135,-100,-174,-55,-225,-8,-226,56,-229,90,-194,111,-139,91,-115,38,-125,-1,-129,-50,-130,-90,-110,-108,-135];
    shape(cap,...edge);g.save();g.clip();
    for(let [a,b,k] of [[-3,-214,16],[48,-187,14],[-43,-183,12],[-82,-146,13],[78,-147,8],[5,-154,17],[79,-192,6],[-31,-139,6],[44,-135,6],[-81,-180,7]]){
      oval('#65162c69',a-1,b+3,k+2,k*.79,-.5*a/100);
      oval('#ffefbf',a,b,k,k*.78,-.5*a/100);
    }
    curve('#ffbe83',9,-108,-135,-83,-245,59,-259,111,-137);
    g.restore();
    curve('#ff8456',5,-105,-132,-67,-101,-16,-143,52,-122);
    glow(62,-179,60,53,'#842805');
    g.restore();
  }
  function flower(x,y,size,n) {
    const color=n%2?'#ffa891':'#fffad7';
    const strokeColor=n%2?'#fa365b':'#febd64';
    for(let i=0;i<6;i++){
      let a=i*tau/6;
      oval(strokeColor,x+cos(a)*size*.51,y+sin(a)*size*.51,size*.55,size*.33,a);
      oval(color,x+cos(a)*size*.53,y+sin(a)*size*.53,size*.4,size*.26,a);
    }
    oval('#ffad0c',x,y,size*.35,size*.35);oval('#fff186',x+1,y-1,size*.22,size*.22);
  }
  function grasses(x,y,h,n) {
    for(let i=0;i<n;i++){
      let a=i/n*2-1,b=sin(14*i+273)*.32+lopsided(i);
      leaf(x,y,h*a*.65,h*b,11+(i%3)*4,'#086241','#73b73e');
    }
    function lopsided(i) {return -.65-.3*sin(i*97+4);}
  }
  function garden(){
    arch();
    g.fillStyle=radial(127,341,553,tint(0x1b3e56,0x354d2e,sun),tint(0x0e3647,0x164a39,sun),'#071621');
    g.fill();
    g.save();g.clip();seed=9249;
    glow(152,240,275,330,tintHex(0x193458,0x6a5419,sun));
    for(let i=0;i<102;i++) {
      const x=random()*740-370,y=147+random()*512,r=random()**1.7*24+4;
      oval('#cef17f11',x,y,r,r);
    }
    // Distant vines stay in the cool green mist.
    for(let x=-370;x<410;x+=67) {
      const dx=random()*248-124,dy=-150-random()*279;
      fern(x,735,dx,dy,80,'#25684f','#0f493e','#2d744f',7);
    }
    glow(59,419,396,385,tintHex(0x100a1d,0x2b1902,sun));
    for(let i=0;i<10;i++){
      let x=-292+i*67, k=grow(i*1.7,14);
      grasses(x,floor(x),92+random()*150+67*k,7);
    }
    rect(down(218,500,'#05152525','#01132474','#06132498'),-419,155,838,720);
    // Mature fern with two counter-curving fronds.
    const tall=grow(.5,20),skew=sin(age/8)*13;
    fern(-132,690,-174,-304-58*grow(1,7),88,'#339d61','#106247','#59ca71',8);
    fern(218,660,66,-315-63*tall,85,'#40ba61','#13674e','#76df73',8);
    fern(-96,698,160+skew,-373-52*tall,94,'#579536','#13774b','#a9da62',10);
    fern(-139,677,-76,-385-59*tall,113,'#9ad54e','#368046','#def475',10);
    fern(115,684,189,-159-56*tall,78,'#50ae33','#1b6a48','#8dd74d',6);
    rect(down(242,420,'#0019180a','#00212833','#0015206b'),-400,237,800,460);
    // The arching stalk unfurls in the second week. Only the tips change
    // later, as each flower opens and drops petals on a staggered cycle.
    const stalk=grow(6,17);
    if(stalk>.03) {
      g.save();
      g.translate(-32,678);g.scale(stalk,stalk);
      curve('#84b654',5,0,0,-17,-304,100,-531,220,-390);
      for(let i=0;i<8;i++){
        let u=.53+i*.059,v=1-u;
        const px=-51*v*v*u+300*v*u*u+220*u*u*u;
        const py=-912*v*v*u-1593*v*u*u-390*u*u*u;
        const bloom=grow(10+i*1.51,9)*(.65+.35*sin(age*.18-i*.68));
        leaf(px,py,11+8*sin(i),i%2?-36:29,11,'#4ca550','#9dcb36');
        if(bloom>.02)flower(px,py,(18+6*noise(i+8))*bloom,i);
      }
      g.restore();
    }
    ground();
    // First flush, followed by new mushrooms and field flowers in later weeks.
    mushroom(-224,652,.47+.27*grow(0,10),-.21,1);
    mushroom(109,665,1.19+.12*tall,.07);
    mushroom(242,677,.67+.16*grow(3,13),.21);
    mushroom(30,697,.36+.22*grow(1,8),-.19,1);
    const sprout=grow(6,11)*(1-.67*grow(17,13)*pow(.5+.5*sin(age*.24),2));
    if(sprout>.01) mushroom(-142,662,.43*sprout,.14);
    for(let i=0;i<19;i++){
      let x=-331+i*36;
      if(x>-184 && x<14)continue;
      grasses(x,floor(x)-21,26+noise(i+9)*47,8);
    }
    for(let i=0;i<15;i++){
      let x=([-241,-192,271,13])[i%4]+noise(i*318)*81-42;
      let k=grow(i*1.53-9,7) * (1-grow(12,19)*.67*pow(.5+.5*sin(age*.32+i*2),3));
      if(k<.02)continue;
      const y=floor(x)-14, h=(63+noise(i+15)*113)*k,dx=23*sin(i*114);
      curve('#538d37',5,x,y,x+dx*.59,y-12,x,y-h,x+dx,y-h);
      leaf(x,y-h*.48,34*k,-22*k,11*k,'#245d3f','#b2d647');
      flower(x+dx,y-h,(12+noise(i+77)*9)*k,i);
    }
    g.restore();
  }

  function lid(){
    const cork=across(-185,370,'#66311f','#ae6237','#ecbb67','#ffd185','#a05a2a');
    rect(cork,-186,72,372,80);
    oval('#b67445',0,147,186,24);
    for(let j=0;j<740;j++){
      const x=random()*359-180,y=71+random()*81;
      rect(j%3===1?'#66291559':'#63252b7e',x,y,random()**2*11,random()*4);
    }
    oval('#673421',0,73,186,27);
    oval('#ffc983',0,70,187,26);
    oval('#bc7b46',0,66,176,21);
    for(let j=0;j<5;j++) {
      g.beginPath();g.ellipse(0,68,26+j*34,4+j*3,0,0,tau);g.strokeStyle='#783d2881';g.lineWidth=1.8;g.stroke();
    }
    oval('#fff6c348',66,60,78,7);
    rect(down(90,61,'#38171400','#481b12a4'),-186,90,372,61);
    const brass=across(-195,390,'#57331d','#f1ae49','#ab6527','#532520','#ba772f','#f9ce79','#fef5ac','#ad5d2d');
    for(const [y,r] of [[140,203],[158,201]]) {
      oval('#37564f',0,y,r,29);
      rect(brass,-r,y,2*r,11);
      oval(brass,0,y+11,r,27);
      oval('#271e14',0,y-1,r-1,26);
      oval(cork,0,y-6,r-9,26);
    }
    curve('#ffe29a',3,-195,154,-127,191,151,187,194,149);
    // Two cords, a tiny brass leaf charm and an engraved mid-band.
    for(let j=0;j<2;j++){
      curve('#592f25',9,-184,98+j*8,-142,117+j*10,104,133+j*9,186,94+j*6);
      curve('#ffc578',4,-184,95+j*8,-142,115+j*10,104,132+j*9,186,92+j*6);
    }
    curve('#db8c45',5,133,116,160,119,192,162,237,186);
    curve('#f6bb63',5,136,109,208,98,190,68,136,109,111,124,141,147,135,106);
    oval('#a55d26',134,111,13,11);
    leaf(233,181,28,62,26,'#b85b28','#ffd577','#fff1ab');
  }

  function glass() {
    arch();
    g.strokeStyle=across(-410,820,'#bbfff2','#4fa5ac','#376165','#a5e8e5','#f2ebc0');g.lineWidth=10;g.stroke();
    g.save();g.clip();
    const rim=g.createRadialGradient(0,510,182,0,518,427);
    rect(wash(rim,'#77fbd900','#6cffff00','#76e4e305','#58cbe81c','#96ddda93'),-430,120,860,812);
    // Reflected arched windows.
    shape('#d7ffed8f',-393,509,-392,328,-277,257,-244,241,-352,324,-358,421,-362,502);
    shape('#adf6e147',-352,454,-348,327,-250,259,-238,262,-315,326,-314,383,-322,446);
    curve('#fefff4b7',7,-388,400,-353,271,-229,226,-196,170);
    curve('#dbffffc9',7,-393,543,-397,597,-367,706,-313,758);
    curve('#81f7f154',4,-370,586,-366,660,-297,759,-267,774);
    curve('#ffeea899',11,314,756,396,655,421,460,369,377);
    shape('#ffffda79',384,461,388,349,282,259,249,248,316,308,362,394,362,434);
    curve('#fff4ae99',5,407,483,415,309,213,221,202,155);
    curve('#b8f6ec99',5,-232,845,-191,911,128,930,237,839);
    for (let j=0;j<57;j++){
      const a=tau*random(),r=329+random()*71;
      const x=cos(a)*r,y=sin(a)*r+508,k=1.5+random()**1.8*6;
      if(y>781)continue;
      oval('#d2fff358',x,y,k,k*1.23);
      oval('#132e285e',x,y-1,k*.88,k*.75);oval('#fff6c9da',x-k*.3,y+k*.6,k*.38,k*.39);
    }
    g.restore();
  }
  function snail(x,y,t,direction){
    g.save();g.translate(x,y);g.scale(direction,1);
    const look=3*sin(t*.63);
    oval('#0e241781',0,0,72,8);
    shape(down(-56,59,'#b9e795','#ffdc63','#c79034'),-77,-4,-48,-10,10,-15,21,-29,
      37,-40,35,-61,53,-57,69,-52,60,-29,54,-12,40,3,-43,6,-77,-4);
    for(let side of [-1,1]){
      const ex=50+side*13+(side>0?8:0)+look, ey=-73+side*3+look;
      stroke('#edc553',4,48+side*6,-44,ex,ey);
      oval('#ffdd6b',ex,ey,6.5,7.4);
      oval('#17152a',ex+1.4,ey,4,5);oval('#fff8b4',ex+1,ey-2,1.3,1.4);
    }
    curve('#833525',2,47,-40,52,-36,55,-38,58,-40);
    g.restore();g.save();
    g.translate(x-13*direction,y-39+1.2*sin(t*3));
    g.rotate(.033*sin(t*3));
    oval('#70361d',0,0,42,41);
    oval(radial(11,-32,72,'#fffbad','#f4a637','#a63c13','#522315'),0,0,40,38);
    const spir=[];
    for(let j=0;j<=94;j++){
      const k=j/94,r=2+31*k,a=k*PI*3.85-.84;
      spir.push(cos(a)*r,sin(a)*r*.95);
    }
    stroke('#742915',8,...spir);g.translate(0,-2);stroke('#ffc25d',2,...spir);
    g.restore();
  }
  function moth(t){
    const x=52+110*cos(t*.278)+62*sin(t*.683), y=319+40*sin(t*.467)+19*sin(t*1.692);
    g.save();g.translate(x,y);g.rotate(.48*sin(t*.7));
    const k=.33+.67*pow(.5+.5*sin(t*10.37+1.03),2);
    glow(0,0,90,90,'#442a14');g.scale(1.15,1.15);
    for(let i of [-1,1]) {
      g.save();g.scale(i*k,1);
      shape('#ffe599',0,2,22,-57,62,-42,37,-11,33,-6,26,-3,19,0,47,10,19,29,0,4);
      leaf(7,-2,29,-29,11,'#fbac57','#fcdb73');
      oval('#784232',27,-18,5,5);oval('#fff3c7',27,-19,2,2);
      curve('#f9b549',2,0,-5,0,-19,9,-19,12,-22);
      g.restore();
    }
    oval('#9e6433',0,0,4,14);oval('#fda74b',0,-11,5,5);
    g.restore();
  }
  function life(t,amount){
    g.save();arch();g.clip();
    // A slowly winding path along the moss bank. Turn only at its ends.
    const k=t*.046-.68;
    const x=192*sin(k);
    const y=floor(x)+5+3.2*sin(4*k);
    const axis=Math.tanh(cos(k)*10);
    oval('#05141880',x,y-10,82,19);
    snail(x,y,t,axis);
    fern(-220,692,-81+7*sin(t*.62),-106+3*cos(t*.56),39,'#b8e532','#54a63a','#d4f173',6);
    fern(213,695,78+6*cos(t*.48),-65+4*sin(t*.63),33,'#56c558','#226c3a','#c9e866',6);
    moth(t);
    for (let i=0;i<90;i++){
      const p=noise(i+44),x=(noise(i*3)-.5)*809+7*cos(t*.34+p*tau);
      const y=741-((p*600+t*(4+4*noise(i+47)))%600);
      let r=1+p*1.7;
      oval('#ffe8976b',x,y,r,r);
    }
    for (let j=0;j<43;j++){
      const intensity=clamp(amount*43-j);
      if(!intensity)break;
      const p=noise(j+9237),q=noise(j+381);
      const x=(p-.5)*659+46*cos(t*(.14+.23*q)+j)+15*sin(t*.76+p*37);
      const y=225+q*450+41*sin(t*(.21+.16*p)+p*491)+9*sin(t*1.1+q*8);
      const b=.5+.5*sin(t*(.93+p)+p*36);
      g.globalAlpha=intensity*(.074+.91*b*b);
      const r=3.6+p*3.4;
      glow(x,y,10.4*r,10.4*r,j%7?'#ff9409':'#6cf096');
      oval('#fffcab',x,y,r,r);
    }
    g.globalAlpha=1;g.restore();
    // A handful of sunlit dust motes outside the miniature world.
    for (let i=0;i<64;i++){
      const s=i%2?-1:1;
      const x=s*(430+noise(68+i)*(max(455,margin)-444))+23*cos(t*.125+i*2.5);
      if(Math.abs(x)<419) continue;
      const y=823-((noise(i+59)*890+t*(3.3+5*noise(i+273)))%890);
      const radius=1.2+noise(i+97)*3.5;
      g.globalAlpha=(.12+.2*(1+cos(t*.66+i*23)))*clamp((812-y)/102);
      oval('#ffdf86',x,y,radius,radius);
      if(i%3===1)glow(x,y,radius*5,radius*5,'#ad7b39');
    }
    g.globalAlpha=1;
    // Condensation collects and slowly trickles down the pane.
    for(let j=0;j<8;j++){
      const k=noise(j*7),a=(t/(24+18*k)+noise(j+29))%1;
      const x=(j%2?-1:1)*(205+65*k)+3*sin(12*a);
      const y=300+394*a;
      g.globalAlpha=clamp(8*min(a,1-a));
      curve('#e5fcf243',2,x-1,y,x-1,y-27,x+5,y-40,x,y-70);
      oval('#18404991',x,y,5,8);oval('#e2fffbac',x+1,y+4,3,3);
    }
    g.globalAlpha=1;
  }
  return function paint(ctx,w,h,opts){
    const phase=opts.dayPhase??.5;
    sun=Math.round(192*(.5-.5*cos(phase*tau)))/192;
    // Round to an hour for the slow biological changes. Motion stays smooth
    // on its own clock regardless of wall time and sleep/wake cycles.
    age=Math.floor((opts.ageDays||0)*24)/24;
    scale=min(w/956,h/1000);
    margin=.5*w/scale;headroom=.5*h/scale-500;
    const key=[w,h,age,sun].join('|');
    if(oldKey!==key){
      oldKey=key;
      if(backing.width!==w||backing.height!==h){backing.width=w;backing.height=h;}
      g=plate;g.save(); g.translate(w*.5,h*.5);g.scale(scale,scale);g.translate(0,-500);
      seed=90143;
      room();garden();glass();lid();
      g.restore();
    }
    ctx.drawImage(backing,0,0);
    g=ctx;g.save();g.translate(w*.5,h*.5);g.scale(scale,scale);g.translate(0,-500);
    seed=882;
    life(opts.distance,opts.amount);
    g.restore();
  };
}
