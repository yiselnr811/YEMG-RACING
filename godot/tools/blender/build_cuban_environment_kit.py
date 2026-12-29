import bpy, math, os, sys
from mathutils import Vector

# Shared YEMG production PBR material authoring.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trike_pbr import apply_mobile_pbr as _apply_mobile_pbr

# TRIKE | reusable, game-ready Cuban environment kit.
# Blender 3.6+ / 4.x. Outputs GLB with packed materials.
argv=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
out=os.path.abspath(argv[0] if argv else "godot/assets/environment")
os.makedirs(out,exist_ok=True)

def reset():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)

def apply_mobile_pbr(material, base_color, roughness, seed=0):
    _apply_mobile_pbr(material, base_color, roughness, seed)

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


def havana_eclectic_corner_block():
    """Original three-storey Havana eclectic corner building with balconies and arcade."""
    reset()
    ochre=mat("Havana eclectic | warm ochre stucco",(.66,.34,.19),.91)
    turquoise=mat("Havana eclectic | faded turquoise",(.18,.39,.39),.90)
    limestone=mat("Havana eclectic | coral limestone trim",(.82,.72,.56),.84)
    glass=mat("Havana eclectic | dark old glass",(.025,.11,.15),.20,.16)
    wood=mat("Havana eclectic | painted timber",(.10,.22,.19),.86)
    iron=mat("Havana eclectic | wrought iron",(.035,.045,.05),.58,.70)
    roof=mat("Havana eclectic | aged terracotta",(.30,.095,.055),.94)
    # 14 x 10 m corner mass, three 3.8 m storeys.
    cube("Eclectic main masonry",(0,0,6.0),(14.0,9.5,12.0),ochre,.08)
    cube("Corner turquoise bay",(6.75,-4.2,6.0),(1.2,1.2,11.7),turquoise,.18)
    # Ground-floor arcade facing the street.
    for x in [-5.2,-1.75,1.75,5.2]:
        cube("Arcade pier",(x,-4.86,1.75),(.55,.65,3.5),limestone,.06)
        cube("Arcade capital",(x,-4.90,3.45),(.85,.8,.22),limestone,.05)
    cube("Arcade lintel",(0,-4.83,3.52),(13.4,.75,.42),limestone,.08)
    # Three upper storeys with tall French doors, recessed glazing and shutters.
    for floor,z in enumerate([5.25,8.85]):
        for x in [-5.0,-1.7,1.7,5.0]:
            cube("Window stone surround",(x,-4.86,z),(1.55,.22,2.35),limestone,.04)
            cube("French door timber",(x,-5.01,z),(1.15,.10,1.95),wood,.025)
            cube("French door glass",(x,-5.08,z),(0.78,.035,1.65),glass,.012)
            for sx in [-1,1]:
                cube("Louvered shutter",(x+sx*.66,-5.06,z),(.22,.10,2.12),turquoise,.025)
            cube("Balcony slab",(x,-5.48,z-.66),(2.25,.95,.16),limestone,.035)
            cyl("Balcony upper rail",(x-1.02,-5.92,z-.05),(x+1.02,-5.92,z-.05),.035,iron,12)
            for k in range(9):
                xx=x-.92+k*.23
                cyl("Balcony baluster",(xx,-5.92,z-.64),(xx,-5.92,z-.08),.018,iron,8)
    # Repeated pilasters, cornices and parapet moulding.
    for x in [-6.45,-3.25,0,3.25,6.45]:
        cube("Facade pilaster",(x,-4.91,7.9),(.16,.18,8.5),limestone,.025)
        cube("Pilaster capital",(x,-5.02,12.0),(.42,.34,.22),limestone,.035)
    for z,w in [(3.72,14.3),(7.1,14.25),(10.9,14.3),(12.05,14.5)]:
        cube("Continuous classical cornice",(0,-4.98,z),(w,.42,.20),limestone,.04)
    cube("Parapet wall",(0,-4.3,12.55),(14.1,1.0,.85),turquoise,.06)
    # Corner chamfer bay and roof details.
    bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=.68,depth=10.8,location=(6.6,-4.65,6.0))
    corner=bpy.context.object; corner.name="Rounded chamfered corner"; corner.data.materials.append(ochre)
    for z in [4.4,8.0]:
        bpy.ops.mesh.primitive_torus_add(major_radius=.76,minor_radius=.055,major_segments=24,minor_segments=8,location=(6.6,-4.65,z),rotation=(math.pi/2,0,0))
        bpy.context.object.name="Corner balcony ring"; bpy.context.object.data.materials.append(iron)
    cube("Roof service room",(0,1.2,12.85),(4.5,3.0,1.1),ochre,.06)
    export("havana_eclectic_corner_block")


