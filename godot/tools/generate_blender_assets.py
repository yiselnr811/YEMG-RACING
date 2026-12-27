import bpy, math, os, sys
from mathutils import Vector

# YEMG RACING — procedural, smooth-surface passenger tricycle assets.
# Vehicle proportions are a detailed first production pass; validate against photo
# references and on-device performance before treating them as final replicas.
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
out = args[0] if args else "godot/assets/blender"

def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

def mat(name, color, metallic=0.0, rough=0.5, transmission=0.0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*color,1)
    p.inputs["Metallic"].default_value=metallic
    p.inputs["Roughness"].default_value=rough
    if "Transmission" in p.inputs: p.inputs["Transmission"].default_value=transmission
    return m

PAINT=mat("Deep automotive green enamel",(0.025,0.29,0.105),0.48,0.24)
YELLOW=mat("Taxi yellow enamel",(0.96,0.57,0.018),0.42,0.24)
RED=mat("Cuban red enamel",(0.62,0.035,0.025),0.42,0.25)
BLUE=mat("Electric blue enamel",(0.018,0.19,0.62),0.48,0.23)
RUBBER=mat("Tyre rubber",(0.012,0.014,0.016),0.0,0.82)
TREAD=mat("Tyre tread",(0.025,0.027,0.029),0.0,0.9)
METAL=mat("Polished steel",(0.48,0.53,0.57),0.88,0.22)
CHROME=mat("Chrome trim",(0.72,0.76,0.79),0.94,0.16)
DARK=mat("Chassis satin black",(0.018,0.024,0.028),0.35,0.48)
SEAT=mat("Textured black vinyl",(0.055,0.043,0.035),0.0,0.78)
GLASS=mat("Smoky safety glass",(0.035,0.13,0.18),0.28,0.13,0.18)
CANOPY=mat("Weatherproof canopy fabric",(0.12,0.15,0.16),0.0,0.86)
SOLAR=mat("Photovoltaic glass",(0.008,0.025,0.085),0.72,0.18)
LAMP=mat("Headlamp lens",(0.88,0.91,0.82),0.12,0.12)
TAIL=mat("Tail lamp red",(0.55,0.012,0.008),0.15,0.2)
RUBBER_TRIM=mat("Rubber seals",(0.012,0.016,0.018),0.0,0.8)

def smooth(o):
    if o.type=="MESH":
        for p in o.data.polygons: p.use_smooth=True
    return o

def uv(name, loc, scale, material, seg=32, rings=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o=bpy.context.object; o.name=name; o.scale=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(material); smooth(o); return o

def rod(name,a,b,r,material,vertices=16):
    d=Vector(b)-Vector(a)
    if d.length < 0.0001: return None
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=r, depth=d.length, location=(Vector(a)+Vector(b))*0.5)
    o=bpy.context.object; o.name=name; o.rotation_mode="QUATERNION"
    o.rotation_quaternion=d.to_track_quat("Z","Y"); o.data.materials.append(material)
    bevel=o.modifiers.new("Machined edge radii","BEVEL"); bevel.width=min(r*0.18,0.012); bevel.segments=2
    o.modifiers.new("Weighted normals","WEIGHTED_NORMAL"); return o

def torus(name, loc, major, minor, material, rotation=(math.pi/2,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=48, minor_segments=16, major_radius=major, minor_radius=minor, location=loc, rotation=rotation)
    o=bpy.context.object; o.name=name; o.data.materials.append(material); smooth(o); return o

def rounded_box(name,loc,scale,material,bevel=0.08):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object
    o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mod=o.modifiers.new("Automotive rounded edges","BEVEL"); mod.width=bevel; mod.segments=5
    o.modifiers.new("Corner weighted normals","WEIGHTED_NORMAL")
    o.data.materials.append(material); return o

def shell(name, stations, material, sides=32):
    # Each station: y, half-width, bottom-z, top-z. Smooth elliptical cross sections.
    verts=[]; faces=[]
    for y,w,z0,z1 in stations:
        for j in range(sides):
            a=2*math.pi*j/sides
            verts.append((w*math.cos(a),y,(z0+z1)*0.5+(z1-z0)*0.5*math.sin(a)))
    for i in range(len(stations)-1):
        for j in range(sides):
            a=i*sides+j; b=i*sides+(j+1)%sides
            faces.append((a,b,b+sides,a+sides))
    faces.append(tuple(range(sides-1,-1,-1)))
    base=(len(stations)-1)*sides; faces.append(tuple(base+j for j in range(sides)))
    mesh=bpy.data.meshes.new(name+" sculpted mesh"); mesh.from_pydata(verts,[],faces); mesh.materials.append(material)
    obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj); smooth(obj)
    sub=obj.modifiers.new("Continuous formed bodywork","SUBSURF"); sub.levels=2; sub.render_levels=2
    return obj

