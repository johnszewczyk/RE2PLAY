enum SceneWeb {
  static let html = #"""
<style>
#scenes { margin:auto; padding:18px; width:min(740px,94vw); max-height:94vh; overflow:auto;
  background:var(--bg-card); color:var(--text-main); border:1px solid var(--border-focus);
  border-radius:16px; font:13px/1.5 var(--font-sans); text-align:left; user-select:none }
#scenes::backdrop { background:rgba(0,0,0,.66) }
#scenes .line { display:flex; align-items:center; flex-wrap:wrap; gap:6px; margin:8px 0 }
#scenes b { font-size:17px; margin-right:auto }
#scenes button { font-size:12px; padding:6px 10px; border:1px solid var(--border-focus); border-radius:7px;
  background:var(--bg-active); color:var(--text-main); cursor:pointer }
#scenes button:is(:hover,[aria-pressed=true]), #scenes #scenePlay { color:var(--accent-cyan); background:var(--accent-soft); border-color:currentColor }
#scenes button:focus-visible { outline:2px solid var(--accent-cyan) }
#sceneMap { display:block; width:100%; height:clamp(160px,34vh,340px); background:var(--bg-app);
  border-radius:10px; cursor:crosshair; touch-action:none; color:var(--accent-cyan) }
#scenes small { font-size:12px; color:var(--text-muted) }
#scenes output { font:12px/1.6 var(--font-mono); color:var(--accent-cyan) }
#sceneGain { width:90px; vertical-align:middle }
#scenePosition { margin-left:auto }
</style>
<dialog id="scenes" aria-label="Live Scenes">
  <div class="line"><b>Live Scenes</b><small>SPU preview · 44.1 kHz</small><button id="sceneClose">Close</button></div>
  <div id="sceneStatus" role="status"></div>
  <section id="sceneBody" hidden>
    <div class="line" id="sceneRooms"></div>
    <svg id="sceneMap" aria-label="Camera switch regions. Drag the dot through a highlighted gate or use the camera buttons."></svg>
    <div class="line"><small>Drag through a highlighted gate to change camera.</small><output id="scenePosition"></output></div>
    <div class="line" id="sceneCuts"></div>
    <div id="shopEvents" hidden><small>Shop music follows story events independently of camera position.</small><div class="line" id="sceneEvents"></div></div>
    <label id="introOption"><input type="checkbox" id="sceneIntro" checked> Include SUB_01</label>
    <div class="line"><output id="sceneLevels"></output><small id="sceneBlock"></small></div>
    <div class="line">
      <button id="scenePlay">Play</button><button id="sceneTour">Start tour</button><button id="sceneTrace">Replay trace</button>
      <label>Volume <input id="sceneGain" type="range" min="0" max="1" step=".01"></label>
    </div>
    <small>Tour uses preview timing. Replay trace follows measured cuts and music commands. Manual changes end automation. Values show volume/pan. Mixer edits and effects stay separate.</small>
  </section>
