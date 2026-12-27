import bpy, math, os, sys
from mathutils import Vector

# Blender batch asset generator for YEMG RACING.
# Output: one GLB per passenger tricycle and one GLB per circuit.
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
out = args[0] if args else "godot/assets/blender"
def reset():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
def mat(name, color, metallic=0.0, rough=0.55):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Metallic"].default_value=metallic; p.inputs["Roughness"].default_value=rough
    return m
PAINT=mat("Automotive enamel",(0.05,0.42,0.19),0.42,0.28)
YELLOW=mat("Taxi yellow",(0.92,0.62,0.035),0.32,0.3)
RED=mat("Cuban red",(0.68,0.08,0.045),0.3,0.32)
BLUE=mat("Electric blue",(0.035,0.25,0.72),0.35,0.28)
RUBBER=mat("Tyre rubber",(0.018,0.02,0.022),0.0,0.88)
METAL=mat("Brushed steel",(0.42,0.46,0.5),0.82,0.28)
DARK=mat("Frame black",(0.035,0.045,0.05),0.25,0.65)
SEAT=mat("Seat vinyl",(0.09,0.075,0.06),0.0,0.8)
GLASS=mat("Tinted glass",(0.09,0.22,0.28),0.15,0.18)
CANOPY=mat("Canvas canopy",(0.16,0.2,0.22),0.0,0.92)
SOLAR=mat("Solar cells",(0.018,0.045,0.12),0.65,0.22)

def cube(name, loc, scale, material, bevel=0.06):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod=o.modifiers.new("Soft formed edges","BEVEL"); mod.width=bevel; mod.segments=3
        o.modifiers.new("Weighted corner normals","WEIGHTED_NORMAL")
    o.data.materials.append(material); return o
def uv(name, loc, scale, material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=loc); o=bpy.context.object; o.name=name; o.scale=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); o.data.materials.append(material); return o
def rod(name,a,b,r,material):
    d=Vector(b)-Vector(a); mid=(Vector(a)+Vector(b))*0.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=r, depth=d.length, location=mid)
    o=bpy.context.object; o.name=name; o.rotation_mode="QUATERNION"; o.rotation_quaternion=d.to_track_quat("Z","Y"); o.data.materials.append(material); return o
def wheel(name,x,y,z,r):
    bpy.ops.mesh.primitive_torus_add(major_radius=r*0.78, minor_radius=r*0.22, major_segments=32, minor_segments=12, location=(x,y,z), rotation=(math.pi/2,0,0))
    o=bpy.context.object; o.name=name; o.data.materials.append(RUBBER)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=r*0.58, depth=0.12, location=(x,y,z), rotation=(math.pi/2,0,0))
    hub=bpy.context.object; hub.name=name+"_rim"; hub.data.materials.append(METAL)
def export(path):
    os.makedirs(os.path.dirname(path),exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)

