// A bounded offscreen illustration, followed by a full-resolution ASCII pass.
// Keep the animation clock separate from the wall clock used by living scenes.
function alphabet(){
  const c=document.createElement('canvas');c.width=768;c.height=480;
  const g=c.getContext('2d');
  g.fillStyle='black';g.fillRect(0,0,768,480);
  g.font='bold 72px Menlo, Monaco, monospace';g.fillStyle='white';
  g.textAlign='center';g.textBaseline='middle';
  for(let i=0;i<96;i++)g.fillText(String.fromCharCode(i+32),24+48*(i%16),42+80*Math.floor(i/16));
  return c;
}
function start(){
  const canvas=document.querySelector('canvas');
  const preview=document.createElement('canvas'),thumb=preview.getContext('2d');
  const paper=document.createElement('canvas'),ctx=paper.getContext('2d',{alpha:false});
  const gl=canvas.getContext('webgl2',{alpha:false,depth:false,stencil:false,antialias:false,powerPreference:'low-power'});
  if(!gl) throw Error('WebGL 2 is unavailable.');
  const program=gl.createProgram();
  function shader(type,source){
    const sh=gl.createShader(type);
    gl.shaderSource(sh,source);gl.compileShader(sh);
    if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh));
    gl.attachShader(program,sh);
  }
  shader(gl.VERTEX_SHADER,`#version 300 es
    out vec2 uv;
    void main(){
      vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
      uv=vec2(p.x,1.-p.y);gl_Position=vec4(p*2.-1.,0.,1.);
    }`);
  shader(gl.FRAGMENT_SHADER,ascii);
  gl.linkProgram(program);
  if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
  gl.useProgram(program);
  const loc=key=>gl.getUniformLocation(program,key),grid=loc('grid'),brightness=loc('brightness');
  function texture(key,index){
    gl.activeTexture(gl.TEXTURE0+index);
    const tex=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,tex);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,index===0?gl.LINEAR_MIPMAP_LINEAR:gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
    gl.uniform1i(loc(key),index);
  }
  texture('font',0);
  gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,alphabet());
  gl.generateMipmap(gl.TEXTURE_2D);
  texture('scene',1);
  const paint=makeArt();
  let state={visible:true,playing:true,fps:30,detail:1,amount:defaultAmount,speed:1,brightness:1,birth:Date.now()/1000};
  let frames=0,raf=0,due=0,anchor=performance.now(),elapsed=0,travel=0,cols=0,rows=0,still=null;
  const clocks=()=>{
    const t=state.playing?(performance.now()-anchor)/1000:0;
    return {seconds:elapsed+t,distance:travel+t*state.speed};
  };
  function resize(){
    const w=Math.max(1,innerWidth),h=Math.max(1,innerHeight),aspect=w/h;
    const scale=Math.min(2,devicePixelRatio,Math.sqrt((state.fps<=15?3100000:6400000)/(w*h)));
    canvas.width=Math.max(1,Math.round(w*scale));canvas.height=Math.max(1,Math.round(h*scale));
    rows=Math.round(Math.min(179,Math.max(77,Math.min(h/8.65,133))*state.detail));
    cols=Math.max(1,Math.round(Math.min(686,rows*aspect*1.63)));
    const ph=Math.min(Math.floor((state.fps<=15 ? 1050 : 1490)/aspect),Math.max(422,Math.min(688,Math.round(rows*5.3))));
    paper.width=Math.max(1,Math.round(ph*aspect));paper.height=Math.max(1,ph);
    preview.width=684;preview.height=Math.min(1180,Math.max(1,Math.round(preview.width/aspect)));
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,paper.width,paper.height,0,gl.RGBA,gl.UNSIGNED_BYTE,null);
    gl.viewport(0,0,canvas.width,canvas.height);gl.uniform2f(grid,cols,rows);
  }
  // Freeze the uploaded texture too. Re-rasterizing the artwork on menu
  // preview requests can give subtly different antialiased edges at rest.
  let held=false,stillPreview=null;
  function draw(){
    if(!held){
      const now=new Date(),clock=clocks();
      const date=still||{ageDays:Math.max(0,(now/1000-state.birth)/86400),dayPhase:(now.getHours()*60+now.getMinutes()+now.getSeconds()/60)/1440};
      if(!state.playing)still=date;
      ctx.save();paint(ctx,paper.width,paper.height,{...date,...state,...clock});ctx.restore();
      gl.texSubImage2D(gl.TEXTURE_2D,0,0,0,gl.RGBA,gl.UNSIGNED_BYTE,paper);
      held=!state.playing;
    }
    gl.uniform1f(brightness,state.brightness);
    gl.drawArrays(gl.TRIANGLES,0,3);frames++;
  }
  function step(t){
    if(t+1>=due){
      draw();const duration=1000/state.fps;
      due=(!due||t>due+duration?t:due)+duration;
    }
    raf=requestAnimationFrame(step);
  }
  function refresh(){
    held=false;stillPreview=null;
    if(raf)cancelAnimationFrame(raf);due=raf=0;
    if(!state.visible)return;
    draw();
    if(state.playing&&!document.hidden)raf=requestAnimationFrame(step);
  }
  window.wallpaper={
    configure(opts){
      const c=clocks(),before=state;
      elapsed=opts.seconds??c.seconds;travel=opts.distance??c.distance;anchor=performance.now();
      state={...state,...opts};if(state.playing)still=null;
      if(before.detail!==state.detail||before.fps!==state.fps)resize();
      refresh();
    },
    status(){return {...state,...clocks(),frames,width:canvas.width,height:canvas.height,cols,rows};},
    preview(){
      if(held && stillPreview)return stillPreview;
      draw();thumb.imageSmoothingQuality='high';thumb.drawImage(canvas,0,0,preview.width,preview.height);
      const url=preview.toDataURL('image/jpeg',.94);
      if(held)stillPreview=url;return url;
    },
    snapshot(){draw();return canvas.toDataURL('image/png');}
  };
  addEventListener('resize',()=>{resize();refresh();});
  document.addEventListener('visibilitychange',refresh);
  canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();post({error:'Graphics context unavailable.'});});
  canvas.addEventListener('webglcontextrestored',()=>location.reload());
  resize();refresh();post({ready:true});
}
const post=body=>window.webkit?.messageHandlers?.wallpaper?.postMessage(body);
try{start();}catch(e){console.error(e);post({error:String(e).slice(0,500)});}
