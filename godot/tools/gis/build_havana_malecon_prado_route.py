#!/usr/bin/env python3
"""Build a real closed Havana Malecón–Prado circuit from the OSM road graph.

The script deliberately fails instead of inventing connectors when it cannot
find a connected, drivable OSM cycle that uses both the Malecón and Prado.
Run from repository root. Output is consumed by the Godot runtime.
"""
import argparse
import json
import math
from itertools import islice
import os
import sys
import time
import urllib.parse
import urllib.request

try:
    import networkx as nx
except ImportError as exc:
    raise SystemExit("NETWORKX_REQUIRED: install python3-networkx") from exc

BBOX = (23.1250, -82.3750, 23.1500, -82.3450)  # south, west, north, east
OVERPASS_ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]
DRIVABLE = {"primary", "secondary", "tertiary", "unclassified", "residential", "living_street", "service"}
MIN_LENGTH_M = 1000.0
MAX_LENGTH_M = 4500.0


def norm(value):
    return str(value or "").strip().lower().replace("á", "a").replace("é", "e").replace("í", "i").replace("ó", "o").replace("ú", "u")


def labels_for(tags):
    fields = ("name", "name:es", "official_name", "alt_name", "alt_name:es", "short_name", "loc_name")
    return [str(tags[k]).strip() for k in fields if tags.get(k)]


def label_flags(labels):
    joined = " | ".join(norm(x) for x in labels)
    malecon = "malecon" in joined or "avenida de maceo" in joined or "maceo" in joined
    prado = "prado" in joined or "paseo de marti" in joined or "paseo marti" in joined
    return malecon, prado


def haversine(a, b):
    lat1, lon1 = math.radians(a[0]), math.radians(a[1])
    lat2, lon2 = math.radians(b[0]), math.radians(b[1])
    dlat, dlon = lat2 - lat1, lon2 - lon1
    h = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 6371008.8 * 2 * math.asin(math.sqrt(h))


def fetch_osm():
    south, west, north, east = BBOX
    query = (
        '[out:json][timeout:90];'
        f'way["highway"]["name"]({south},{west},{north},{east});'
        'out body geom;'
    )
    payload = urllib.parse.urlencode({"data": query}).encode("utf-8")
    last_error = None
    for endpoint in OVERPASS_ENDPOINTS:
        for attempt in range(2):
            try:
                req = urllib.request.Request(
                    endpoint, data=payload, headers={
                        "User-Agent": "TRIKE-YEMG-HavanaCircuitBuilder/1.0 (OSM data attribution included)",
                        "Content-Type": "application/x-www-form-urlencoded",
                    }
                )
                with urllib.request.urlopen(req, timeout=120) as response:
                    return json.loads(response.read().decode("utf-8"))
            except Exception as exc:
                last_error = exc
                time.sleep(3 + attempt * 4)
    raise RuntimeError(f"OVERPASS_FETCH_FAILED: {last_error}")


def build_graph(osm):
    graph = nx.Graph()
    for way in osm.get("elements", []):
        if way.get("type") != "way":
            continue
        tags = way.get("tags", {})
        highway = tags.get("highway", "")
        if highway not in DRIVABLE:
            continue
        if norm(tags.get("access")) in ("no", "private") or norm(tags.get("vehicle")) in ("no", "private") or norm(tags.get("motor_vehicle")) in ("no", "private"):
            continue
        geometry = way.get("geometry", [])
        node_ids = way.get("nodes", [])
        if len(geometry) < 2 or len(node_ids) != len(geometry):
            continue
        labels = labels_for(tags)
        record_base = {
            "way_id": int(way["id"]),
            "labels": labels,
            "highway": highway,
            "oneway": norm(tags.get("oneway", "yes" if tags.get("junction") == "roundabout" else "no")),
        }
        for index in range(len(node_ids) - 1):
            u, v = int(node_ids[index]), int(node_ids[index + 1])
            if u == v:
                continue
            a = (float(geometry[index]["lat"]), float(geometry[index]["lon"]))
            b = (float(geometry[index + 1]["lat"]), float(geometry[index + 1]["lon"]))
            length = haversine(a, b)
            graph.add_node(u, lat=a[0], lon=a[1])
            graph.add_node(v, lat=b[0], lon=b[1])
            record = dict(record_base)
            record["from_node"] = u
            record["to_node"] = v
            record["length_m"] = length
            if graph.has_edge(u, v):
                graph[u][v]["records"].append(record)
                graph[u][v]["length_m"] = min(graph[u][v]["length_m"], length)
            else:
                graph.add_edge(u, v, length_m=length, records=[record])
    return graph