def panel(name, verts, material, thickness=0.012):
    mesh=bpy.data.meshes.new(name+" mesh"); mesh.from_pydata(verts,[],[tuple(range(len(verts)))])
    mesh.materials.append(material); o=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(o)
    solid=o.modifiers.new("Laminated panel thickness","SOLIDIFY"); solid.thickness=thickness
    bevel=o.modifiers.new("Soft panel perimeter","BEVEL"); bevel.width=0.018; bevel.segments=3
    return o

def wheel(name,x,y,z,r):
    # Detailed pneumatic tyre, alloy rim, hub and radial spokes.
    torus(name+" tyre", (x,y,z), r*0.76, r*0.24, RUBBER)
    torus(name+" sidewall bead",(x,y,z),r*0.62,r*0.055,TREAD)
    torus(name+" alloy rim",(x,y,z),r*0.49,r*0.055,CHROME)
    torus(name+" inner rim",(x,y,z),r*0.36,r*0.035,METAL)
    rod(name+" axle",(x,y-0.17,z),(x,y+0.17,z),r*0.12,METAL,24)
    for i in range(12):
        a=2*math.pi*i/12
        p1=(x+math.cos(a)*r*0.12,y-0.105,z+math.sin(a)*r*0.12)
        p2=(x+math.cos(a+0.18)*r*0.47,y-0.105,z+math.sin(a+0.18)*r*0.47)
        rod(name+" spoke",p1,p2,0.009,CHROME,8)
    # Raised tread lugs around circumference, deliberately low-poly for mobile GPU.
    for i in range(32):
        a=2*math.pi*i/32
        lug=rounded_box(name+" tread lug",(x+math.cos(a)*r*0.985,y,z+math.sin(a)*r*0.985),(r*0.16,r*0.25,r*0.07),TREAD,0.012)
        lug.rotation_euler[1]=-a

def frame_and_running_gear():
    # Length axis Y; front wheel positive Y, passenger section to the rear.
    rod("Main lower frame",(0,0.8,0.53),(0,-1.15,0.53),0.065,DARK)
    for x in (-0.48,0.48):
        rod("Triangular frame rail",(0,0.72,0.58),(x,-0.88,0.58),0.045,METAL)
        rod("Rear axle support",(x,-0.75,0.5),(0,-0.75,0.5),0.055,DARK)
    rod("Front steering head",(0,0.55,0.55),(0,1.03,1.18),0.075,METAL)
    rod("Front fork left",(-0.13,1.03,0.83),(-0.13,1.12,0.43),0.035,CHROME)
    rod("Front fork right",(0.13,1.03,0.83),(0.13,1.12,0.43),0.035,CHROME)
    wheel("Rear left wheel",-0.77,-0.78,0.43,0.43)
    wheel("Rear right wheel",0.77,-0.78,0.43,0.43)
    wheel("Front steering wheel",0,1.12,0.43,0.39)
    rod("Rear axle",(-0.84,-0.78,0.43),(0.84,-0.78,0.43),0.055,METAL)
    for x in (-0.77,0.77):
        uv("Rear mudguard",(x,-0.78,0.78),(0.49,0.16,0.09),paint_current)
    uv("Front mudguard",(0,1.12,0.78),(0.42,0.15,0.075),paint_current)
    # Driver saddle and handlebars.
    uv("Driver saddle",(0,0.72,1.02),(0.28,0.38,0.11),SEAT)
    rod("Handlebar stem",(0,0.83,0.94),(0,0.94,1.32),0.035,METAL)
    rod("Handlebar",( -0.42,0.94,1.31),(0.42,0.94,1.31),0.028,CHROME)
    for x in (-0.43,0.43): uv("Rubber handle grip",(x,0.94,1.31),(0.075,0.055,0.055),DARK)
    uv("Round headlight",(0,1.015,1.16),(0.16,0.095,0.16),LAMP)
    for x in (-0.22,0.22): uv("Front indicator",(x,0.99,1.02),(0.055,0.07,0.045),TAIL)

def passenger_seating(width=1.05, y=-0.42):
    rounded_box("Passenger cushion",(0,y,0.91),(width,0.72,0.19),SEAT,0.09)
    rounded_box("Passenger back cushion",(0,y-0.43,1.18),(width,0.17,0.55),SEAT,0.075)
    for x in (-width*0.43,width*0.43):
        uv("Seat bolster",(x,y,1.02),(0.075,0.31,0.14),SEAT)

