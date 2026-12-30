"""Millimetre workshop. Points are (right, up, distance towards muzzle).
One flat mesh per animated pivot, vertex paint plus reserved material slots.
"""
import bpy, bmesh, json, struct, re
from mathutils import Vector as V, Matrix
from math import pi, sin, cos, sqrt, tau
from pathlib import Path
from contextlib import contextmanager
from collections import defaultdict

root = Path(__file__).resolve().parents[2]
out = root / 'assets/models/arms'
out.mkdir(parents=True, exist_ok=True)
sides = (-1,1)
X,Y,D = V((1,0,0)),V((0,1,0)),V((0,0,1))
origin = (0,0,0)
def b(p):
    x,y,d = p
    return V((x,d,y))*.001

ink='19192d'; rubber='29273e'; iron='404561'; blue='566787'; steel='9faec6'; ice='d7f1ff'
bone='ffe8b9'; white='fff6e3'; gold='ffb139'; sun='ffe77c'; copper='b85b32'
oak='663437'; cedar='ab5031'; honey='e18b43'; plum='5d285d'; wine='89263b'
red='e63a44'; pink='ff598e'; rose='ffb3af'; teal='18717a'; aqua='3ed4bf'; mint='acffd5'
green='7bbe46'; lime='deef54'; navy='354397'; sky='3397ed'; grape='7040bc'; lilac='bc93ff'
tier='@9caabe'
def pack(c): return '#'+c
def glow(c): return '*'+c
led=glow('6cfff0'); uv=glow('db75ff'); ember=glow('ff732d')
palette={}
def init():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for key,name in [('', 'enamel'),('@','accent'),('#','pack'),('*','filament')]:
        m=bpy.data.materials.new(name)
        m.use_nodes=True
        p=m.node_tree.nodes.get('Principled BSDF')
        p.inputs['Base Color'].default_value=(1,1,1,1)
        p.inputs['Roughness'].default_value=.46 if key!='@' else .32
        p.inputs['Metallic'].default_value={'':.14,'#':.12,'@':.19,'*':.04}[key]
        if key=='*':
            p.inputs['Emission Color'].default_value=(.18,.18,.18,1)
            p.inputs['Emission Strength'].default_value=1
        m.use_backface_culling=True
        palette[key]=m

class Batch:
    def __init__(self):
        self.verts=[]; self.faces=[]; self.paint=[]
    def add(self,c,v,f):
        n=len(self.verts)
        pts=[offset+rot@V(p) for p in v]
        self.verts.extend(pts)
        self.faces.extend(tuple(n+i for i in a) for a in f)
        colors=c if isinstance(c,list) else [c]*len(f)
        assert len(colors)==len(f)
        self.paint.extend(colors)
    def build(self,name,pivot):
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata([b(v-pivot) for v in self.verts],[],self.faces)
        # A mirror on a local workshop frame can reverse winding.
        bm=bmesh.new(); bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        assert all(e.is_manifold for e in bm.edges), name
        bm.to_mesh(mesh); bm.free()
        # A tight end bevel can fold back over itself on the tiniest details.
        # Validate each actual triangle as well as the manifold source faces.
        mesh.calc_loop_triangles()
        for tri in mesh.loop_triangles:
            assert tri.area > 0 and tri.normal.dot(mesh.polygons[tri.polygon_index].normal)>0, name
        colors=mesh.color_attributes.new(name='paint',type='BYTE_COLOR',domain='CORNER')
        uvmap=mesh.uv_layers.new(name='UVMap')
        keys=list(dict.fromkeys(c[:-6] for c in self.paint))
        for k in keys: mesh.materials.append(palette[k])
        for poly,c in zip(mesh.polygons,self.paint):
            poly.material_index=keys.index(c[:-6])
            rgb=tuple(a/255 for a in bytes.fromhex(c[-6:]))
            axis=max(range(3),key=lambda i:abs(poly.normal[i]))
            for j in poly.loop_indices:
                v=self.verts[mesh.loops[j].vertex_index]
                # Painted violet shadows and bright enamel ridges, even in unlit menus.
                k=min(1.14,max(.72,.94+.0010*(v.y-34)+.073*poly.normal.z))
                colors.data[j].color_srgb=(*[min(1,x*k+(1-k)*t) for x,t in zip(rgb,(.03,.03,.13))],1.)
                uvmap.data[j].uv=((v.z if axis!=1 else v.x)/128,(v.y if axis!=2 else v.x)/128)
        return mesh

batches=defaultdict(Batch)
pivots={}
empties={}
rot=Matrix.Identity(3)
offset=V(origin)
current='body'
@contextmanager
def part(name,p=origin):
    global current
    prev=current;current=name
    pivots.setdefault(name,offset+rot@V(p))
    yield
    current=prev

@contextmanager
def frame(p=origin,a=0,axis='X',scale=(1,1,1)):
    global rot,offset
    old=(rot,offset)
    offset=offset+rot@V(p)
    rot=rot@Matrix.Rotation(a,3,axis)@Matrix.Diagonal(V(scale))
    yield
    rot,offset=old

def mark(name,p):
    empties[name]=offset+rot@V(p)

def sockets(d,h,sight,support,right=origin,x=0):
    mark('muzzle',(x,h,d))
    mark('hand_l',support);mark('hand_r',right)
    mark('eject',(39,h,42));mark('sight',(0,sight,-35))

def loft(c,rings,loop=False):
    n=len(rings[0]);m=len(rings)
    faces=[]
    for j in range(m if loop else m-1):
        for i in range(n):
            a=j*n+i;u=j*n+(i+1)%n
            faces.append((a,u,(u+n)%(n*m),(a+n)%(n*m)))
    if not loop: faces.extend([tuple(reversed(range(n))),tuple(range(n*(m-1),n*m))])
    batches[current].add(c,[p for row in rings for p in row],faces)