def edge_records(graph, u, v):
    return graph[u][v].get("records", [])


def edge_flags(graph, u, v):
    malecon = prado = False
    for record in edge_records(graph, u, v):
        a, b = label_flags(record["labels"])
        malecon = malecon or a
        prado = prado or b
    return malecon, prado


def edge_direction_allowed(graph, u, v):
    records = edge_records(graph, u, v)
    for record in records:
        one_way = record["oneway"]
        if one_way in ("yes", "1", "true"):
            if record["from_node"] == u and record["to_node"] == v:
                return True
        elif one_way == "-1":
            if record["from_node"] == v and record["to_node"] == u:
                return True
        else:
            return True
    return False


def cycle_is_drivable(graph, cycle):
    forward = all(edge_direction_allowed(graph, cycle[i], cycle[(i + 1) % len(cycle)]) for i in range(len(cycle)))
    reverse_cycle = list(reversed(cycle))
    reverse = all(edge_direction_allowed(graph, reverse_cycle[i], reverse_cycle[(i + 1) % len(reverse_cycle)]) for i in range(len(reverse_cycle)))
    if forward:
        return cycle
    if reverse:
        return reverse_cycle
    return None


def cycle_length(graph, cycle):
    return sum(float(graph[cycle[i]][cycle[(i + 1) % len(cycle)]].get("length_m", 0.0)) for i in range(len(cycle)))


def cycle_road_names(graph, cycle):
    ordered = []
    for i in range(len(cycle)):
        u, v = cycle[i], cycle[(i + 1) % len(cycle)]
        records = edge_records(graph, u, v)
        name = next((record["labels"][0] for record in records if record["labels"]), "Unnamed road")
        if not ordered or ordered[-1] != name:
            ordered.append(name)
    if len(ordered) > 1 and ordered[0] == ordered[-1]:
        ordered.pop()
    return ordered


def choose_cycle(graph):
    # Prefer a real circuit that starts at the mapped Malecón/Prado junction.
    # Build cycles from one Malecón edge + one Prado edge and enumerate
    # alternative simple road paths between their opposite endpoints.
    candidates = []
    for start_node in graph.nodes:
        malecon_neighbors = []
        prado_neighbors = []
        for neighbour in graph.neighbors(start_node):
            is_malecon, is_prado = edge_flags(graph, start_node, neighbour)
            if is_malecon:
                malecon_neighbors.append(neighbour)
            if is_prado:
                prado_neighbors.append(neighbour)
        if not malecon_neighbors or not prado_neighbors:
            continue
        reduced = graph.copy()
        reduced.remove_node(start_node)
        for malecon_node in malecon_neighbors:
            for prado_node in prado_neighbors:
                if malecon_node == prado_node or not reduced.has_node(malecon_node) or not reduced.has_node(prado_node):
                    continue
                try:
                    paths = nx.shortest_simple_paths(reduced, malecon_node, prado_node, weight="length_m")
                    for path in islice(paths, 60):
                        cycle = [start_node] + list(path)
                        if len(cycle) < 12:
                            continue
                        length = cycle_length(graph, cycle)
                        if length < MIN_LENGTH_M:
                            continue
                        if length > MAX_LENGTH_M:
                            break
                        oriented = cycle_is_drivable(graph, cycle)
                        if oriented is None:
                            continue
                        if start_node in oriented and oriented[0] != start_node:
                            index = oriented.index(start_node)
                            oriented = oriented[index:] + oriented[:index]
                        candidates.append((abs(length - 2200.0), length, oriented))
                except (nx.NetworkXNoPath, nx.NodeNotFound):
                    continue

    # Fallback to the cycle basis only when the intersection-led search cannot
    # find a suitable loop; still require a junction on that cycle.
    if not candidates:
        for raw_cycle in nx.cycle_basis(graph):
            if len(raw_cycle) < 12:
                continue
            length = cycle_length(graph, raw_cycle)
            if not MIN_LENGTH_M <= length <= MAX_LENGTH_M:
                continue
            malecon = prado = False
            for i in range(len(raw_cycle)):
                a, b = edge_flags(graph, raw_cycle[i], raw_cycle[(i + 1) % len(raw_cycle)])
                malecon = malecon or a
                prado = prado or b
            if not (malecon and prado):
                continue
            oriented = cycle_is_drivable(graph, raw_cycle)
            if oriented is None:
                continue
            intersections = []
            cycle_nodes = set(oriented)
            for node in oriented:
                adjacent_malecon = adjacent_prado = False
                for neighbour in graph.neighbors(node):
                    if neighbour not in cycle_nodes:
                        continue
                    a, b = edge_flags(graph, node, neighbour)
                    adjacent_malecon = adjacent_malecon or a
                    adjacent_prado = adjacent_prado or b
                if adjacent_malecon and adjacent_prado:
                    intersections.append(node)
            if not intersections:
                continue
            start_node = min(intersections, key=lambda n: (graph.nodes[n]["lat"], graph.nodes[n]["lon"]))
            index = oriented.index(start_node)
            oriented = oriented[index:] + oriented[:index]
            candidates.append((abs(length - 2200.0), length, oriented))

    if not candidates:
        raise RuntimeError(
            "NO_VALID_MALECON_PRADO_CYCLE: OSM graph did not yield a 1.0–4.5 km "
            "closed drivable cycle containing both mapped road families and their junction. "
            "No synthetic connector was created."
        )
    candidates.sort(key=lambda item: (item[0], item[1]))
    return candidates[0][2]