def canopy(y=-0.25,z=1.95,width=1.78,length=2.0,material=CANOPY):
    # Slightly crowned roof surface, not a flat cube.
    verts=[(-width/2,y-length/2,z-0.04),(0,y-length/2,z+0.045),(width/2,y-length/2,z-0.04),
           (-width/2,y+length/2,z-0.04),(0,y+length/2,z+0.045),(width/2,y+length/2,z-0.04)]
    panel("Crowned passenger canopy",verts,material,0.045)
    for x in (-width*0.43,width*0.43):
        for yy in (y-length*0.42,y+length*0.42):
            rod("Canopy tubular upright",(x,yy,0.84),(x,yy,z-0.08),0.032,CHROME)

def glass_windscreen(y,z,width,height):
    # Broad, gently swept front windscreen with a dark rubber surround.
    verts=[(-width/2,y,z-height/2),(width/2,y,z-height/2),(width*0.43,y-0.08,z+height/2),(-width*0.43,y-0.08,z+height/2)]
    panel("Curved panoramic windscreen",verts,GLASS,0.018)
    for side in (-1,1):
        x=side*width*0.46
        rod("Windscreen seal",(x,y,z-height/2),(side*width*0.4,y-0.08,z+height/2),0.018,RUBBER_TRIM,10)

paint_current=PAINT

def vehicle(kind,path):
    global paint_current
    reset()
    paint_current={"classic":PAINT,"moto":YELLOW,"solar":RED,"eco":BLUE}[kind]
    frame_and_running_gear()
    # Sculpted rear passenger body shells, different silhouette for every vehicle.
    if kind=="classic":
        shell("Classic bicitaxi rear body",[
            (-1.25,0.55,0.58,1.13),(-1.05,0.68,0.58,1.25),(-0.55,0.69,0.58,1.27),
            (0.05,0.58,0.58,1.12),(0.30,0.42,0.58,0.91)],paint_current)
        passenger_seating(1.08,-0.38)
        canopy(-0.35,1.92,1.86,1.9,CANOPY)
        for x in (-0.57,0.57):
            rod("Passenger side rail",(x,-1.0,0.82),(x,0.18,0.82),0.035,CHROME)
        rounded_box("Rear footboard",(0,-0.1,0.62),(1.12,0.72,0.09),DARK,0.045)
    elif kind=="moto":
        shell("Motorized taxi sculpted cabin",[
            (-1.32,0.54,0.60,1.25),(-1.12,0.72,0.58,1.48),(-0.48,0.76,0.58,1.55),
            (0.12,0.68,0.58,1.44),(0.50,0.48,0.60,1.12)],paint_current)
        passenger_seating(1.22,-0.47)
        glass_windscreen(0.45,1.43,1.05,0.66)
        canopy(-0.36,1.94,1.78,1.9,CANOPY)
        for x in (-0.63,0.63):
            panel("Cabin side window",[(x,-0.98,1.23),(x,-0.1,1.28),(x,-0.1,1.72),(x,-0.98,1.68)],GLASS,0.018)
        rounded_box("Front protective bumper",(0,0.72,0.58),(1.38,0.13,0.13),CHROME,0.055)
        uv("Engine housing",(0,0.62,0.82),(0.42,0.34,0.30),DARK)
        for x in (-0.28,0.28): uv("Engine side cover",(x,0.62,0.82),(0.16,0.23,0.2),METAL)
    elif kind=="solar":
        shell("Solar electric passenger body",[
            (-1.28,0.55,0.58,1.18),(-1.08,0.72,0.58,1.42),(-0.45,0.73,0.58,1.46),
            (0.16,0.61,0.58,1.30),(0.48,0.44,0.58,1.04)],paint_current)
        passenger_seating(1.18,-0.48)
        glass_windscreen(0.44,1.39,1.0,0.56)
        canopy(-0.3,1.97,1.76,2.0,SOLAR)
        for x in (-0.53,-0.18,0.18,0.53):
            panel("Individual photovoltaic cell",[(x-0.15,-1.19,2.005),(x+0.15,-1.19,2.005),(x+0.15,0.59,2.005),(x-0.15,0.59,2.005)],SOLAR,0.009)
        for i in range(1,7):
            yy=-1.19+i*0.25
            rod("Solar cell silver conductor",(-0.68,yy,2.015),(0.68,yy,2.015),0.004,CHROME,8)
        rounded_box("Battery pack enclosure",(0,0.05,0.68),(0.82,0.72,0.32),DARK,0.12)
        uv("Charge port cover",(0.43,0.05,0.72),(0.025,0.10,0.10),CHROME)
    else:
        shell("Urban ecotaxi aerodynamic pod",[
            (-1.35,0.50,0.60,1.20),(-1.12,0.72,0.58,1.52),(-0.55,0.77,0.58,1.58),
            (0.10,0.68,0.58,1.47),(0.54,0.47,0.60,1.16)],paint_current)
        passenger_seating(1.25,-0.48)
        glass_windscreen(0.50,1.45,1.12,0.70)
        canopy(-0.34,2.0,1.82,2.02,CANOPY)
        for x in (-0.66,0.66):
            rod("Eco cabin A pillar",(x,0.42,1.12),(x*0.78,0.15,1.93),0.042,CHROME)
            rod("Eco cabin rear pillar",(x,-1.05,1.12),(x*0.78,-1.05,1.93),0.042,CHROME)
        for x in (-0.68,0.68):
            panel("Eco panoramic side glass",[(x,-0.93,1.28),(x,-0.08,1.30),(x*0.82,-0.12,1.83),(x*0.82,-0.88,1.83)],GLASS,0.016)
        rounded_box("Eco front bumper",(0,0.82,0.58),(1.42,0.14,0.15),CHROME,0.06)
    # Common realistic finishing details.
    for x in (-0.48,0.48):
        uv("Rear tail lamp",(x,-1.31,0.91),(0.075,0.045,0.12),TAIL)
        rod("Rear grab rail",(x,-1.24,0.72),(x,-1.24,0.96),0.025,CHROME,10)
    for side in (-1,1):
        uv("Side mirror",(side*0.49,0.83,1.43),(0.10,0.045,0.065),CHROME)
        rod("Mirror stalk",(side*0.12,0.86,1.28),(side*0.49,0.83,1.43),0.012,METAL,8)
    os.makedirs(os.path.dirname(path),exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path,export_format="GLB",use_selection=True,export_apply=True)

