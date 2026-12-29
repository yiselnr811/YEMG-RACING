#!/usr/bin/env python3
"""Convert a Cuba OSM PBF into a compact GeoJSON package for Blender authoring.
Run in CI/desktop with: pip install pyrosm geopandas shapely pyproj
This is an offline preprocessing step; never load the PBF in the Android game.
"""
import json, os
from pyrosm import OSM

PBF=os.environ.get("CUBA_PBF","data/cuba-latest.osm.pbf")
OUT=os.environ.get("CUBA_GEOJSON_DIR","godot/assets/geography/cuba")
os.makedirs(OUT,exist_ok=True)
osm=OSM(PBF)
layers={
 "roads": osm.get_network(network_type="driving"),
 "buildings": osm.get_buildings(),
 "landuse": osm.get_landuse(),
 "natural": osm.get_natural(),
 "places": osm.get_pois(custom_filter={"place":["city","town","village","hamlet"]}),
}
for name,gdf in layers.items():
    if gdf is None or gdf.empty:
        print(f"SKIP {name}: no features"); continue
    # WGS84 source retained; Blender importer projects locally per feature bounds.
    gdf=gdf[gdf.geometry.notna()].copy()
    gdf.to_file(os.path.join(OUT,f"{name}.geojson"),driver="GeoJSON")
    print(f"EXPORTED {name}: {len(gdf)} features")
with open(os.path.join(OUT,"ATTRIBUTION.txt"),"w",encoding="utf-8") as f:
    f.write("© OpenStreetMap contributors. Data from https://www.openstreetmap.org/copyright\n")
    f.write("Open Database License (ODbL): https://opendatacommons.org/licenses/odbl/\n")
