import bpy, math, os, sys
from mathutils import Vector

# TRIKE | reusable, game-ready Cuban environment kit.
# Blender 3.6+ / 4.x. Outputs GLB with packed materials.
argv=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
out=os.path.abspath(argv[0] if argv else "godot/assets/environment")
os.makedirs(out,exist_ok=True)

def reset():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)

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

def mat(name, color, rough=.75, metal=0.0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Roughness"].default_value=rough
    p.inputs["Metallic"].default_value=metal
    apply_mobile_pbr(m, color, rough, len(bpy.data.materials))
    return m

def bevel(o,w=.04):
    if o.type=="MESH":
        b=o.modifiers.new("Soft crafted edges","BEVEL"); b.width=w; b.segments=3
        o.modifiers.new("Weighted corner normals","WEIGHTED_NORMAL")
    return o

def cube(name,loc,scale,m,bevel_width=.025):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(m); return bevel(o,bevel_width)

def cyl(name,a,b,r,m,verts=16):
    a,b=Vector(a),Vector(b); d=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=d.length,location=(a+b)/2)
    o=bpy.context.object; o.name=name; o.rotation_mode="QUATERNION"; o.rotation_quaternion=d.to_track_quat("Z","Y")
    o.data.materials.append(m); bevel(o,.012); return o

def mesh_obj(name,verts,faces,m):
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.materials.append(m); me.update()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return o

def export(name):
    # Apply modifiers and merge static geometry by material. The original palm
    # exported 278 mesh nodes per instance, which is excessive for Android.
    groups={}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        ensure_uv_map(obj)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active=obj
        for modifier in list(obj.modifiers):
            try:
                bpy.ops.object.modifier_apply(modifier=modifier.name)
            except Exception as exc:
                raise RuntimeError(f"Could not apply {modifier.name} on {obj.name}: {exc}")
        material_key=obj.data.materials[0].name if obj.data.materials else "Unassigned"
        groups.setdefault(material_key,[]).append(obj)
    for material_key, objects in groups.items():
        if len(objects) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active=objects[0]
        bpy.ops.object.join()
        bpy.context.object.name="MERGED_"+material_key.replace("|","").replace(" ","_")
        bpy.context.scene.cursor.location=(0.0,0.0,0.0)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(out,name+".glb"),export_format="GLB",use_selection=True,export_apply=True)

def palm():
    reset()
    bark=mat("Palm | fibrous warm trunk",(.30,.16,.075),.94)
    green1=mat("Palm | deep tropical green",(.035,.22,.075),.82)
    green2=mat("Palm | sunlit leaf",(.12,.39,.12),.8)
    # tapered segmented trunk with slight natural lean
    cyl("Palm trunk lower",(0,0,0),(0.05,0,2.8),.23,bark,20)
    for z in [0.45,.85,1.25,1.65,2.05,2.42]:
        bpy.ops.mesh.primitive_torus_add(major_radius=.19-z*.025,minor_radius=.018,major_segments=20,minor_segments=6,location=(.02*z/2.8,0,z))
        bpy.context.object.name="Trunk growth ring"; bpy.context.object.data.materials.append(bark)
    # 9 arching fronds; each blade tapers and carries paired leaflets.
    for f in range(9):
        a=2*math.pi*f/9
        direction=Vector((math.cos(a),math.sin(a),0))
        side=Vector((-direction.y,direction.x,0))
        start=Vector((.05,0,2.72))
        pts=[]
        for i in range(13):
            t=i/12
            pts.append(start+direction*(2.45*t)+Vector((0,0,.55*math.sin(math.pi*t)-.70*t)))
        for j in range(len(pts)-1):
            cyl("Frond central rib",pts[j],pts[j+1],.025*(1-j/len(pts)),green2,8)
        for i in range(2,11):
            t=i/12; center=pts[i]
            for sign in (-1,1):
                end=center+side*sign*(.55*(1-t)+.12)+direction*.16+Vector((0,0,-.24))
                mid=center.lerp(end,.55)+Vector((0,0,.07))
                # lance-shaped leaflet as a slim tapered leaf mesh
                width=.085*(1-t*.55)
                v=[center,mid+side*width,end,mid-side*width]
                mesh_obj("Palm leaflet",v,[(0,1,2,3)],green1 if (i+f)%2 else green2)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20,radius=.30,depth=.24,location=(0,0,.12))
    bpy.context.object.name="Palm root"; bpy.context.object.data.materials.append(bark)
    export("palm_cuban_game_ready")