def project_local(points):
    origin_lat = sum(point[0] for point in points) / len(points)
    origin_lon = sum(point[1] for point in points) / len(points)
    lat_scale = 110574.0
    lon_scale = 111320.0 * math.cos(math.radians(origin_lat))
    local = [[(lon - origin_lon) * lon_scale, (lat - origin_lat) * lat_scale] for lat, lon in points]
    return [origin_lon, origin_lat], local


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default="godot/assets/geography/havana_malecon_prado_route.json")
    args = parser.parse_args()
    osm = fetch_osm()
    graph = build_graph(osm)
    if graph.number_of_nodes() < 20:
        raise RuntimeError(f"OSM_GRAPH_TOO_SMALL: {graph.number_of_nodes()} nodes")
    cycle = choose_cycle(graph)
    geographic = [[graph.nodes[node]["lat"], graph.nodes[node]["lon"]] for node in cycle]
    origin, local = project_local(geographic)
    length = cycle_length(graph, cycle)
    max_segment = max(haversine(geographic[i], geographic[(i + 1) % len(geographic)]) for i in range(len(geographic)))
    if max_segment > 250.0:
        raise RuntimeError(f"OSM_ROUTE_GAP_TOO_LARGE: {max_segment:.1f} m")
    if len(local) < 12 or length < MIN_LENGTH_M:
        raise RuntimeError("OSM_ROUTE_GEOMETRY_INVALID")
    road_names_by_segment = []
    malecon_segment_indices = []
    prado_segment_indices = []
    for index in range(len(cycle)):
        u, v = cycle[index], cycle[(index + 1) % len(cycle)]
        records = edge_records(graph, u, v)
        labels = next((record["labels"] for record in records if record["labels"]), ["Unnamed road"])
        road_name = labels[0]
        road_names_by_segment.append(road_name)
        is_malecon, is_prado = label_flags(labels)
        if is_malecon:
            malecon_segment_indices.append(index)
        if is_prado:
            prado_segment_indices.append(index)
    payload = {
        "name": "TRIKE · Circuito La Habana Malecón–Prado",
        "status": "osm_graph_cycle_verified",
        "source": "OpenStreetMap contributors via Overpass API",
        "source_url": "https://www.openstreetmap.org/copyright",
        "license": "ODbL 1.0",
        "osm_data_timestamp": osm.get("osm3s", {}).get("timestamp_osm_base", "not-reported"),
        "source_crs": "EPSG:4326",
        "local_crs": "local equirectangular metres centred on route",
        "origin_wgs84": origin,
        "length_m": round(length, 1),
        "max_segment_m": round(max_segment, 1),
        "road_names_in_order": cycle_road_names(graph, cycle),
        "road_names_by_segment": road_names_by_segment,
        "malecon_segment_indices": malecon_segment_indices,
        "prado_segment_indices": prado_segment_indices,
        "points_local_m": [[round(x, 2), round(y, 2)] for x, y in local],
        "points_wgs84": [[round(lon, 7), round(lat, 7)] for lat, lon in geographic],
        "closed_cycle": True,
        "oneway_direction_checked": True,
        "gameplay_review": "pending physical and visual validation",
        "attribution": "© OpenStreetMap contributors",
    }
    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)
    with open(args.output, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, ensure_ascii=False, indent=2)
        handle.write("\n")
    print(
        "HAVANA_OSM_ROUTE_OK: %.1f m | %d nodes | max segment %.1f m | roads: %s"
        % (length, len(cycle), max_segment, " → ".join(payload["road_names_in_order"]))
    )


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print("HAVANA_OSM_ROUTE_BUILD_FAILED:", error, file=sys.stderr)
        raise