def box(c,x,y,d,w,h,l,r=0,a=0,axis='X'):
    """Clipped corners and inset shoulders on both ends."""
    R=Matrix.Rotation(a,3,axis)
    center=V((x,y,d))
    def row(z,b):
        u,v=w/2-b,h/2-b
        k=r-b
        pts=[(-u,-v),(u,-v),(u,v),(-u,v)] if not r else [
            (-u+k,-v),(u-k,-v),(u,-v+k),(u,v-k),(u-k,v),(-u+k,v),(-u,v-k),(-u,-v+k)]
        return [center+R@V((i,j,z)) for i,j in pts]
    r=min(r,w*.46,h*.46)
    e=min(.52*r,l*.32)
    loft(c,[row(-l/2,e),row(-l/2+e,0),row(l/2-e,0),row(l/2,e)] if r else [row(-l/2,0),row(l/2,0)])

def circle(n):
    return [(cos(tau*i/n),sin(tau*i/n)) for i in range(n)]
def rod(c,p,q,r,t=None,n=10,bev=0):
    u=V(q)-V(p);length=u.length;u.normalize()
    v=u.orthogonal().normalized();w=u.cross(v)
    t=r if t is None else t
    e=min(bev,length*.3,r*.45,t*.45)
    rows=[(0,r-e),(e,r),(length-e,t),(length,t-e)] if e else [(0,r),(length,t)]
    loft(c,[[V(p)+u*d+(v*a+w*b)*s for a,b in circle(n)] for d,s in rows])
def tube(c,start,end,r,h=85,x=0,t=None,n=12,bev=0):
    rod(c,(x,h,start),(x,h,end),r,t,n,bev)
def pole(c,x,y,z,d,r,t=None,n=12,bev=0):
    rod(c,(x,y,d),(x,z,d),r,t,n,bev)
def chain(c,points,r,n=8):
    for p,q in zip(points,points[1:]):rod(c,p,q,r,n=n)
def ball(c,x,y,d,w,h=None,l=None,n=10):
    # Rounded ends with tiny planar caps, no degenerate pole triangles.
    steps=max(4,n//2)
    loft(c,[[(x+w*a*sin(u),y+(h or w)*b*sin(u),d+(l or w)*cos(u)) for a,b in circle(n)]
        for u in [.15+(pi-.3)*i/steps for i in range(steps+1)]])
def ring(c,x,y,d,r,t,n=16,axis='Z',k=6):
    with frame((x,y,d),0 if axis=='Z' else pi/2,'Y' if axis=='X' else 'X'):
        loft(c,[[((r+t*u)*a,(r+t*u)*b,t*v) for u,v in circle(k)] for a,b in circle(n)],True)
def plate(c,x,w,points):
    loft(c,[[(x+s*w/2,y,d) for d,y in points] for s in sides])

def save(name):
    for key,batch in batches.items():
        pivot=pivots.get(key,V(origin))
        obj=bpy.data.objects.new(key,batch.build(key,pivot))
        bpy.context.collection.objects.link(obj);obj.location=b(pivot)
    for key,p in empties.items():
        obj=bpy.data.objects.new(key,None)
        bpy.context.collection.objects.link(obj);obj.location=b(p)
    target=out/(name+'.glb')
    file=root/'.shots/arms'/(name+'.glb')
    file.parent.mkdir(exist_ok=True,parents=True)
    bpy.ops.export_scene.gltf(filepath=str(file),export_format='GLB',export_yup=True,
        export_vertex_color='ACTIVE',export_all_vertex_colors=False,
        export_cameras=False,export_animations=False,export_lights=False,
        export_tangents=False,export_unused_images=False)
    with file.open('rb') as f:
        f.seek(12);size=struct.unpack('<I',f.read(4))[0];f.seek(20)
        info=json.loads(f.read(size))
    # Seed import settings before Godot sees a new file. Keep existing UIDs.
    cfg=target.with_suffix('.glb.import')
    if not cfg.exists():
        cfg.write_text('[remap]\nimporter="scene"\n[params]\nmeshes/generate_lods=false\nimport_script/path="res://tools/blender/arms_import.gd"\n')
    if target.exists() and target.read_bytes()==file.read_bytes(): file.unlink()
    else: file.replace(target)
    primitives=[p for m in info['meshes'] for p in m['primitives']]
    assert all('COLOR_0' in p['attributes'] for p in primitives)
    tris=sum(info['accessors'][p['indices']]['count']//3 for p in primitives)
    print('EXPORT',name,tris,' '.join(batches))
    for obj in list(bpy.data.objects): bpy.data.objects.remove(obj,do_unlink=True)
    for mesh in list(bpy.data.meshes): bpy.data.meshes.remove(mesh)
    pivots.clear();batches.clear();empties.clear()

def publish():
    path=root/'data/assets.json'
    src=path.read_text() if path.exists() else '{}'
    table={p.stem:'res://assets/models/arms/'+p.name for p in sorted(out.glob('*.glb'))}
    block=json.dumps(table,indent=2).replace('\n','\n  ')
    match=re.search(r'"arms"\s*:\s*',src)
    if match:
        i=match.end()
        _,j=json.JSONDecoder().raw_decode(src,i)
        result=src[:i]+block+src[j:]
    else:
        result=src.rstrip()[:-1].rstrip()+(',' if json.loads(src) else '')+'\n  "arms": '+block+'\n}\n'
    assert json.loads(result)==dict(json.loads(src),arms=table)
    if src!=result:path.write_text(result)
