"""Portraits for the Banned Deck: the same models the cards summon, lit like a stage. From godot/:
blender -b --factory-startup -P tools/blender/toy_cards.py   -> assets/textures/toys/card_<id>.png (transparent)
"""
import bpy, sys
from mathutils import Vector as V, Matrix as M
from math import *
from pathlib import Path
root=Path(__file__).resolve().parents[2]
out=root/'assets/textures/toys'
out.mkdir(parents=True,exist_ok=True)
# id: ([model, offset (blender axes), turn, scale], ...), camera direction, zoom, look offset up
SHOTS={
 'monitor':([('monitor',(0,0,0),-.1,1)],(.05,-1,.02),.79,.11),
 'fusion':([('kettle_moth',(0,0,0),.1,1)],(.12,-1,.2),.86,0),
 'bunny':([('bunny',(-.32,.25,0),-.35,.9),('bunny',(.34,.2,0),.4,.85),('bunny',(0,-.12,0),.05,1.15)],(.1,-1,.2),1.0,0),
 'debt':([('wallet',(0,0,0),.25,1)],(.1,-1,.12),.95,0),
 'mat':([('mat',(0,0,0),.0,1.25),('boot',(.05,.42,.02),.5,.62)],(.1,-1,.5),.92,0),
 'clamp':([('clamp',(0,0,0),.35,1)],(.15,-1,.4),.95,0),
 'nurse':([('pal',(0,0,0),.35,1)],(.1,-1,.1),.62,.42),
 'bill':([('bill',(.12,.1,0),.3,1),('bill',(-.2,.25,-.03),-.25,.9)],(0,-1,.12),.92,0),
 'moth':([('mothilda',(0,0,0),.12,1)],(.05,-1,.05),.8,.05),
 'kettle':([('kettle',(0,0,0),.62,1)],(.1,-1,.22),.66,.05),
 'gary':([('gary',(0,0,0),.5,1)],(.1,-1,.02),.6,.0),
 'rent':([('landlord',(0,0,0),.2,1)],(.1,-1,-.12),.58,.22),
}
for name,(models,view,zoom,up) in SHOTS.items():
    if "--" in sys.argv and name not in sys.argv[sys.argv.index("--")+1:]: continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene
    lo=V((99,99,99)); hi=-lo
    for m,at,turn,s in models:
        old=set(sc.objects)
        bpy.ops.import_scene.gltf(filepath=str(root/f'assets/models/toys/{m}.glb'))
        new=[o for o in sc.objects if o not in old]
        place=M.Translation(V(at))@M.Rotation(turn,4,'Z')@M.Scale(s,4)
        for o in new:
            if o.parent is None:o.matrix_world=place@o.matrix_world
        bpy.context.view_layer.update()
        for o in new:
            if o.type!='MESH':continue
            for mat in o.data.materials:
                nt=mat.node_tree; b=nt.nodes.get('Principled BSDF')
                a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name=o.data.color_attributes[0].name
                nt.links.new(a.outputs[0],b.inputs['Base Color'])
                if mat.name.startswith('glow'):
                    nt.links.new(a.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=1.2
            for c in o.bound_box:
                w=o.matrix_world@V(c); lo=V(map(min,lo,w)); hi=V(map(max,hi,w))
    size=(hi-lo).length; ctr=(lo+hi)/2+V((0,0,up*(hi.z-lo.z)))
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
    d=V(view).normalized(); cam.location=ctr+d*size*1.62*zoom; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); cam.data.lens=60; cam.data.clip_end=500
    for e,rot,c in ((3.4,(.85,.25,.5),(1,.9,.75)),(2.6,(1.1,-.3,-2.5),(.5,.65,1)),(1.2,(1.3,0,-.6),(1,.7,.9))):
        l=bpy.data.objects.new('l',bpy.data.lights.new('l','SUN')); l.data.energy=e; l.data.color=c; l.rotation_euler=rot; sc.collection.objects.link(l)
    sc.world=bpy.data.worlds.new('w'); sc.world.use_nodes=True; sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.2,.2,.36,1)
    names=[i.identifier for i in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    sc.render.engine='BLENDER_EEVEE' if 'BLENDER_EEVEE' in names else 'BLENDER_EEVEE_NEXT'
    sc.view_settings.view_transform='Standard'; sc.eevee.taa_render_samples=16; sc.render.film_transparent=True
    sc.render.resolution_x=440; sc.render.resolution_y=330; sc.render.resolution_percentage=100
    sc.render.filepath=str(out/f'card_{name}.png'); bpy.ops.render.render(write_still=True)
