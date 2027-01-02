const assert = require('node:assert/strict')
const orbit = require('node:vm').runInNewContext(require('node:fs').readFileSync('Orbit.js','utf8') + '\nthis')
assert.equal(orbit.index(-1,4),3)
assert.equal(orbit.index(7.7,4),0)
assert.equal(orbit.index(1,1),0)
assert.equal(orbit.index(0,0),-1)
const win = (id, ws, extra={}) => ({focusHistoryID:id, workspace:{id:ws},mapped:true,...extra})
const list = [win(4,5),win(2,-99),win(3,3,{hidden:true}),win(1,2),win(0,1),win(5,1,{tags:['canvas-ignore']}),win(6,1,{mapped:false}),win(-1,4)]
assert.deepEqual(Array.from(orbit.windows(list),w=>w.focusHistoryID),[0,1,4,-1])

// Six evenly spaced planes orbit a stationary selection. Positive Z faces the viewer.
const pose = (i, phase, spin=0) => orbit.pose(i,7,phase,spin)
assert.equal(pose(0,0).z,0)
assert.equal(pose(0,0,1).x,0)
assert.ok(pose(1,0).z>0 && pose(4,0).z<0)
assert.ok(pose(1,0,.1).x>pose(1,0).x && pose(4,0,.1).x<pose(4,0).x)
assert.equal(pose(1,1).x,0)
assert.equal(pose(1,1).y,0)
assert.ok(orbit.pose(0,1,1,0).center===1)
assert.ok(orbit.pose(1,2,0,0).z<0)
assert.ok(orbit.pose(0,2,.5,0).x*orbit.pose(1,2,.5,0).x<0)

// A single satellite must clear the central preview, even behind it.
for (let k=0;k<72;k++) {
    const p = orbit.pose(1,2,0,k*Math.PI/36)
    const w = 1-p.z/1100
    assert.ok(Math.abs(p.x)/w > 125+84/w || Math.abs(p.y)/w > 91+59/w)
}
const screen = {x: 640, y: 0, width: 1280, height: 1024, scale: 1}
const seen = (x,y) => orbit.intersects({at:[x,y],size:[680,490]}, screen)
assert.equal(seen(-1250,20),false)
assert.equal(seen(-40,20),false)
assert.equal(seen(-39,20),true)
assert.equal(seen(700,130),true)
assert.equal(seen(700,1024),false)
assert.equal(orbit.intersects({},screen),false)

// At 25%, a distant logical window starts at its projected screen rectangle.
const camera = {active:true, scale:.25, x:1369.25, y:726.25, monitorX:0, monitorY:0}
const screen5 = {x:0, y:0, activeWorkspace:{id:5}}
const distant = {workspace:{id:5}, at:[-2357,-1125],size:[1440,756]}
const rect = orbit.windowRect(distant,screen5,camera)
assert.deepEqual({...rect},{x:780,y:445,w:360,h:189})
assert.deepEqual({...orbit.windowRect({...distant,pinned:true},screen5,camera)},{x:-2357,y:-1125,w:1440,h:756})
assert.deepEqual({...orbit.windowRect(distant,screen5,{...camera,workspace:2})},{x:-2357,y:-1125,w:1440,h:756})
assert.deepEqual({...orbit.windowRect(distant,screen5,null)},{x:-2357,y:-1125,w:1440,h:756})
assert.deepEqual({...orbit.windowRect({...distant,workspace:{id:2}},screen5,camera)},{x:-2357,y:-1125,w:1440,h:756})
assert.deepEqual({...orbit.windowRect(distant,{...screen5,activeWorkspace:{id:2}},camera)},{x:-2357,y:-1125,w:1440,h:756})
const external = {x:640,y:0,activeWorkspace:{id:5}}
assert.deepEqual({...orbit.windowRect({workspace:{id:5},at:[-1360,100],size:[800,400]},external,{active:true,scale:.5,x:1040,y:0,monitorX:640,monitorY:0})},{x:40,y:50,w:400,h:200})

// Confirmation is the only path that may dispatch focus or pan the canvas.
const canvas = {address:'0x123',workspace:2,floating:true,canvas:true}
assert.equal(orbit.focusCommand(false, canvas), null)
assert.equal(orbit.focusCommand(true, undefined), null)
assert.equal(orbit.focusCommand(true, {...canvas,address:'not-a-window'}), null)
assert.deepEqual(Array.from(orbit.focusCommand(true,canvas)), ['hyprctl','dispatch','hl.dsp.focus({window="address:0x123"})'])
assert.deepEqual(Array.from(orbit.focusCommand(true,canvas,'/test/center.py').slice(-2)),['0x123','/test/center.py'])
for (const exception of [{canvas:false},{floating:false},{pinned:true}])
    assert.equal(orbit.focusCommand(true,{...canvas,...exception}, "/test/center.py")[0],'hyprctl')
assert.equal(orbit.canvasMember({tags:['canvas-tiled']}),true)
assert.equal(orbit.canvasMember({tags:['canvas-float_-200_10_800_600']}),true)
assert.equal(orbit.canvasMember({tags:['canvas-ignore']}),false)
assert.equal(orbit.canvasMember({workspace:{id:5}}),false)