</dialog>
<script>
(() => {
  const maps = \#(SceneEvidence.json);
  const el = id => document.getElementById(id);
  const dialog = el('scenes'), svg = el('sceneMap');
  const names = ['100 · Street','101 · Gun shop','102 · Alley'];
  const events = ['Entrance','Start MAIN01','Window attack · SUB_00','Fade out'];
  // Preview waypoints, with a turn before the second alley camera.
  const paths = [
    [[19007,-2161],[10416,-1947],[2150,-2276],[-2725,5552],[-11045,196],[-17644,1926],[-17800,-8558],[-17400,-14800],[-20524,-20002]],
    [[-15332,-11799],[-15372,-19977],[-23267,-24667],[-24400,-14800],[-15600,-23700]],
    [[-22322,20281],[-14200,20144],[-11500,15100],[-12025,11846],[-12025,3997],[-11405,-3116],[-17000,15000],[-24700,14500]]
  ];
  const starts = paths.map(path=>path[0]);
  const alley = [0,1,[-11500,20144],2,6,7,6,2,3,4,5];
  let room,cut,eventIndex,pos,cues,playing,timer,tour;
  let trace=null,serial=0,replay=0;
  // Relative VSync, camera, music state and sampled X/Z. A negative
  // music state denotes the opening street's initially muted programs.
  const captures=[
    [[0,0,-1,18802,-3164],[223,0,0,18802,-2832],[251,1,0,16281,-2826],
     [295,1,1,16281,-2826],[394,1,1,10450,-1941]],
    [[0,2,1,-24120,-24667],[175,4,1,-17652,-22579],[356,2,1,-18553,-22579],
     [420,12,1,-20131,-22579],[475,12,2,-21569,-22513],[604,9,2,-21569,-22513],
     [936,2,2,-21569,-22513],[1680,2,2,-21569,-22513]]
  ];
  function inside(q,x,z) {
    let positive=false,negative=false;
    for(let i=1;i<9;i+=2) {
      const j=i===7?1:i+2;
      const d=(q[j]-q[i])*(z-q[i+1])-(q[j+1]-q[i+1])*(x-q[i]);
      positive ||= d>0;
      negative ||= d<0;
    }
    return !(positive && negative);
  }
  function sweep(areas,current,from,to) {
    const dx=to[0]-from[0], dz=to[1]-from[1];
    const n=Math.max(1,Math.ceil(Math.hypot(dx,dz)/64));
    for(let s=1;s<=n;s++) {
      const gates=areas[current];
      for(let i=1;i<gates.length;i++) {
        if(inside(gates[i],from[0]+dx*s/n,from[1]+dz*s/n)) {
          current=gates[i][0]; break;
        }
      }
    }
    return current;
  }
  function center(q) {
    return [1,2].map(i=>Math.round((q[i]+q[i+2]+q[i+4]+q[i+6])/4));
  }
  function draw() {
    const areas=maps[room].areas;
    const gates=areas.flatMap(a=>a.slice(1));
    const bounds=[1,2].map(i=>{
      const coords=gates.flatMap(q=>[q[i],q[i+2],q[i+4],q[i+6]]);
      coords.push(starts[room][i-1]);
      return [Math.min(...coords)-4500,Math.max(...coords)+4500];
    });
    const [[x,X],[z,Z]]=bounds;
    svg.setAttribute('viewBox',[x,z,X-x,Z-z].join(' '));
    const scale=Math.max(X-x,Z-z)/32;
    const polygon=(q,on)=>'<polygon points="'+q.slice(1).join(' ')+'" fill="currentColor" fill-opacity="'+(on ? .32 : .045)+'" stroke="currentColor" stroke-opacity="'+(on?1:.24)+'" stroke-width="120"/>';
    svg.innerHTML=gates.map(q=>polygon(q,false)).join('')+areas[cut].slice(1).map(q=>{
      const [a,b]=center(q);
      return polygon(q,true)+'<text x="'+a+'" y="'+b+'" fill="currentColor" text-anchor="middle" dominant-baseline="central" font-size="'+scale*1.8+'">'+q[0]+'</text>';
    }).join('')+'<circle id="sceneDot" fill="var(--text-main)" stroke="var(--bg-app)" stroke-width="160" r="'+scale*.65+'"/>';
    dot();
  }
  function dot() {
    el('sceneDot').setAttribute('cx',pos[0]);
    el('sceneDot').setAttribute('cy',pos[1]);
    el('scenePosition').textContent='X '+pos[0]+'   Z '+pos[1];
  }
  function buttons(id,labels,index,change) {
    const group=el(id);
    if(group.childElementCount!==labels.length) {
      group.replaceChildren(...labels.map((name,i)=>{
        const b=document.createElement('button');
        b.textContent=name;
        b.onclick=()=>{ halt(); change(i); update(); };
        return b;
      }));
    }
    Array.from(group.children).forEach((b,i)=>b.setAttribute('aria-pressed',i===index));
  }
  function enter(r) {
    room=r; cut=eventIndex=0; pos=starts[r];
  }
  function jump(i) {
    const areas=maps[room].areas;
    pos=paths[room][i] || center(areas[i][0]);
    cut=i;
  }
  function update() {
    if(!cues) return;
    const cue=trace?Math.max(0,trace.cue):room===1?eventIndex:cut;
    el('sceneTrace').hidden=room===2;
    el('sceneTrace').textContent=trace?'End replay':'Replay trace';
    buttons('sceneRooms',names,room,enter);
    buttons('sceneCuts',maps[room].areas.map((_,i)=>'C'+i),cut,jump);
    buttons('sceneEvents',events,eventIndex,i=>eventIndex=i);
    el('shopEvents').hidden=room!==1;
    el('introOption').hidden=room!==0;
    el('sceneLevels').textContent=cues[room][cue].levels;
    el('sceneBlock').textContent=maps[room].labels[cue];
    if(trace && trace.cue<0) {
      el('sceneLevels').textContent='MAIN0B  ·  P0 0/64  ·  P1 0/64';
      el('sceneBlock').textContent='Before first script write';
    }
    el('scenePlay').textContent=playing?'Pause':'Play';
    el('sceneTour').textContent=tour?'End tour':'Start tour';
    draw();
    send('sceneChange',{room,cue,playing,replay,overlay:el('sceneIntro').checked});
  }
  function move(e) {
    const p=new DOMPoint(e.clientX,e.clientY).matrixTransform(svg.getScreenCTM().inverse());
    const box=svg.viewBox.baseVal;
    const clamp=(v,a,size)=>Math.round(Math.min(a+size,Math.max(a,v)));
    const next=[clamp(p.x,box.x,box.width),clamp(p.y,box.y,box.height)];
    walk(next);
  }
  function walk(next) {
    const target=sweep(maps[room].areas,cut,pos,next);
    pos=next;
    if(target===cut) dot();
    else { cut=target; update(); }
  }
  svg.onpointerdown=e=>{halt(); update(); svg.setPointerCapture(e.pointerId); move(e);};
  svg.onpointermove=e=>{if(svg.hasPointerCapture(e.pointerId)) move(e);};
  let leg,last;
  function halt(keepAudio=false) {
    if(!keepAudio) replay=0;
    cancelAnimationFrame(timer);
    tour=leg=trace=null;
    el('sceneTrace').textContent='Replay trace';
    el('sceneTour').textContent='Start tour';
  }
  function replayFrame(now) {
    if(!trace || !playing) return;
    trace.time+=Math.max(0,now-last)*.06;
    last=now;
    const rows=captures[room];
    while(trace.index+1<rows.length && trace.time>=rows[trace.index+1][0]) {
      const [,camera,cue,x,z]=rows[++trace.index];
      cut=camera; trace.cue=eventIndex=cue; pos=[x,z];
      update();
    }
    // The final camera row arrives well before the music ends. Changing
    // the replay ID here would reset the SPU delay and interrupt the tail.
    if(trace.index+1===rows.length) { halt(true); update(); return; }
    timer=requestAnimationFrame(replayFrame);
  }
  el('sceneTrace').onclick=()=>{
    if(trace) { halt(); update(); return; }
    halt(); playing=true; replay=++serial;
    trace={time:0,index:-1};
    last=performance.now();
    replayFrame(last);
  };
  function advance(now) {
    if(!playing || !tour) return;
    if(!leg) {
      if(!tour.length) { halt(); return; }
      const [r,c,ev,ms]=tour.shift();
      if(room!==r) enter(r);
      if(r===1) jump(c);
      eventIndex=ev;
      leg={from:pos,to:r===1?pos:(Array.isArray(c)?c:paths[r][c]),ms,elapsed:0};
      update();
    }
    leg.elapsed+=Math.max(0,now-last);
    last=now;
    const t=Math.min(1,leg.elapsed/leg.ms);
    if(leg.from!==leg.to) walk(leg.from.map((v,i)=>Math.round(v+(leg.to[i]-v)*t)));
    if(t===1) leg=null;
    timer=requestAnimationFrame(advance);
  }
  el('sceneTour').onclick=()=>{
    if(tour) { halt(); return; }
    halt(); enter(0); playing=true;
    tour=[...maps[0].areas.map((_,i)=>[0,i,0,3500]),[0,8,0,2200],
      [1,0,0,1800],[1,5,1,8500],[1,1,2,16000],[1,2,3,2200],
      ...alley.map(i=>[2,i,0,3500])];
    last=performance.now();
    advance(last);
  };
  window.toggleScene=el('scenePlay').onclick=()=>{
    if(!cues) return;
    playing=!playing; cancelAnimationFrame(timer); update();
    if(playing && trace) { last=performance.now(); timer=requestAnimationFrame(replayFrame); }
    if(playing && tour) { last=performance.now(); timer=requestAnimationFrame(advance); }
  };
  el('sceneGain').oninput=e=>send('sceneVolume',{gain:Number(e.target.value)});
  el('sceneIntro').onchange=update;
  window.dismissScenes=()=>{ halt(); cues=null; dialog.close(); };
  el('sceneClose').onclick=()=>{window.dismissScenes();send('closeScenes');};
  dialog.oncancel=e=>{e.preventDefault();el('sceneClose').click();};
  window.openScenes=name=>{
    enter(Math.max(0,names.findIndex(n=>'R'+n.slice(0,3)===name.slice(0,4))));
    playing=false; cues=null;
    el('sceneBody').hidden=true;
    el('sceneStatus').textContent='Preparing synchronized mixes…';
    dialog.showModal(); send('openScenes');
  };
  window.sceneFailed=msg=>{halt(); cues=null; el('sceneBody').hidden=true; el('sceneStatus').textContent=msg;};
  window.sceneReady=(data,gain)=>{
    if(!dialog.open) return;
    cues=data; el('sceneGain').value=gain;
    el('sceneStatus').textContent=''; el('sceneBody').hidden=false;
    update();
  };
})();
</script>
"""#
}