def havana_art_deco_facade():
    """Original mid-century Havana Art Deco frontage for Centro Habana streets."""
    reset()
    cream=mat("Art Deco | sun-worn ivory render",(.76,.70,.56),.92)
    mint=mat("Art Deco | seafoam accent",(.20,.43,.40),.86)
    dark=mat("Art Deco | dark window glass",(.025,.105,.14),.18,.18)
    metal=mat("Art Deco | aged bronze",(.32,.22,.12),.52,.38)
    # Five-storey 12 m wide urban facade with stepped vertical composition.
    cube("Art Deco body",(0,0,8.0),(12.0,8.0,16.0),cream,.06)
    cube("Central vertical fin",(0,-4.12,8.3),(2.2,.32,15.6),mint,.035)
    for x in [-4.4,-2.3,2.3,4.4]:
        cube("Vertical facade fin",(x,-4.12,8.0),(.20,.32,15.2),mint,.025)
    for floor in range(5):
        z=2.0+floor*2.85
        for x in [-4.1,-1.35,1.35,4.1]:
            cube("Art Deco recessed window",(x,-4.15,z),(1.25,.12,1.72),dark,.018)
            cube("Window bronze sill",(x,-4.25,z-.92),(1.55,.24,.10),metal,.018)
        cube("Horizontal streamline band",(0,-4.20,z+1.20),(11.8,.26,.12),mint,.025)
    # Stepped crown, geometric sunburst relief and entrance canopy.
    for z,w,d in [(15.8,12.2,8.2),(16.25,10.4,7.8),(16.7,8.0,7.2),(17.1,5.4,6.6)]:
        cube("Stepped Deco crown",(0,0,z),(w,d,.36),mint,.035)
    cube("Entrance surround",(0,-4.25,1.25),(2.5,.35,2.5),metal,.05)
    cube("Entrance glass",(0,-4.46,1.25),(1.75,.08,1.95),dark,.025)
    for x in [-.8,-.4,0,.4,.8]:
        cyl("Entrance fluting",(x,-4.50,.38),(x,-4.50,2.15),.025,cream,8)
    export("havana_art_deco_facade")


def malecon_seawall():
    """Modular Malecón seawall, promenade paving, benches and lamp standards."""
    reset()
    concrete=mat("Malecon | salt-weathered concrete",(.55,.54,.48),.94)
    coping=mat("Malecon | pale coral stone coping",(.78,.72,.60),.86)
    iron=mat("Malecon | oxidized iron",(.12,.16,.16),.62,.72)
    wood=mat("Malecon | bench hardwood",(.22,.12,.065),.78)
    pavement=mat("Malecon | terrazzo pavement",(.47,.45,.39),.90)
    # 16 m modular seawall segment, road-facing edge at y=0, sea beyond -Y.
    cube("Promenade pavement",(0,-2.0,.08),(16.0,5.0,.16),pavement,.025)
    cube("Seawall body",(0,-5.0,.72),(16.0,.72,1.35),concrete,.06)
    cube("Seawall coping",(0,-5.0,1.43),(16.25,.95,.20),coping,.04)
    for x in range(-7,8,2):
        cube("Seawall expansion joint",(x,-5.37,.72),(.035,.025,1.12),iron,.005)
    # Low iron safety rail set back from the coping.
    for x in range(-7,8,2):
        cyl("Promenade rail post",(x,-4.25,.15),(x,-4.25,1.05),.035,iron,10)
    cyl("Promenade top rail",(-7,-4.25,1.02),(7,-4.25,1.02),.035,iron,12)
    # One cast-iron lamp and a pair of benches make the module recognizable.
    cyl("Lamp base",(5.8,-1.2,.15),(5.8,-1.2,.55),.12,iron,16)
    cyl("Lamp standard",(5.8,-1.2,.5),(5.8,-1.2,4.2),.055,iron,12)
    cyl("Lamp cross arm",(5.8,-1.2,4.0),(6.45,-1.2,4.0),.035,iron,10)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,radius=.22,location=(6.48,-1.2,3.92))
    bpy.context.object.name="Malecón lamp globe"; bpy.context.object.data.materials.append(coping)
    for x in [-3.5,0.5]:
        cube("Bench seat",(x,-1.2,.55),(1.7,.48,.12),wood,.04)
        for sx in [-.65,.65]:
            cyl("Bench leg",(x+sx,-1.2,.15),(x+sx,-1.2,.52),.035,iron,8)
    export("havana_malecon_seawall")


palm(); colonial_house(); capitolio(); mogote(); havana_eclectic_corner_block(); havana_art_deco_facade(); malecon_seawall()
print("TRIKE_ENVIRONMENT_ASSETS_CREATED: Cuban palm, colonial townhouse, Capitolio, Vinales mogote, Havana eclectic block, Art Deco facade, Malecon seawall")
