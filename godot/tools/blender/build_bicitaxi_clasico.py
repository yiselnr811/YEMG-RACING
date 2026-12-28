import bpy, math, os, sys
from mathutils import Vector

# YEMG RACING - Cuban classic passenger bicycle taxi
# Procedural Blender asset. Units: meters. Forward: -Y in Blender (converted by glTF to Godot).
argv = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
out_dir = os.path.abspath(argv[0] if argv else "build")
os.makedirs(out_dir, exist_ok=True)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for datablocks in (bpy.data.curves, bpy.data.meshes, bpy.data.materials):
    pass

def apply_mobile_pbr(material, base_color, roughness, seed):
    """Create compact, embedded BaseColor / Roughness / Normal maps for glTF."""
    import math
    size = 128
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    principled = nodes.get("Principled BSDF")
    if principled is None:
        return
    # Deterministic micro-surface variation; no external image or runtime dependency.
    base_pixels = []
    rough_pixels = []
    normal_pixels = []
    phase = float(seed * 17)
    for y in range(size):
        for x in range(size):
            wave = math.sin((x + phase) * 0.19) * math.cos((y - phase) * 0.17)
            grain = math.sin((x * 0.73 + y * 1.31 + phase) * 0.91)
            noise = (wave * 0.55 + grain * 0.20)
            factor = 1.0 + noise * (0.045 if roughness > 0.38 else 0.018)
            base_pixels.extend((max(0.0,min(1.0,base_color[0]*factor)),
                                max(0.0,min(1.0,base_color[1]*factor)),
                                max(0.0,min(1.0,base_color[2]*factor)),1.0))
            rv = max(0.04,min(1.0,roughness + noise * 0.045))
            rough_pixels.extend((rv,rv,rv,1.0))
            nx = 0.5 + math.sin((x + phase) * 0.31) * 0.018
            ny = 0.5 + math.cos((y - phase) * 0.29) * 0.018
            normal_pixels.extend((nx,ny,1.0,1.0))
    def packed_image(name, pixels, color_space):
        image = bpy.data.images.new(name, width=size, height=size, alpha=True, float_buffer=False)
        image.pixels.foreach_set(pixels)
        image.colorspace_settings.name = color_space
        image.pack()
        return image
    base_image = packed_image(material.name + " | BaseColor 128", base_pixels, "sRGB")
    rough_image = packed_image(material.name + " | Roughness 128", rough_pixels, "Non-Color")
    normal_image = packed_image(material.name + " | Normal 128", normal_pixels, "Non-Color")
    def texture_node(image, label):
        node = nodes.new("ShaderNodeTexImage")
        node.image = image
        node.label = label
        node.interpolation = "Linear"
        return node
    base_node = texture_node(base_image, "PBR Base Color")
    rough_node = texture_node(rough_image, "PBR Roughness")
    normal_node = texture_node(normal_image, "PBR Normal")
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = 0.22
    links.new(base_node.outputs["Color"], principled.inputs["Base Color"])
    links.new(rough_node.outputs["Color"], principled.inputs["Roughness"])
    links.new(normal_node.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], principled.inputs["Normal"])
    material["TRIKE_PBR_MAPS"] = "BaseColor, Roughness, TangentNormal"
    material["TRIKE_PBR_TEXTURE_SIZE"] = size

def ensure_uv_map(obj):
    if obj.type != "MESH" or len(obj.data.uv_layers) > 0:
        return
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)

def mat(name, color, metallic=0.0, rough=0.55):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Metallic"].default_value=metallic
    p.inputs["Roughness"].default_value=rough
    apply_mobile_pbr(m, color, rough, len(bpy.data.materials))
    return m

