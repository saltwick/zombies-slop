"""From godot/: blender -b --factory-startup -P tools/blender/props.py [-- batch ...].
Coordinates and dimensions in game metres. XY profiles look towards +Z.
"""
import bpy, json, sys, re, os
from mathutils import Vector as V, Matrix as M
from math import sin,cos,pi,tau,sqrt
from pathlib import Path
root=Path(__file__).resolve().parents[2]
dest=root/'assets/models/props'
dest.mkdir(exist_ok=True,parents=True)
shots=root/'.shots/props'
shots.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
S=(-1,1)
ink='211e37'; tar='322944'; navy='344361'; iron='566783'; tin='94adbf'; silver='d3e5df'
ivory='fff1c3'; white='fffcef'; gold='ffb730'; brass='c07538'; lemon='ffdf55'; amber='fa742c'
red='ec3947'; wine='9e2343'; pink='ff69a7'; plum='683372'; violet='a36afa'; sky='5eabfa'
mint='82ffd2'; aqua='30dee3'; teal='22868d'; jade='41c68b'; lime='b5e452'; moss='52745f'
wood='8c4530'; oak='c5743f'; pine='e5a35a'; bark='522f36'; stone='74748a'; ash='aaacc4'
def rgb(color):
    return tuple((int(color[i:i+2],16)/255)**2.2 for i in (0,2,4))
def glow(color): return '+'+color
def point(p):return V((p[0],-p[2],p[1]))
def rot(a):return M.Rotation(a,3,'Z') if isinstance(a,(float,int)) else a
def tilt(a):return M.Rotation(a,3,'X')
def yaw(a):return M.Rotation(a,3,'Y')
def mat(name,emission=None,alpha=1):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    m.use_backface_culling=True
    nt=m.node_tree
    shader=nt.nodes.get('Principled BSDF')
    node=nt.nodes.new('ShaderNodeVertexColor')
    nt.links.new(node.outputs[0],shader.inputs['Base Color'])
    shader.inputs['Roughness'].default_value=.64
    if emission:
        shader.inputs['Emission Color'].default_value=(*rgb(emission),1)
        shader.inputs['Emission Strength'].default_value=2.2
    if alpha!=1:
        shader.inputs['Alpha'].default_value=alpha
        m.surface_render_method='BLENDED'
    return m
chart={}
def start(light=mint):
    global groups,materials,transform
    groups={}
    transform=M.Identity(4)
    materials={'':mat('paint'),'+':mat('glow',light),'~':mat('glass',None,.14)}
    part('body')
def part(name='body',pivot=(0,0,0)):
    global current
    current=groups.setdefault(name,(V(pivot),[],[],[],[]))
def geo(c,pts,faces):
    pivot,v,f,tints,slots=current
    off=len(v)
    pts=[transform@V(p) for p in pts]
    v.extend(pts)
    f.extend(tuple(i+off for i in face) for face in faces)
    slot=c[0] if c[0] in '+~' else ''
    slots.extend([slot]*len(faces))
    base=rgb(c[-6:])
    low=min(p.y for p in pts)
    height=max(p.y for p in pts)-low
    for p in pts:
        fade=1 if slot else .7+.32*(p.y-low)/max(.01,height)+.08*min(p.y,2)
        tints.append(tuple(min(1,ch*fade) for ch in base)+(1,))
def loft(c,rings,cap=True,loop=False):
    n=len(rings[0])
    f=[]
    for j in range(len(rings)-1+loop):
        k=(j+1)%len(rings)
        for i in range(n):
            a=(i+1)%n
            f.append((j*n+i,j*n+a,k*n+a,k*n+i))
    if cap:
        f.extend([tuple(reversed(range(n))),tuple(range((len(rings)-1)*n,len(rings)*n))])
    geo(c,sum(rings,[]),f)
def profile(c,x,y,z,pts,d=.05,a=0):
    r=rot(a)
    if sum(u[0]*v[1]-u[1]*v[0] for u,v in zip(pts,pts[1:]+pts[:1]))<0:pts=pts[::-1]
    loft(c,[[V((x,y,z))+r@V((u,v,s*d/2)) for u,v in pts] for s in S])
def B(c,x,y,z,w,h,d,b=0,a=0):
    u,v=w/2,h/2
    b=min(.95*u,.95*v,b)
    pts=[(-u,-v),(u,-v),(u,v),(-u,v)] if not b else [(-u+b,-v),(u-b,-v),(u,b-v),(u,v-b),(u-b,v),(b-u,v),(-u,v-b),(-u,b-v)]
    profile(c,x,y,z,pts,d,a)
def axis(p,q,n):
    normal=(V(q)-V(p)).normalized()
    u=normal.orthogonal().normalized()
    v=normal.cross(u)
    return [u*cos(tau*i/n)+v*sin(tau*i/n) for i in range(n)]
def rod(c,p,q,r,t=None,n=6):
    dirs=axis(p,q,n)
    loft(c,[[V(end)+a*dir for dir in dirs] for end,a in [(p,r),(q,t if t!=None else r)]])
