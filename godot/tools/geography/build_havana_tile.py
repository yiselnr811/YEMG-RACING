#!/usr/bin/env python3
"""Cut an OSM-derived Havana tile and build lightweight 3D authoring geometry."""
from pathlib import Path
import json
import math
import sys

import networkx as nx

import geopandas as gpd
import trimesh
from shapely.geometry import Polygon, MultiPolygon, LineString
from shapely.ops import triangulate

SRC = Path(sys.argv[1])
OUT = Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)

# Historic centre + Malecón / Capitolio area. EPSG:4326 bounds, then metric UTM 17N.
BBOX = (-82.375, 23.125, -82.345, 23.155)
TARGET_CRS = "EPSG:32617"
roads = gpd.read_file(SRC, layer="roads", bbox=BBOX)
buildings = gpd.read_file(SRC, layer="buildings", bbox=BBOX)
roads = roads[roads.geometry.notna() & ~roads.geometry.is_empty].to_crs(TARGET_CRS)
buildings = buildings[buildings.geometry.notna() & ~buildings.geometry.is_empty].to_crs(TARGET_CRS)
# Keep mapped motor/urban roads; preserve named avenues and residential streets.
roads = roads[roads["highway"].isin([
    "motorway", "trunk", "primary", "secondary", "tertiary",
    "unclassified", "residential", "living_street", "service"
])].copy()
roads = roads[roads.geometry.geom_type.isin(["LineString", "MultiLineString"])]
buildings = buildings[buildings.geometry.geom_type.isin(["Polygon", "MultiPolygon"])].copy()
# Remove pathological giant footprints and cap data to a mobile-friendly authoring tile.
buildings = buildings[buildings.geometry.area.between(20, 12000)].copy()
if len(roads) > 5000:
    roads = roads.iloc[:5000].copy()
if len(buildings) > 4500:
    buildings = buildings.iloc[:4500].copy()

roads.to_file(OUT / "havana_roads.geojson", driver="GeoJSON")
buildings.to_file(OUT / "havana_buildings.geojson", driver="GeoJSON")

# Build a connected street graph and identify a provisional closed loop near
# the Capitolio. This is a GIS candidate only: one-way rules, access, safety,
# surface and in-game drivability still require manual review.
road_graph = nx.Graph()
for _, row in roads.iterrows():
    geom = row.geometry
    lines = list(geom.geoms) if geom.geom_type == "MultiLineString" else [geom]
    for line in lines:
        coords = list(line.coords)
        for a, b in zip(coords, coords[1:]):
            u = (round(a[0], 1), round(a[1], 1))
            v = (round(b[0], 1), round(b[1], 1))
            if u == v:
                continue
            length = math.dist(a, b)
            if not road_graph.has_edge(u, v) or length < road_graph[u][v]["length"]:
                road_graph.add_edge(
                    u, v, length=length,
                    name=str(row.get("name") or ""),
                    highway=str(row.get("highway") or "")
                )

capitolio = gpd.GeoSeries.from_xy(
    [-82.3666], [23.1353], crs="EPSG:4326"
).to_crs(TARGET_CRS).iloc[0]
route_choices = []
for cycle in nx.cycle_basis(road_graph):
    if len(cycle) < 4:
        continue
    cycle_length = sum(
        road_graph[cycle[i]][cycle[(i + 1) % len(cycle)]]["length"]
        for i in range(len(cycle))
    )
    nearest_capitolio_m = min(
        math.dist(point, (capitolio.x, capitolio.y)) for point in cycle
    )
    if 1200 <= cycle_length <= 3500 and nearest_capitolio_m <= 250:
        route_choices.append((
            abs(cycle_length - 2000) + nearest_capitolio_m * 0.3,
            cycle, cycle_length, nearest_capitolio_m
        ))

route_candidate = None
if route_choices:
    _, cycle, cycle_length, nearest_capitolio_m = min(route_choices, key=lambda x: x[0])
    cycle_coords = list(cycle) + [cycle[0]]
    route_line_metric = LineString(cycle_coords)
    route_streets = []
    for i in range(len(cycle)):
        edge = road_graph[cycle[i]][cycle[(i + 1) % len(cycle)]]
        street = edge["name"] or "Unnamed OSM road"
        if not route_streets or route_streets[-1] != street:
            route_streets.append(street)
    route_line_wgs84 = gpd.GeoSeries(
        [route_line_metric], crs=TARGET_CRS
    ).to_crs("EPSG:4326").iloc[0]
    route_candidate = {
        "name": "Centro Habana – Capitolio (candidate A)",
        "status": "provisional_gis_loop_not_gameplay_validated",
        "length_m": round(cycle_length, 1),
        "nearest_capitolio_m": round(nearest_capitolio_m, 1),
        "road_names_in_order": route_streets,
        "geometry": route_line_wgs84
    }
    gpd.GeoDataFrame([{
        "name": route_candidate["name"],
        "status": route_candidate["status"],
        "length_m": route_candidate["length_m"],
        "nearest_capitolio_m": route_candidate["nearest_capitolio_m"],
        "geometry": route_line_wgs84
    }], crs="EPSG:4326").to_file(
        OUT / "havana_route_candidate.geojson", driver="GeoJSON"
    )
    (OUT / "Havana-route-candidate.json").write_text(
        json.dumps({k: v for k, v in route_candidate.items() if k != "geometry"},
                   ensure_ascii=False, indent=2)
    )

