import bpy, math, os, sys
from mathutils import Vector

args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
out_dir = os.path.abspath(args[0] if args else "build")
os.makedirs(out_dir, exist_ok=True)

def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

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

def material(name, color, metallic=0.0, roughness=0.55, emission=None):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Metallic"].default_value=metallic
    p.inputs["Roughness"].default_value=roughness
    if emission:
        p.inputs["Emission Color"].default_value=(*emission,1)
        p.inputs["Emission Strength"].default_value=0.8
    apply_mobile_pbr(m, color, roughness, len(bpy.data.materials))
    return m

def assign(o,m):
    o.data.materials.append(m); return o

def bevel(o,w=.025):
    if o.type=="MESH":
        b=o.modifiers.new("Manufactured edge radius","BEVEL"); b.width=w; b.segments=4
    return o

def box(name,loc,scale,m,rot=0,bevel_size=.025):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler[2]=rot; assign(o,m); bevel(o,bevel_size); return o

def sphere(name,loc,scale,m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=20,location=loc)
    o=bpy.context.object; o.name=name; o.scale=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); assign(o,m); return o

def rod(name,a,b,r,m,verts=12):
    a,b=Vector(a),Vector(b); d=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=d.length,location=(a+b)/2)
    o=bpy.context.object; o.name=name; o.rotation_mode="QUATERNION"; o.rotation_quaternion=d.to_track_quat("Z","Y")
    assign(o,m); bevel(o,.008); return o

def tube(name,points,r,m):
    c=bpy.data.curves.new(name,"CURVE"); c.dimensions="3D"; c.bevel_depth=r; c.bevel_resolution=2
    sp=c.splines.new("POLY"); sp.points.add(len(points)-1)
    for p,v in zip(sp.points,points): p.co=(*v,1)
    o=bpy.data.objects.new(name,c); bpy.context.collection.objects.link(o); assign(o,m); return o

def wheel(name,x,y,z,r,tire,mrub,mrim,mhub):
    bpy.ops.mesh.primitive_torus_add(major_segments=48,minor_segments=12,location=(x,y,z),major_radius=r-.045,minor_radius=.065)
    tire=bpy.context.object; tire.name=name+" tire"; tire.rotation_euler[1]=math.pi/2; assign(tire,mrub)
    wheel_parts=[tire]
    bpy.ops.mesh.primitive_torus_add(major_segments=32,minor_segments=8,location=(x,y,z),major_radius=r-.11,minor_radius=.018)
    rim=bpy.context.object; rim.name=name+" rim"; rim.rotation_euler[1]=math.pi/2; assign(rim,mrim)
    wheel_parts.append(rim)
    hub=rod(name+" hub",(x-.09,y,z),(x+.09,y,z),.05,mhub,20)
    wheel_parts.append(hub)
    for side in (-1,1):
        for i in range(16):
            a=2*math.pi*i/16
            yy=y+math.sin(a)*(r-.11); zz=z+math.cos(a)*(r-.11)
            spoke=rod(name+" spoke",(x+side*.045,y,z),(x+side*.055,yy,zz),.006,mhub,6)
            wheel_parts.append(spoke)
    pivot=bpy.data.objects.new(name+" SPIN PIVOT",None); bpy.context.collection.objects.link(pivot); pivot.location=(x,y,z)
    for obj in wheel_parts:
        obj.parent=pivot; obj.matrix_parent_inverse=pivot.matrix_world.inverted()
    return pivot