def vehicle(kind, path):
    reset()
    paint={"classic":PAINT,"moto":YELLOW,"solar":RED,"eco":BLUE}[kind]
    # Local convention: vehicle length along Y; passenger module behind driver.
    cube("Lower chassis",(0,0,0.42),(1.25,2.65,0.18),DARK)
    if kind=="classic":
        for x in (-0.62,0.62):
            rod("Tubular side rail",(x,-1.0,0.48),(x,0.65,0.48),0.045,METAL)
        cube("Passenger floor",(0,-0.25,0.64),(1.22,1.45,0.14),paint)
        cube("Double passenger bench",(0,-0.28,0.82),(1.08,0.72,0.22),SEAT)
        cube("Backrest",(0,-0.92,1.05),(1.08,0.16,0.62),SEAT)
        for x in (-0.68,0.68):
            for y in (-0.95,0.62):
                rod("Canopy upright",(x,y,0.82),(x,y,1.82),0.035,METAL)
        cube("Canvas roof",(0,-0.16,1.88),(1.75,1.95,0.16),CANOPY,0.12)
        cube("Driver saddle",(0,0.9,0.92),(0.42,0.48,0.14),SEAT)
        rod("Handlebar",(-0.42,1.12,1.16),(0.42,1.12,1.16),0.035,DARK)
    elif kind=="moto":
        uv("Front engine cowling",(0,0.8,0.95),(0.68,0.58,0.55),paint)
        cube("Front windscreen",(0,1.12,1.48),(0.92,0.08,0.62),GLASS,0.1)
        cube("Passenger cabin",(0,-0.35,1.12),(1.42,1.65,1.15),paint,0.22)
        cube("Cabin roof",(0,-0.35,1.78),(1.55,1.78,0.16),CANOPY,0.12)
        cube("Passenger seat",(0,-0.48,1.05),(1.1,0.7,0.22),SEAT)
        for x in (-0.62,0.62): cube("Side window",(x,-0.25,1.48),(0.035,0.92,0.42),GLASS,0.03)
        cube("Front bumper",(0,1.34,0.56),(1.45,0.16,0.18),METAL)
    elif kind=="solar":
        cube("Battery enclosure",(0,0.15,0.68),(1.05,0.9,0.45),DARK)
        cube("Passenger body",(0,-0.42,1.05),(1.42,1.48,0.92),paint,0.2)
        cube("Front windscreen",(0,0.78,1.5),(1.02,0.08,0.52),GLASS,0.08)
        for x in (-0.55,0.55): rod("Roof support",(x,-1.02,0.95),(x,-1.02,1.85),0.04,METAL)
        cube("Solar roof",(0,-0.12,1.92),(1.62,2.1,0.14),SOLAR,0.05)
        for x in (-0.48,-0.16,0.16,0.48): cube("Solar cell",(x,-0.12,2.0),(0.27,1.78,0.015),BLUE,0.005)
        cube("Bench",(0,-0.5,1.1),(1.08,0.62,0.2),SEAT)
    else:
        cube("Eco passenger pod",(0,-0.35,1.08),(1.5,1.62,1.02),paint,0.26)
        cube("Panoramic windshield",(0,0.55,1.55),(1.24,0.07,0.55),GLASS,0.1)
        cube("Floating roof",(0,-0.15,1.9),(1.72,2.05,0.16),CANOPY,0.16)
        for x in (-0.7,0.7): rod("Roof pillar",(x,-0.9,0.92),(x,-0.9,1.86),0.045,METAL)
        cube("Rear bench",(0,-0.55,1.0),(1.1,0.7,0.2),SEAT)
        cube("Front bumper",(0,1.18,0.55),(1.45,0.16,0.18),METAL)
    # Three-wheel layout: two rear wheels and one front steering wheel.
    wheel("Rear wheel L",-0.72,-0.78,0.43,0.43); wheel("Rear wheel R",0.72,-0.78,0.43,0.43)
    wheel("Front wheel",0,1.0,0.43,0.39)
    export(path)

TRACKS={
"neon_city":[(-42,-30),(-10,-48),(34,-42),(48,-8),(28,30),(-18,42),(-48,12)],
"desert_run":[(-60,-12),(-35,-38),(10,-34),(48,-12),(58,22),(18,44),(-30,32)],
"coastline":[(-50,-40),(-12,-48),(32,-24),(48,8),(24,42),(-12,48),(-48,16)],
"mountain_pass":[(-42,42),(-50,10),(-28,-26),(0,-42),(24,-18),(48,10),(26,38)],
"pro_circuit":[(-42,-32),(38,-32),(42,-8),(20,0),(42,18),(38,38),(-42,38),(-48,8)],
"rain_night":[(-48,-28),(-8,-48),(38,-30),(48,12),(18,46),(-30,36),(-48,4)]}
def track(name, points, path):
    reset()
    verts=[]; faces=[]; width=7.0
    for i,p in enumerate(points):
        q=points[(i+1)%len(points)]; d=Vector((q[0]-p[0],q[1]-p[1])).normalized()
        side=Vector((-d.y,d.x))*width
        verts.extend([(p[0]+side.x,p[1]+side.y,0.03),(p[0]-side.x,p[1]-side.y,0.03)])
    for i in range(len(points)):
        j=(i+1)%len(points); a=i*2; b=j*2
        faces.append((a,a+1,b+1,b))
    mesh=bpy.data.meshes.new(name+"_RoadMesh"); mesh.from_pydata(verts,[],faces); mesh.materials.append(mat(name+"_Asphalt",(0.12,0.14,0.16),0.12,0.8))
    obj=bpy.data.objects.new(name+"_Road",mesh); bpy.context.collection.objects.link(obj)
    solid=obj.modifiers.new("Road thickness","SOLIDIFY"); solid.thickness=0.18
    bevel=obj.modifiers.new("Road edge bevel","BEVEL"); bevel.width=0.12; bevel.segments=2
    for p in points:
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.22, depth=0.65, location=(p[0],p[1],0.38))
        post=bpy.context.object; post.name="Track marker"; post.data.materials.append(YELLOW)
    export(path)

for k in ("classic","moto","solar","eco"):
    vehicle(k,os.path.join(out,"vehicles",k+".glb"))
for k,pts in TRACKS.items():
    track(k,pts,os.path.join(out,"tracks",k+".glb"))
print("YEMG Blender assets generated:",out)
