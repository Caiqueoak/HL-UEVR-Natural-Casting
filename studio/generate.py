import json, math
from pathlib import Path
from lupa.lua54 import LuaRuntime
root=Path(__file__).resolve().parent.parent
lua=LuaRuntime(unpack_returned_tuples=True)
lua.globals().scripts=(root/'scripts').as_posix()
lua.execute('package.path=scripts.."/?.lua;"..package.path; individual=require("helpers/individual_casting")')
spell='Spell_TransformationOverland'
def pose(x,y,z,a=0):
    a=math.radians(a)
    return dict(x=x,y=y,z=z,fx=1,fy=0,fz=0,px=0,py=-math.cos(a),pz=math.sin(a))
def generate(hz=72,dx=25,dy=0,dz=0,twist=60,duration=.65):
    n=math.ceil(hz*duration)
    frames=[]
    for i in range(n+1):
        t=i/n; s=t*t*(3-2*t)
        frames.append(dict(time=i/hz,wand=pose(30+dx*s,20+dy*s,-40+dz*s+3*math.sin(math.pi*s),twist*s),off=pose(30,-25,-35)))
    return frames
def classify(frames):
    r=lua.globals().individual.classify(lua.table_from(frames,recursive=True),lua.table_from({'cancel':True}),1)
    return r[0] if isinstance(r,tuple) else r
for hz in (30,72,120):
    assert classify(generate(hz))==spell
    assert classify(generate(hz,twist=0))!=spell
spatial=[]
for x in range(5,41,5):
    print(f"Spatial sampling: {(x//5-1)*121}/968", flush=True)
    for y in range(-25,26,5):
        for z in range(-25,26,5):
            f=generate(dx=x,dy=y,dz=z); r=classify(f)
            spatial.append(dict(position=f[-1]['wand'],accepted=r==spell,result=r or 'No match'))
angular=[dict(angle=a,accepted=classify(generate(twist=a))==spell) for a in range(-120,121,5)]
output=Path(__file__).with_name('gesture.json')
tmp=output.with_suffix('.tmp')
tmp.write_text(json.dumps(dict(frames=generate(120),spatial=spatial,angular=angular)))
tmp.replace(output)
print('Production classifier assertions passed at 30, 72, 120 Hz')