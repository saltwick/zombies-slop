"""Night studio. blender -b -t 6 -P tools/blender/props_sheet.py -- old 4 box perk ..."""
import bpy, sys, math, json
from pathlib import Path
from mathutils import Vector as V, Matrix as M
root=Path(__file__).resolve().parents[2]
out=root/'.shots/props'
out.mkdir(exist_ok=True,parents=True)
sheet,cols,*models=sys.argv[sys.argv.index('--')+1:]
folder=root/('assets/orig/models' if sheet=='old' else 'assets/models/props')
cols=int(cols)
rows=math.ceil(len(models)/cols)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=3
sc.cycles.max_bounces=2
sc.cycles.use_denoising=True
sc.render.resolution_x=cols*300
sc.render.resolution_y=rows*310
sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new('Indigo')
sc.world.color=(.022,.03,.084)
sc.world.use_nodes=True
sc.world.node_tree.nodes.get('Background').inputs[0].default_value=(.035,.044,.126,1)
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
bpy.ops.object.camera_add(location=(0,-40,0),rotation=(math.pi/2,0,0))
cam=bpy.context.object
sc.camera=cam
cam.data.type='ORTHO'
cam.data.ortho_scale=max(cols*3.5,rows*3.62)
for rot,w,c in [((.9,-.26,-.62),4.4,(1,.72,.47)),((1.1,.6,.76),2.4,(.4,.52,1)),((-.6,-.26,-.2),6,(.22,.56,1))]:
    bpy.ops.object.light_add(type='SUN',rotation=rot)
    sun=bpy.context.object.data
    sun.energy=w
    sun.color=c
    sun.angle=.32
    sun.use_shadow=False
for i,key in enumerate(models):
    name=key.split(':')[0]
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(folder/(name+'.glb')))
    obs=list(bpy.context.selected_objects)
    for ob in obs:
        ob.rotation_mode='XYZ'
        if key.endswith(':walk'):
            if ob.name.startswith('leg'):
                ob.location.z-=.59
                ob.rotation_euler.x=.43 if 'L' in ob.name else -.24
            if ob.name.startswith('brow'): ob.rotation_euler.y= .75 if 'L' in ob.name else -.75
        if key.endswith(':open') and ob.name.startswith('lid'): ob.rotation_euler.x= -1.32
    bpy.context.view_layer.update()
    tilt=.46 if name.startswith(('pickup','box_spot','puddle','slide','pool','bridge')) else .26
    R=M.Rotation(tilt,3,'X')@M.Rotation(.42,3,'Z')
    pts=[R@(ob.matrix_world@v.co) for ob in obs if ob.type=='MESH' for v in ob.data.vertices]
    low=V([min(p[k] for p in pts) for k in range(3)])
    high=V([max(p[k] for p in pts) for k in range(3)])
    k=min(3.12/(high.x-low.x),2.99/(high.z-low.z))
    x=(i%cols+.5-cols/2)*3.5
    z=(rows/2-i//cols-.5)*3.62
    trans=M.Translation(V((x,0,z+.13))-k*(high+low)/2)@R.to_4x4()@M.Scale(k,4)
    for ob in obs:
        if ob.parent is None: ob.matrix_world=trans@ob.matrix_world
    bpy.ops.object.text_add(location=(x,-5,z-1.65),rotation=(math.pi/2,0,0))
    font=bpy.context.object.data
    font.body=key
    font.size=.185
    font.align_x='CENTER'
sc.render.filepath=str(out/(sheet+'.png'))
bpy.ops.render.render(write_still=True)