def create_vehicle(kind, filename):
    reset()
    rubber=material("Tire rubber",(.018,.021,.024),0,.9)
    chrome=material("Brushed aluminum",(.55,.62,.66),.82,.24)
    black=material("Graphite frame",(.055,.065,.075),.75,.32)
    glass=material("Tinted safety glass",(.045,.19,.23),.25,.18)
    lamp=material("Warm LED",(.95,.72,.32),.1,.2,(.95,.38,.08))
    redlamp=material("Rear red LED",(.7,.018,.012),.1,.2,(.6,.01,.005))
    if kind=="mototriciclo":
        paint=material("Cuban taxi red enamel",(.56,.035,.025),.55,.25)
        accent=material("Ivory pinstripe",(.91,.79,.57),.2,.32)
        canopy=material("Passenger canopy black",(.045,.06,.07),.05,.65)
        seat=material("Passenger upholstery",(.22,.09,.045),0,.7)
        width=1.30; rear_y=.72; front_y=-1.02
        wheel("Front motorcycle",0,front_y,.38,.34,rubber,black,chrome,chrome)
        wheel("Rear left",-width/2,rear_y,.42,.38,rubber,black,chrome,chrome)
        wheel("Rear right",width/2,rear_y,.42,.38,rubber,black,chrome,chrome)
        tube("Motorcycle main frame",[(0,-.85,.55),(0,-.42,.78),(0,.1,.55),(0,.68,.48)],.045,black)
        box("Motorcycle fuel tank",(0,-.42,.93),(.48,.64,.36),paint,bevel_size=.12)
        box("Driver saddle",(0,-.03,.93),(.48,.55,.15),seat,.06)
        rod("Steering column",(0,-.84,.72),(0,-.98,1.2),.045,chrome)
        tube("Handlebar",[(-.43,-.99,1.18),(0,-.99,1.24),(.43,-.99,1.18)],.03,chrome)
        box("Rear passenger chassis",(0,.58,.62),(1.38,1.58,.18),black,.04)
        box("Passenger cabin floor",(0,.62,.75),(1.36,1.52,.12),paint,.04)
        for x in (-.66,.66):
            box("Passenger side body",(x,.65,.98),(.09,1.42,.52),paint,.035)
            box("Ivory side stripe",(x*1.01,.65,1.06),(.018,1.18,.035),accent,.008)
            rod("Canopy post",(x,.05,1.12),(x,.05,1.82),.025,chrome)
            rod("Canopy post",(x,1.22,1.12),(x,1.22,1.82),.025,chrome)
        box("Passenger bench",(0,.70,1.0),(1.05,.56,.18),seat,.07)
        box("Passenger backrest",(0,1.02,1.22),(1.05,.15,.48),seat,.06)
        box("Canopy roof",(0,.63,1.86),(1.52,1.52,.10),canopy,.09)
        box("Front windshield",(0,-.02,1.45),(1.05,.035,.48),glass,.015)
        for x in (-.42,.42):
            sphere("Headlamp",(x,-.91,1.0),(.09,.06,.09),lamp)
            sphere("Tail lamp",(x,1.42,.90),(.06,.04,.07),redlamp)
        box("Rear engine cover",(0,.62,.49),(.70,.70,.28),black,.06)
    elif kind=="solar":
        paint=material("Solar electric turquoise",(.02,.39,.42),.48,.24)
        accent=material("Solar frame ivory",(.9,.88,.76),.25,.3)
        panel=material("Photovoltaic cells",(.018,.075,.16),.72,.18)
        seat=material("Eco leather",(.12,.17,.12),0,.65)
        width=1.38; rear_y=.72; front_y=-1.02
        wheel("Front electric",0,front_y,.38,.34,rubber,black,chrome,chrome)
        wheel("Rear left",-width/2,rear_y,.42,.38,rubber,black,chrome,chrome)
        wheel("Rear right",width/2,rear_y,.42,.38,rubber,black,chrome,chrome)
        box("Battery chassis",(0,.24,.56),(1.15,1.95,.36),black,.12)
        box("Front lower nose",(0,-.72,.76),(1.02,.52,.56),paint,.15)
        box("Front windscreen",(0,-.77,1.22),(1.00,.035,.62),glass,.04)
        for x in (-.67,.67):
            box("Cabin side panel",(x,.22,1.0),(.10,1.55,.72),paint,.05)
            box("Side passenger window",(x*1.01,.15,1.32),(.02,.88,.43),glass,.03)
            rod("Roof pillar",(x,-.78,1.10),(x,.93,1.88),.035,chrome)
        box("Passenger bench",(0,.48,1.03),(1.12,.68,.18),seat,.07)
        box("Passenger backrest",(0,.86,1.30),(1.12,.14,.52),seat,.06)
        box("Roof frame",(0,.08,1.92),(1.52,2.02,.12),accent,.06)
        # Four visible PV modules with cell grid.
        for x in (-.38,.38):
            for y in (-.36,.36):
                box("Solar photovoltaic module",(x,y,2.00),(.68,.66,.035),panel,.018)
                for line in range(1,5):
                    box("PV cell busbar",(x-.27+line*.108,y,2.021),(.009,.62,.004),chrome,.001)
        box("Front bumper",(0,-1.02,.48),(1.10,.12,.14),chrome,.025)
        for x in (-.42,.42):
            sphere("LED headlight",(x,-1.0,1.0),(.09,.045,.075),lamp)
            sphere("Rear LED",(x,1.02,.92),(.06,.04,.07),redlamp)
        box("Charging port cover",(.60,.70,.80),(.025,.22,.18),accent,.02)
    else:
        paint=material("Ecotaxi leaf green",(.055,.32,.12),.38,.28)
        accent=material("Lime eco trim",(.56,.78,.18),.18,.32)
        canopy=material("Natural canvas canopy",(.84,.78,.57),0,.9)
        seat=material("Recycled fabric",(.17,.24,.17),0,.8)
        width=1.34; rear_y=.72; front_y=-1.02
        wheel("Front eco",0,front_y,.38,.34,rubber,black,chrome,chrome)
        wheel("Rear left",-width/2,rear_y,.42,.38,rubber,black,chrome,chrome)
        wheel("Rear right",width/2,rear_y,.42,.38,rubber,black,chrome,chrome)
        tube("Eco tubular frame",[(-.66,-.55,.62),(-.66,.72,.62),(.66,.72,.62),(.66,-.55,.62)],.045,paint)
        box("Eco floor",(0,.35,.69),(1.34,1.92,.14),paint,.10)
        box("Front fairing",(0,-.76,.85),(1.12,.40,.72),paint,.15)
        box("Windshield",(0,-.79,1.30),(1.02,.035,.50),glass,.04)
        for x in (-.60,.60):
            rod("Canopy support",(x,-.06,1.05),(x,-.06,1.86),.03,chrome)
            rod("Canopy support",(x,1.08,1.05),(x,1.08,1.86),.03,chrome)
            box("Open side rail",(x,.48,.94),(.07,1.0,.08),accent,.025)
        box("Eco passenger bench",(0,.55,1.0),(1.08,.65,.16),seat,.08)
        box("Eco passenger backrest",(0,.95,1.25),(1.08,.15,.48),seat,.06)
        box("Canvas roof",(0,.50,1.90),(1.55,1.55,.10),canopy,.09)
        for x in (-.43,.43):
            sphere("Eco headlight",(x,-.99,1.02),(.085,.05,.075),lamp)
            sphere("Eco tail light",(x,1.35,.86),(.06,.04,.07),redlamp)
        # Distinctive leaf-shaped side badge.
        sphere("Eco leaf badge",(0.0,-.99,.72),(.18,.025,.10),accent)

    # Shared details: wheel arches, bumpers, rear number plate and side mirrors.
    for x in (-width/2,width/2):
        rod("Rear axle",(x-.12,rear_y,.42),(x+.12,rear_y,.42),.05,chrome,16)
    box("Front registration plate",(0,-1.025,.64),(.34,.025,.11),accent,.012)
    box("Rear bumper",(0,1.48,.48),(1.35,.12,.12),chrome,.025)
    for x in (-.48,.48):
        rod("Mirror stalk",(x,-.82,1.22),(x*1.22,-.80,1.48),.014,chrome)
        sphere("Mirror glass",(x*1.22,-.80,1.49),(.065,.025,.075),glass)
    root=bpy.data.objects.new("YEMG | "+kind.upper()+" | ROOT",None)
    bpy.context.collection.objects.link(root)
    for obj in list(bpy.context.scene.objects):
        if obj is not root and obj.parent is None and obj.type in {"MESH","CURVE","EMPTY"}:
            obj.parent=root
    # Merge static and wheel meshes by parent + material to reduce Android draw calls.
    # Keep each named SPIN PIVOT as a separate transform so wheel animation still works.
    for obj in list(bpy.context.scene.objects):
        if obj.type == "CURVE":
            bpy.ops.object.select_all(action="DESELECT")
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.convert(target="MESH")
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        ensure_uv_map(obj)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            try:
                bpy.ops.object.modifier_apply(modifier=modifier.name)
            except Exception as exc:
                raise RuntimeError(f"Could not apply {modifier.name} on {obj.name}: {exc}")
    mesh_groups={}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        parent_name = obj.parent.name if obj.parent else root.name
        material_name = obj.data.materials[0].name if obj.data.materials else "Unassigned"
        mesh_groups.setdefault((parent_name, material_name), []).append(obj)
    for (parent_name, material_name), objects in mesh_groups.items():
        if len(objects) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        merged = bpy.context.object
        merged.name = "MERGED_" + parent_name.replace(" ", "_") + "__" + material_name.replace(" ", "_")
        if parent_name == root.name:
            bpy.context.scene.cursor.location = root.matrix_world.translation
            bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

    # Smooth curved surfaces for more realistic reflections; retain sharp low-poly edges.
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                if len(poly.vertices) > 4:
                    poly.use_smooth = True
    # Export all geometry with named hierarchy and PBR materials.
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.context.scene.objects:
        if obj.type not in {"CAMERA","LIGHT"}:
            obj.select_set(True)
    bpy.context.view_layer.objects.active=root
    path=os.path.join(out_dir,filename)
    bpy.ops.export_scene.gltf(filepath=path,export_format="GLB",use_selection=True,export_apply=True,export_yup=True,export_materials="EXPORT",export_cameras=False,export_lights=False)
    print("YEMG_TRICYCLE_OK",kind,path,os.path.getsize(path))

for kind,filename in [
    ("mototriciclo","mototriciclo_cubano.glb"),
    ("solar","triciclo_electrico_solar.glb"),
    ("ecotaxi","ecotaxi_cubano.glb")
]:
    create_vehicle(kind,filename)