def colonial_house():
    reset()
    plaster=[mat("Facade | pastel ochre",(.72,.43,.22),.9),mat("Facade | Havana turquoise",(.19,.48,.48),.88)]
    trim=mat("Limestone trim",(.88,.78,.60),.82); roof=mat("Terracotta roof",(.34,.105,.055),.92)
    glass=mat("Dark aged glass",(.025,.12,.16),.2,.18); wood=mat("Painted shutters",(.12,.23,.20),.84)
    iron=mat("Wrought iron",(.045,.055,.06),.42,.72)
    # 2-storey townhouse, 10m frontage x 7m depth
    cube("Masonry facade",(0,0,4),(10,.65,8),plaster[0],.07)
    cube("Foundation stone",(0,-.37,.25),(10.2,.18,.5),trim)
    cube("Cornice lower",(0,-.42,3.95),(10.25,.25,.22),trim)
    cube("Cornice upper",(0,-.42,7.85),(10.3,.3,.28),trim)
    cube("Parapet",(0,.05,8.22),(10.2,.9,.48),plaster[1],.05)
    # Spanish tile roof pitched behind parapet
    for x in range(-4,5,2):
        cube("Roof tile strip",(x,1.2,8.18),(1.95,2.3,.12),roof,.025)
    # five vertical window bays over two floors
    for floor,z in enumerate([2.0,5.65]):
        for x in [-4,-2,0,2,4]:
            cube("Window recess",(x,-.355,z),(1.05,.12,1.75),iron,.025)
            cube("Wooden window",(x,-.435,z),(0.84,.08,1.52),wood,.018)
            cube("Glazing",(x,-.49,z),(0.62,.025,1.28),glass,.008)
            for sx in [-1,1]:
                cube("Shutter",(x+sx*.55,-.48,z),(.22,.12,1.72),wood,.02)
            cube("Stone lintel",(x,-.52,z+.94),(1.35,.28,.16),trim)
            cube("Stone sill",(x,-.52,z-.94),(1.4,.32,.18),trim)
            if floor==1:
                cube("Balcony slab",(x,-.85,z-.75),(1.65,.85,.16),trim)
                cyl("Balcony top rail",(x-.78,-1.27,z-.25),(x+.78,-1.27,z-.25),.035,iron,10)
                for k in range(7):
                    xx=x-.68+k*.226
                    cyl("Baluster",(xx,-1.27,z-.75),(xx,-1.27,z-.27),.018,iron,8)
    # arched central doorway and fanlight
    cube("Door surround",(0,-.42,.95),(1.7,.2,2.1),trim)
    cube("Entry door",(0,-.55,.92),(1.25,.12,1.8),wood)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=1,location=(0,-.56,1.83))
    arch=bpy.context.object; arch.name="Door arch fanlight"; arch.scale=(.65,.08,.38); arch.data.materials.append(glass)
    # ornamental wrought-iron grille
    for x in [-.48,-.24,0,.24,.48]:
        cyl("Door grille",(x,-.66,1.2),(x,-.66,1.72),.012,iron,8)
    export("havana_colonial_townhouse")

def capitolio():
    reset()
    stone=mat("Capitolio | pale limestone",(.78,.70,.54),.82)
    shadow=mat("Capitolio | recessed openings",(.16,.19,.18),.8)
    gold=mat("Capitolio | dome metal",(.48,.34,.15),.48,.55)
    cube("Main podium",(0,0,.65),(22,13,1.3),stone,.15)
    cube("Main facade",(0,-1.0,4.0),(19,8,6.5),stone,.08)
    # broad stairs and portico
    for i in range(7):
        cube("Front ceremonial stair",(0,-7.4+i*.42,.12+i*.16),(22,1.0,.24),stone,.025)
    for x in [-7,-4.7,-2.35,0,2.35,4.7,7]:
        cyl("Portico Corinthian column",(x,-5.15,1.3),(x,-5.15,7.0),.43,stone,24)
        bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.62,depth=.28,location=(x,-5.15,7.05))
        bpy.context.object.name="Column capital"; bpy.context.object.data.materials.append(stone)
    cube("Portico entablature",(0,-5.1,7.45),(18,1.2,.85),stone,.06)
    # central dome base and stepped dome profile
    cyl("Dome drum",(0,0,7.2),(0,0,9.3),4.6,stone,48)
    for z,r in [(9.25,4.55),(9.65,4.25),(10.2,3.75),(10.8,3.1),(11.35,2.35),(11.8,1.55),(12.1,.75)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=20,radius=1,location=(0,0,z))
        o=bpy.context.object; o.name="Dome profile"; o.scale=(r,r*.82,.72); o.data.materials.append(gold)
    cyl("Lantern pedestal",(0,0,12.0),(0,0,13.0),.55,stone,24)
    cyl("Lantern finial",(0,0,13.0),(0,0,14.0),.16,gold,16)
    export("havana_capitol_landmark_stylized")

def mogote():
    reset()
    rock=mat("Vinales | karst limestone",(.42,.39,.27),.96)
    green=mat("Vinales | tropical vegetation",(.07,.25,.10),.9)
    # Irregular karst tower made from rings with varying radii.
    rings=[(0,4.8),(1,4.5),(3,3.9),(5,3.2),(7,2.7),(9,2.1),(10,1.7)]
    verts=[]; faces=[]; n=32
    for z,r in rings:
        for i in range(n):
            a=2*math.pi*i/n
            wobble=1+.10*math.sin(3*a+z*.5)+.05*math.cos(7*a-z)
            verts.append((math.cos(a)*r*wobble,math.sin(a)*r*wobble,z))
    for ri in range(len(rings)-1):
        for i in range(n):
            a=ri*n+i; b=ri*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    faces.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    mesh_obj("Mogote limestone tower",verts,faces,rock)
    # clustered vegetation crowns on ledges
    for z,x,y,r in [(2,2,0,1.2),(4,-1.8,1.2,1.0),(6,1,-1.2,.8),(7,-.5,-1.8,.7)]:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=r,location=(x,y,z))
        bpy.context.object.name="Mogote vegetation canopy"; bpy.context.object.data.materials.append(green)
    export("vinales_mogote_environment")

palm(); colonial_house(); capitolio(); mogote()
print("TRIKE_ENVIRONMENT_ASSETS_CREATED: palm, colonial house, Capitolio landmark, Vinales mogote")