def Y(c,x,y,z,r,h,t=None,n=8): rod(c,(x,y-h/2,z),(x,y+h/2,z),r,t,n)
def Z(c,x,y,z,r,d=.05,t=None,n=8):rod(c,(x,y,z-d/2),(x,y,z+d/2),r,t,n)
def lathe(c,x,z,levels,n=10):
    loft(c,[[V((x+r*cos(i*tau/n),y,z-r*sin(i*tau/n))) for i in range(n)] for y,r in levels])
def ball(c,x,y,z,r,h=None,d=None,n=7):
    loft(c,[[V((x+r*k*cos(i*tau/n),y+(h or r)*u,z-(d or r)*k*sin(i*tau/n))) for i in range(n)] for u,k in [(-1,.39),(-.2,1),(.54,.86),(1,.36)]])
def ring(c,x,y,z,r,thick,d=None,n=12,a=0):
    # Octagonal ferrules and neon trims. Local bore axis is Z.
    h=(d or thick)/2
    R=rot(a)
    loft(c,[[V((x,y,z))+R@V((k*cos(tau*i/n),k*sin(tau*i/n),v)) for i in range(n)] for k,v in [(r,-h),(r,h),(r-thick,h),(r-thick,-h)]],False,True)
def rim(c,x,y,z,r,w,h=None,n=12):ring(c,x,y,z,r,w,h,n,tilt(pi/2))
def path(c,pts,r,n=5):
    for p,q in zip(pts,pts[1:]):rod(c,p,q,r,n=n)
def star(c,x,y,z,s,d=.05,n=5):
    profile(c,x,y,z,[(s*(1 if i%2==0 else .48)*sin(pi*i/n),s*(1 if i%2==0 else .48)*cos(pi*i/n)) for i in range(n*2)],d)
def bolt(c,x,y,z,s,d=.05):
    profile(c,x,y,z,[(u*s,v*s) for u,v in [(.38,1),(-.65,-.14),(-.06,-.14),(-.33,-1),(.69,.18),(.06,.18)]],d)
def save(name):
    objs=[]
    mins=[min(v[i] for _,vs,*_ in groups.values() for v in vs) for i in range(3)]
    maxs=[max(v[i] for _,vs,*_ in groups.values() for v in vs) for i in range(3)]
    tris=0
    for key,(pivot,vs,fs,cs,slots) in groups.items():
        if not vs:continue
        me=bpy.data.meshes.new(key)
        me.from_pydata([point(v-pivot) for v in vs],[],fs)
        attr=me.color_attributes.new(name='paint',type='BYTE_COLOR',domain='POINT')
        for v,c in zip(attr.data,cs):v.color=c
        palette=list(dict.fromkeys(slots))
        for slot in palette:me.materials.append(materials[slot])
        for poly,slot in zip(me.polygons,slots):poly.material_index=palette.index(slot)
        me.update()
        tris+=len(me.loop_triangles)
        obj=bpy.data.objects.new(key,me)
        bpy.context.scene.collection.objects.link(obj)
        obj.location=point(pivot)-V((0,0,mins[1]))
        objs.append(obj)
    path=dest/(name+'.glb')
    tmp=shots/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(tmp),export_format='GLB',export_yup=True,export_animations=False,export_vertex_color='ACTIVE',export_all_vertex_colors=False,export_materials='EXPORT')
    if path.exists() and tmp.read_bytes()==path.read_bytes(): tmp.unlink()
    else:tmp.replace(path)
    for obj in objs:
        mesh=obj.data
        bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.meshes.remove(mesh)
    for m in materials.values():bpy.data.materials.remove(m)
    chart[name]=[tris,*[round(b-a,3) for a,b in zip(mins,maxs)]]
    print('BUILT',name,*chart[name],flush=True)
def publish():
    # Preserve all other owners' formatting, including nested objects.
    file=root/'data/assets.json'
    data=file.read_text() if file.exists() else '{}'
    props={p.stem:'res://assets/models/props/'+p.name for p in sorted(dest.glob('*.glb'))}
    if 'rune' in props: props['flipflop']=props['rune']
    if 'altar_tutor' in props: props['tutor']=props['altar_tutor']
    obj=json.dumps(props,indent=2).replace('\n','\n  ')
    match=re.search(r'"props"\s*:\s*',data)
    if match:
        _,n=json.JSONDecoder().raw_decode(data,match.end())
        new=data[:match.end()]+obj+data[n:]
    else:
        end=data.rindex('}')
        new=data[:end].rstrip()+(',' if json.loads(data) else '')+'\n  "props": '+obj+'\n}\n'
    assert json.loads(new)['props']==props
    if data!=new:
        if file.exists() and file.read_text()!=data:raise RuntimeError('Concurrent manifest change. Rerun.')
        file.write_text(new)
    stats=shots/'metrics.json'
    prior=json.loads(stats.read_text()) if stats.exists() else {}
    stats.write_text(json.dumps(prior|chart,indent=1))
requested=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
for batch in ['claw','shop','perks','schools','toys','town','pier','pool','resort','blocks','fun','case','attractions']:
    file=Path(__file__).with_name('props_'+batch+'.py')
    if (not requested or batch in requested) and file.exists():
        exec(compile(file.read_text(),str(file),'exec'))
        publish()