# Local origin near the Capitolio. GeoPackage stays WGS84; runtime geometry is metres.
origin = gpd.GeoSeries.from_xy([-82.3666], [23.1353], crs="EPSG:4326").to_crs(TARGET_CRS).iloc[0]
ox, oy = origin.x, origin.y
meshes = []
road_count = 0
building_count = 0

def add_extruded_polygon(poly, height, material_name):
    global building_count, road_count
    if poly.is_empty or poly.area < 2:
        return
    # Roof triangulation is clipped to the footprint; side walls use each exterior edge.
    tris = [t for t in triangulate(poly) if poly.covers(t.representative_point())]
    verts, faces = [], []
    for tri in tris:
        coords = list(tri.exterior.coords)[:3]
        base = len(verts)
        verts.extend([(x-ox, 0.08, y-oy) for x,y in coords])
        verts.extend([(x-ox, height, y-oy) for x,y in coords])
        faces.extend([(base,base+2,base+1),(base+3,base+4,base+5)])
    coords = list(poly.exterior.coords)
    for (x1,y1),(x2,y2) in zip(coords, coords[1:]):
        base = len(verts)
        verts.extend([(x1-ox,0.08,y1-oy),(x2-ox,0.08,y2-oy),
                      (x2-ox,height,y2-oy),(x1-ox,height,y1-oy)])
        faces.extend([(base,base+1,base+2),(base,base+2,base+3)])
    if faces:
        mesh = trimesh.Trimesh(vertices=verts, faces=faces, process=True)
        if len(mesh.faces):
            color = [145, 116, 88, 255] if material_name == "building" else [58, 62, 64, 255]
            mesh.visual.face_colors = color
            meshes.append(mesh)

for geom in roads.geometry:
    lines = list(geom.geoms) if geom.geom_type == "MultiLineString" else [geom]
    for line in lines:
        width = 8.0
        road_poly = line.buffer(width/2, cap_style="flat", join_style="mitre")
        if road_poly.geom_type == "Polygon":
            add_extruded_polygon(road_poly, 0.16, "road")
            road_count += 1

for _, row in buildings.iterrows():
    geom = row.geometry
    polys = list(geom.geoms) if geom.geom_type == "MultiPolygon" else [geom]
    for poly in polys:
        area = poly.area
        # Conservative procedural height where OSM has no measured levels.
        levels = row.get("building:levels", None)
        try:
            height = max(3.0, min(24.0, float(levels) * 3.0))
        except (TypeError, ValueError):
            height = max(3.0, min(18.0, 4.0 + math.sqrt(area) * 0.32))
        add_extruded_polygon(poly, height, "building")
        building_count += 1

scene = trimesh.Scene()
for i, mesh in enumerate(meshes):
    scene.add_geometry(mesh, node_name=f"havana_mesh_{i:05d}")
scene.export(OUT / "TRIKE-Havana-Centro-3D.glb")

summary = {
    "source": "Geofabrik Cuba OSM extract / OpenStreetMap contributors",
    "license": "ODbL 1.0; see ATTRIBUTION.txt",
    "source_crs": "EPSG:4326",
    "mesh_crs": TARGET_CRS,
    "local_origin_wgs84": [-82.3666, 23.1353],
    "bbox_wgs84": list(BBOX),
    "road_features": int(len(roads)),
    "building_features": int(len(buildings)),
    "road_mesh_parts": road_count,
    "building_mesh_parts": building_count,
    "route_candidate": ({k: v for k, v in route_candidate.items() if k != "geometry"}
                        if route_candidate else None),
    "glb": "TRIKE-Havana-Centro-3D.glb",
    "note": "OSM-derived urban geometry for authoring; procedural building heights are estimates, not surveyed measurements. Not yet a playable race circuit."
}
(OUT / "Havana-tile-report.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2))
print(json.dumps(summary, ensure_ascii=False))
