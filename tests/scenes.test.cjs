const fs=require('node:fs'), assert=require('node:assert/strict');
const read=name=>fs.readFileSync(__dirname+'/../'+name,'utf8');
const maps=JSON.parse(read('Sources/RE2PLAY/SceneEvidence.swift').split('"""')[1]);
const web=read('Sources/RE2PLAY/SceneWeb.swift');
const {inside,sweep,center}=new Function(web.slice(web.indexOf('function inside'),web.indexOf('function draw'))+'return {inside,sweep,center}')();
const rows=read('docs/scene-ram.csv').trim().split('\n').slice(1);
for (const [r,{areas}] of maps.entries()) {
  let total=0,match=0,envelope=0,stable=0,origin=0;
  for (const row of rows) {
    const [room,cut,x,z]=row.split(',').map(Number);
    if(room!==100+r)continue;
    total++;
    match+=Number(row.includes(',1,evidence/'));
    envelope+=Number(inside(areas[cut][0],x,z));
    stable+=Number(sweep(areas,cut,[x,z],[x,z])===cut);
    origin+=Number(x===0&&z===0);
  }
  console.log(100+r,{total,match,envelope,stable,origin});
  assert.deepEqual([total,match,envelope,stable,origin],[
    [111,103,106,111,5],[69,69,69,69,0],[36,36,36,36,0]
  ][r]);
  for (const [cut,records] of areas.entries()) {
    for (const gate of records.slice(1)) {
      const p=center(gate);
      assert.equal(sweep(areas,cut,p,p),gate[0]);

    }
  }
}
assert.equal(sweep(maps[0].areas,0,[19007,-2161],[-17644,1926]),5);
assert.equal(sweep(maps[0].areas,5,[-17644,1926],[19007,-2161]),0);

const {paths,alley}=new Function(web.slice(web.indexOf('const paths'),web.indexOf('let room,cut'))+'return {paths,alley}')();
for (const [r,route] of [[0,[0,1,2,3,4,5,6,7,8]],[1,[0,1,2,3,2,4]],[2,alley]]) {
  let cut=0,from=paths[r][0];
  for (const target of route) {
    const to=Array.isArray(target)?target:paths[r][target];
    cut=sweep(maps[r].areas,cut,from,to);
    if(!Array.isArray(target)) assert.equal(cut,target);
    assert.equal(sweep(maps[r].areas,cut,to,to),cut);
    from=to;
  }
}

// Drive the actual automation clock without waiting for wall time or audio output.
const vm=require('node:vm');
const elements={};
function element() {
  return {
    children:[],setAttribute(){},showModal(){this.open=true},close(){this.open=false},
    get childElementCount(){return this.children.length},
    replaceChildren(...nodes){this.children=nodes}
  };
}
let frame,now=0,replay;
const changes=[];
const ctx={
  window:{},document:{getElementById:id=>elements[id]??=element(),createElement:element},
  performance:{now:()=>now},
  requestAnimationFrame:fn=>{frame=fn;return 1},
  cancelAnimationFrame:()=>{frame=null},
  send:(action,data)=>{
    if(action==='sceneChange') {
      replay=data.replay;
      if(data.playing) changes.push([data.room,data.cue]);
    }
  }
};
vm.runInNewContext(web.split('<script>')[1].split('</script>')[0].replace('\\#(SceneEvidence.json)',JSON.stringify(maps)),ctx);
ctx.window.openScenes('R100-0B01');
ctx.window.sceneReady(maps.map(m=>m.labels.map(levels=>({levels}))),0.8);
elements.sceneTour.onclick();
for(let i=0;i<1250 && frame;i++) {
  if(i===50) {
    elements.scenePlay.onclick();
    assert.equal(frame,null);
    now+=20000;
    elements.scenePlay.onclick();
  }
  const next=frame; frame=null;
  next(now+=100);
}
assert.equal(frame,null);
for(const [r,expected] of [[0,[0,1,2,3,4,5,6,7,8]],[1,[0,1,2,3]],[2,[0,1,2,6,7,6,2,3,4,5]]]) {
  const route=changes.filter(([room])=>room===r).map(([,cue])=>cue);
  assert.deepEqual(route.filter((cue,i)=>cue!==route[i-1]),expected);
}

// Both measured replays display the cut before the command, then return
// to manual playback at the last state. A pause must freeze trace time.
for (const [room,delay,after,beforeText,afterText] of [
  [0,252,295,'0','1'], [1,421,475,'1','2']
]) {
  elements.sceneRooms.children[room].onclick();
  ctx.window.sceneReady(maps.map(m=>m.labels.map((_,i)=>({levels:String(i)}))),0.8);
  elements.sceneTrace.onclick();
  const playingID=replay;
  assert.ok(playingID>0);
  frame(now+=delay*1000/60);
  assert.equal(elements.sceneLevels.textContent,beforeText);
  assert.equal(elements.sceneCuts.children.length,maps[room].areas.length);
  elements.scenePlay.onclick();
  now+=2000;
  elements.scenePlay.onclick();
  frame(now+=(after-delay+1)*1000/60);
  assert.equal(elements.sceneLevels.textContent,afterText);
  frame(now+=30000);
  assert.equal(elements.sceneTrace.textContent,'Replay trace');
  assert.equal(replay,playingID);
  elements.scenePlay.onclick();
  elements.scenePlay.onclick();
  assert.equal(replay,playingID);
  elements.sceneCuts.children[0].onclick();
  assert.equal(replay,0);
  assert.equal(frame,null);
}