TRACKS={
"neon_city":[(-42,-30),(-10,-48),(34,-42),(48,-8),(28,30),(-18,42),(-48,12)],
"desert_run":[(-60,-12),(-35,-38),(10,-34),(48,-12),(58,22),(18,44),(-30,32)],
"coastline":[(-50,-40),(-12,-48),(32,-24),(48,8),(24,42),(-12,48),(-48,16)],
"mountain_pass":[(-42,42),(-50,10),(-28,-26),(0,-42),(24,-18),(48,10),(26,38)],
"pro_circuit":[(-42,-32),(38,-32),(42,-8),(20,0),(42,18),(38,38),(-42,38),(-48,8)],
"rain_night":[(-48,-28),(-8,-48),(38,-30),(48,12),(18,46),(-30,36),(-48,4)]}

def track(name,points,path):
    reset(); verts=[]; faces=[]; width=7.0
    for i,p in enumerate(points):
        q=points[(i+1)%len(points)]; d=Vector((q[0]-p[0],q[1]-p[1])).normalized()
        side=Vector((-d.y,d.x))*width
        verts.extend([(p[0]+side.x,p[1]+side.y,0.03),(p[0]-side.x,p[1]-side.y,0.03)])
    for i in range(len(points)):
        j=(i+1)%len(points); a=i*2; b=j*2; faces.append((a,a+1,b+1,b))
    mesh=bpy.data.meshes.new(name+"_RoadMesh"); mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat(name+"_Asphalt",(0.12,0.14,0.16),0.12,0.8))
    obj=bpy.data.objects.new(name+"_Road",mesh); bpy.context.collection.objects.link(obj)
    solid=obj.modifiers.new("Road thickness","SOLIDIFY"); solid.thickness=0.18
    bevel=obj.modifiers.new("Road edge bevel","BEVEL"); bevel.width=0.12; bevel.segments=2
    for p in points:
        bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=0.22,depth=0.65,location=(p[0],p[1],0.38))
        post=bpy.context.object; post.name="Track marker"; post.data.materials.append(YELLOW)
    os.makedirs(os.path.dirname(path),exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path,export_format="GLB",use_selection=True,export_apply=True)

for k in ("classic","moto","solar","eco"):
    vehicle(k,os.path.join(out,"vehicles",k+".glb"))
for k,pts in TRACKS.items():
    track(k,pts,os.path.join(out,"tracks",k+".glb"))
print("YEMG detailed tricycle and circuit assets generated:",out)
