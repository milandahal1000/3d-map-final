"""Read the municipal boundary and contemporary Kathmandu features from Nepal OSM."""
from pathlib import Path
import json
import osmium as osm
import numpy as np
from pyproj import Transformer
import shapely as shp

pbf = Path('data/raw/modern.osm.pbf')
target = Path('build')
target.mkdir(exist_ok=True)
project = Transformer.from_crs(4326, 32645, always_xy=True)
origin = project.transform(85.3066, 27.7039)
relation = 12394677


def xy(lons, lats):
    x, y = project.transform(lons, lats)
    return np.column_stack((np.array(x)-origin[0], origin[1]-np.array(y))).round(2)


def features():
    relations = osm.FileProcessor(pbf, osm.osm.RELATION).with_filter(osm.filter.IdFilter([relation]))
    ids = {m.ref for r in relations for m in r.members if m.type == "w" and m.role == "outer"}
    assert ids
    limits = []
    ways = (osm.FileProcessor(pbf, osm.osm.NODE | osm.osm.WAY).with_locations()
            .with_filter(osm.filter.EntityFilter(osm.osm.WAY))
            .with_filter(osm.filter.KeyFilter("highway","building","boundary","waterway","natural","leisure","landuse","railway")))
    with (target/'ways.ndjson').open('w') as out:
        for w in ways:
            if len(w.nodes) < 2:
                continue
            a = w.nodes[0].location
            if not a.valid() or not (85.22 < a.lon < 85.44 and 27.61 < a.lat < 27.81):
                continue
            pts = [p.location for p in w.nodes]
            if not all(p.valid() for p in pts):
                continue
            path = xy([p.lon for p in pts], [p.lat for p in pts])
            if w.id in ids:
                limits.append(shp.LineString(path))
                ids.remove(w.id)
            out.write(json.dumps([w.id,dict(w.tags),path.tolist()],ensure_ascii=False)+'\n')
    print("Boundary components",len(limits),ids,flush=True)
    if ids:
        extra = (osm.FileProcessor(pbf, osm.osm.NODE | osm.osm.WAY).with_locations()
                 .with_filter(osm.filter.EntityFilter(osm.osm.WAY)).with_filter(osm.filter.IdFilter(list(ids))))
        for w in extra:
            pts = [p.location for p in w.nodes]
            limits.append(shp.LineString(xy([p.lon for p in pts],[p.lat for p in pts])))
    boundary = max(shp.get_parts(shp.polygonize(limits)), key=lambda p:p.area)
    print(boundary.area, boundary.bounds,flush=True)
    assert 40e6 < boundary.area < 65e6
    (target/'boundary.json').write_text(shp.to_geojson(boundary))
    nodes = (osm.FileProcessor(pbf,osm.osm.NODE)
             .with_filter(osm.filter.KeyFilter("highway","place","tourism","amenity")))
    with (target/'points.ndjson').open('w') as out:
        for n in nodes:
            loc = n.location
            if loc.valid() and 85.24 < loc.lon < 85.41 and 27.63 < loc.lat < 27.8:
                if not (n.tags.get('highway') or n.tags.get('place') or n.tags.get('tourism')):
                    continue
                pt = xy([loc.lon],[loc.lat])[0]
                if shp.contains_xy(boundary,*pt):
                    out.write(json.dumps([dict(n.tags),pt.tolist()],ensure_ascii=False)+'\n')


if __name__ == "__main__":
    features()