RED=mat("Paint | Cuban deep red", (0.48,0.035,0.025), .35, .28)
CREAM=mat("Paint | Warm ivory", (.88,.78,.58), .22, .32)
BLACK=mat("Rubber | Tire", (.018,.022,.025), .02, .88)
DARK=mat("Metal | Graphite", (.075,.085,.09), .78, .3)
CHROME=mat("Metal | Chrome", (.62,.68,.72), .88, .2)
FABRIC=mat("Canopy | Sand canvas", (.83,.69,.46), 0, .92)
SEAT=mat("Seat | Brown vinyl", (.19,.075,.035), 0, .65)
GLASS=mat("Glass | Tinted", (.10,.22,.25), .25, .18)
LAMP=mat("Lamp | Warm lens", (1.0,.72,.28), .15, .18)
TAIL=mat("Lamp | Red lens", (.65,.012,.008), .1, .22)

def assign(o, material):
    if material: o.data.materials.append(material)
    return o

def bevel(o, width=.025, seg=3):
    if o.type=="MESH":
        mod=o.modifiers.new("Soft manufactured edges","BEVEL"); mod.width=width; mod.segments=seg

    return o

def cube(name, loc, scale, material, radius=.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign(o,material)
    if radius: bevel(o,radius)
    return o

def uv(name, loc, scale, material, seg=32, rings=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o=bpy.context.object; o.name=name; o.scale=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign(o,material); bevel(o,.006,2); return o

def cyl_between(name, a, b, radius, material, vertices=16):
    a,b=Vector(a),Vector(b); d=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=d.length, location=(a+b)/2)
    o=bpy.context.object; o.name=name; o.rotation_mode="QUATERNION"; o.rotation_quaternion=d.to_track_quat("Z","Y")
    assign(o,material); bevel(o,.006,2); return o

def tube(name, points, radius, material, cyclic=False):
    c=bpy.data.curves.new(name,"CURVE"); c.dimensions="3D"; c.resolution_u=12
    c.bevel_depth=radius; c.bevel_resolution=3
    s=c.splines.new("POLY"); s.points.add(len(points)-1)
    for p,co in zip(s.points,points): p.co=(*co,1)
    s.use_cyclic_u=cyclic
    o=bpy.data.objects.new(name,c); bpy.context.collection.objects.link(o); assign(o,material); return o

def torus(name, center, major, minor, material, rot=(0,math.pi/2,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=64, minor_segments=12, location=center, major_radius=major, minor_radius=minor)
    o=bpy.context.object; o.name=name; o.rotation_euler=rot; assign(o,material); return o

def wheel(label, x, y, z, radius, tire=.075):
    # Wheel plane is YZ; axle is X.
    torus(label+" | tire", (x,y,z), radius-tire*.55, tire, BLACK)
    torus(label+" | polished rim", (x,y,z), radius-tire*1.65, .018, CHROME)
    torus(label+" | inner rim", (x,y,z), radius-tire*2.15, .009, DARK)
    cyl_between(label+" | hub", (x-.075,y,z), (x+.075,y,z), .055, CHROME, 24)
    for side in (-1,1):
        hx=x+side*.052
        for i in range(24):
            a=2*math.pi*i/24
            yy=y+math.sin(a)*(radius-tire*1.65)
            zz=z+math.cos(a)*(radius-tire*1.65)
            # alternating spoke crossings, visible on both sides
            endx=hx+side*.012
            cyl_between(label+" | spoke", (hx,y,z), (endx,yy,zz), .008, CHROME, 8)
    # tread lugs around tire circumference
    for i in range(56):
        a=2*math.pi*i/56
        yy=y+math.sin(a)*(radius+.002); zz=z+math.cos(a)*(radius+.002)
        lug=cube(label+" | tread lug",(x,yy,zz),(.13,.055,.025),BLACK,.008)
        lug.rotation_euler[0]=a
    return

# Main dimensions: approx 3.05 m long x 1.42 m wide x 2.12 m high.
# Front bicycle wheel and steering assembly.
wheel("Front bicycle wheel",0,-1.13,.39,.355,.068)
# Rear tandem axle wheels.
wheel("Rear left wheel",-.61,.78,.43,.39,.078)
wheel("Rear right wheel",.61,.78,.43,.39,.078)

# Rear carriage chassis: strong lower perimeter and cross members.
for x in (-.60,.60):
    tube("Carriage side rail",[(x,-.12,.48),(x,.15,.38),(x,1.34,.38)],.035,DARK)
    tube("Passenger foot rail",[(x,-.02,.60),(x,1.30,.60)],.022,CHROME)
for y in (-.02,.35,1.30):
    cyl_between("Carriage crossmember",(-.60,y,.42),(.60,y,.42),.035,DARK)
# Curved rear body panels and lower skirt.
cube("Carriage floor",(0,.62,.57),(1.23,1.55,.16),RED,.07)
cube("Front bulkhead",(0,-.03,.86),(1.18,.13,.72),CREAM,.045)
for x in (-.57,.57):
    cube("Passenger side lower panel",(x,.67,.79),(.10,1.26,.48),RED,.04)
    cube("Ivory side accent",(x*1.006,.67,.91),(.018,1.12,.045),CREAM,.008)
    # decorative side inset
    cube("Side inset",(x*1.01,.68,.72),(.018,.78,.18),CREAM,.018)
cube("Rear tail panel",(0,1.34,.79),(1.12,.10,.48),RED,.035)
# Passenger bench, cushion and backrest.
cube("Passenger bench base",(0,.69,.91),(1.02,.64,.13),DARK,.045)
cube("Passenger seat cushion",(0,.68,1.015),(1.00,.62,.15),SEAT,.075)
cube("Passenger backrest",(0,1.04,1.20),(1.02,.14,.52),SEAT,.075)
cube("Backrest piping",(0,.965,1.22),(1.04,.025,.48),CREAM,.012)
# Driver saddle and frame.
uv("Driver saddle",(0,-.42,1.10),(.22,.31,.09),SEAT)
cyl_between("Seat post",(0,-.42,.80),(0,-.42,1.06),.035,CHROME)
# Bicycle frame: diamond frame and head tube.
tube("Bicycle main frame",[(0,-.42,.80),(0,-.42,1.08),(0,-.78,.77),(0,-.42,.80)],.035,RED)
tube("Bicycle lower frame",[(0,-.78,.77),(0,-1.13,.39),(0,-.42,.80)],.03,CHROME)
tube("Bicycle rear stays",[(0,-.42,.80),(-.30,.02,.43),(0,-1.13,.39),(0,.02,.43),(0,-.42,.80)],.024,DARK)
# Front fork and headset.
tube("Front fork left",[(0,-.79,.91),(-.09,-1.13,.39)],.035,CHROME)
tube("Front fork right",[(0,-.79,.91),(.09,-1.13,.39)],.035,CHROME)
cyl_between("Steering stem",(0,-.79,.87),(0,-.82,1.25),.035,DARK)
tube("Handlebar", [(-.42,-.82,1.22),(-.32,-.82,1.27),(0,-.82,1.27),(.32,-.82,1.27),(.42,-.82,1.22)],.027,CHROME)
for x in (-.42,.42):
    cyl_between("Rubber handle grip",(x,-.82,1.22),(x*1.08,-.82,1.22),.038,BLACK)
# Pedals and crank.
cyl_between("Crank axle",(-.13,-.43,.64),(.13,-.43,.64),.045,CHROME)
for side in (-1,1):
    cyl_between("Pedal crank",(side*.12,-.43,.64),(side*.12,-.43+(.16*side),.64),.022,DARK)
    cube("Pedal", (side*.12,-.43+(.16*side),.64),(.12,.08,.035),BLACK,.012)
# Chain ring, chain line and rear sprocket.
torus("Chain ring",(0,-.43,.64),.13,.012,CHROME,(0,math.pi/2,0))
tube("Drive chain",[(.10,-.43,.64),(.10,-.02,.47),(.10,-.10,.47),(.10,-.43,.64)],.009,DARK)

# Driver front mudguard.
pts=[]
for i in range(25):
    a=math.radians(-130+i*260/24)
    pts.append((0,-1.13+math.sin(a)*.39,.39+math.cos(a)*.39))
tube("Front curved mudguard",pts,.035,RED)
# Rear mudguards above both rear wheels.
for x in (-.61,.61):
    pts=[]
    for i in range(27):
        a=math.radians(-130+i*260/26)
        pts.append((x,.78+math.sin(a)*.43,.43+math.cos(a)*.43))
    tube("Rear curved mudguard",pts,.035,CREAM)

# Passenger canopy support posts and arched roof.
for x in (-.56,.56):
    for y in (.12,1.22):
        cyl_between("Canopy upright",(x,y,.98),(x,y,1.91),.028,CHROME)
# Roof arch cross bows.
for y in (.10,.48,.88,1.24):
    pts=[]
    for i in range(17):
        x=-.66+1.32*i/16
        z=1.88+.22*(1-(x/.66)**2)
        pts.append((x,y,z))
    tube("Canopy bow",pts,.022,DARK)
# Canopy fabric curved surface.
verts=[]; faces=[]; nx=20; ny=18
for j in range(ny+1):
    y=.02+1.28*j/ny
    for i in range(nx+1):
        x=-.66+1.32*i/nx
        z=1.90+.22*(1-(x/.66)**2)
        verts.append((x,y,z))
for j in range(ny):
    for i in range(nx):
        a=j*(nx+1)+i; b=a+1; c=b+(nx+1); d=a+(nx+1)
        faces.append((a,b,c,d))
me=bpy.data.meshes.new("Canopy tailored mesh"); me.from_pydata(verts,[],faces); me.materials.append(FABRIC)
ob=bpy.data.objects.new("Canvas passenger canopy",me); bpy.context.collection.objects.link(ob)
for p in me.polygons: p.use_smooth=True
solid=ob.modifiers.new("Canvas thickness","SOLIDIFY"); solid.thickness=.012
# Canopy front and rear valances.
for y in (.02,1.30):
    cube("Canopy valance",(0,y,1.88),(1.30,.035,.13),FABRIC,.025)
# Side curtains as partial tinted windows, leaving passenger access.
for x in (-.555,.555):
    cube("Side weather screen",(x,.22,1.53),(.012,.30,.48),GLASS,.012)
    cube("Rear side curtain",(x,1.08,1.53),(.012,.22,.48),GLASS,.012)
# Windshield at front of passenger cabin.
cube("Front windshield",(0,.015,1.48),(1.02,.018,.43),GLASS,.012)
tube("Windshield frame", [(-.53,.0,1.25),(-.53,.0,1.73),(.53,.0,1.73),(.53,.0,1.25)],.018,CHROME)
# Lamps, mirrors, reflectors.
uv("Front headlamp",(0,-.88,1.02),(.105,.075,.105),LAMP)
for x in (-.50,.50):
    uv("Front amber reflector",(x,-.08,.92),(.035,.025,.035),LAMP)
    uv("Rear tail lamp",(x,1.405,.78),(.065,.025,.06),TAIL)
# Mirrors.
for x in (-.34,.34):
    cyl_between("Mirror stalk",(x,-.82,1.25),(x*1.15,-.80,1.48),.012,CHROME)
    uv("Mirror glass",(x*1.15,-.80,1.49),(.065,.025,.085),GLASS)
# Rear bumper and step.
tube("Rear bumper",[(-.64,1.43,.48),(-.64,1.52,.42),(0,1.55,.42),(.64,1.52,.42),(.64,1.43,.48)],.035,CHROME)
cube("Passenger step",(0,-.02,.48),(.82,.22,.07),DARK,.025)
# Fender stays and axle brackets.
for x in (-.61,.61):
    cyl_between("Rear axle",(x-.12,.78,.43),(x+.12,.78,.43),.055,DARK)
    cyl_between("Mudguard stay",(x,.30,.50),(x,.52,.75),.014,CHROME)
# Small branding plaque (generic, no third-party mark).
cube("Front maker plaque",(0,-.12,1.01),(.32,.025,.11),CREAM,.018)
cube("Rear center reflector",(0,1.405,.72),(.22,.025,.045),TAIL,.01)

# Reduce draw calls while preserving independent wheel pivots for animation.
# Convert beveled curves to meshes before joining.
for obj in list(bpy.context.scene.objects):
    if obj.type == "CURVE":
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.convert(target="MESH")
        bpy.context.object.select_set(False)

wheel_specs = {
    "Front bicycle wheel": (0, -1.13, .39),
    "Rear left wheel": (-.61, .78, .43),
    "Rear right wheel": (.61, .78, .43),
}
groups = {}
for obj in list(bpy.context.scene.objects):
    if obj.type != "MESH":
        continue
    ensure_uv_map(obj)
    wheel_key = next((k for k in wheel_specs if obj.name.startswith(k)), None)
    material_key = obj.data.materials[0].name if obj.data.materials else "Unassigned"
    groups.setdefault((wheel_key or "STATIC", material_key), []).append(obj)

wheel_pivots = {}
for wheel_key, center in wheel_specs.items():
    pivot = bpy.data.objects.new(wheel_key + " | Spin Pivot", None)
    bpy.context.collection.objects.link(pivot)
    pivot.location = center
    wheel_pivots[wheel_key] = pivot

for (wheel_key, material_key), objects in groups.items():
    if not objects:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    merged = bpy.context.object
    merged.name = ("WHEEL_" + wheel_key.replace(" ", "_") if wheel_key != "STATIC" else "STATIC") + "__" + material_key.replace(" ", "_").replace("|", "")
    if wheel_key != "STATIC":
        merged.parent = wheel_pivots[wheel_key]
        merged.matrix_parent_inverse = wheel_pivots[wheel_key].matrix_world.inverted()

# Organize all objects into one collection with named parts for later animation.
root=bpy.data.objects.new("YEMG | Bicitaxi Clasico | Root",None)
bpy.context.collection.objects.link(root)
for o in list(bpy.context.scene.objects):
    if o is not root and o.parent is None:
        o.parent=root

# Camera and studio lighting for review image.
world=bpy.context.scene.world
if world is None: world=bpy.data.worlds.new("Studio World"); bpy.context.scene.world=world
world.use_nodes=True; world.node_tree.nodes["Background"].inputs[0].default_value=(.12,.14,.17,1)
world.node_tree.nodes["Background"].inputs[1].default_value=.7
def area(name, loc, power, size, target):
    bpy.ops.object.light_add(type="AREA", location=loc); l=bpy.context.object; l.name=name
    l.data.energy=power; l.data.shape="DISK"; l.data.size=size
    l.rotation_euler=(Vector(target)-l.location).to_track_quat("-Z","Y").to_euler()
area("Key softbox",(4,-4,6),850,5,(0,.2,.8))
area("Fill softbox",(-4,-1,3.5),600,4,(0,.2,.9))
area("Rim softbox",(0,4,5),900,3,(0,.3,1))
bpy.ops.object.camera_add(location=(4.4,-4.8,3.2))
cam=bpy.context.object; cam.name="Review Camera"
cam.rotation_euler=(Vector((0,.15,1.02))-cam.location).to_track_quat("-Z","Y").to_euler()
cam.data.lens=52; bpy.context.scene.camera=cam

scene=bpy.context.scene
try:
    scene.render.engine="BLENDER_EEVEE_NEXT"
except TypeError:
    scene.render.engine="BLENDER_EEVEE"
try:
    scene.eevee.taa_render_samples=32
except Exception:
    pass
scene.render.resolution_x=1280; scene.render.resolution_y=960; scene.render.resolution_percentage=100
scene.render.image_settings.file_format="PNG"
scene.render.filepath=os.path.join(out_dir,"bicitaxi_clasico_preview.png")
scene.render.film_transparent=False
scene.view_settings.view_transform="Standard"
scene.view_settings.look="Medium High Contrast"
scene.camera.data.dof.use_dof=False
# Export only vehicle geometry; exclude studio camera/lights.
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
    if o.type not in {"CAMERA","LIGHT"}:
        o.select_set(True)
bpy.context.view_layer.objects.active=root
glb=os.path.join(out_dir,"bicitaxi_clasico.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True,
                          export_apply=True, export_yup=True, export_materials="EXPORT",
                          export_cameras=False, export_lights=False)
scene.render.filepath=os.path.join(out_dir,"bicitaxi_clasico_preview.png")
bpy.ops.render.render(write_still=True)
print("YEMG_BICITAXI_EXPORT_OK",glb,os.path.getsize(glb))
