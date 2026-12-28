"""Bake projected OSM geometry to independent 128 m streaming cells.

Coordinates are metres east and south of the survey origin. The mesh stream
contains triangle positions, local material UV, surface code and variation.
"""
from collections import defaultdict
import argparse
import json
import math
from pathlib import Path
import re
import struct
import zlib

import numpy as np
from PIL import Image, ImageDraw
from pyproj import Transformer
import rasterio
from rasterio.warp import reproject, Resampling
from scipy.ndimage import gaussian_filter
import shapely as g

RAW = Path("build")
OUT = Path("godot/map")
CELL = 128
SIZE = 1024
STEP = 16
HALF = SIZE*STEP//2
ROAD = {"trunk": 9, "primary": 9, "secondary": 8, "tertiary": 7, "residential": 5,
        "unclassified": 5, "living_street": 4, "service": 3.5, "motorway": 10,
        "pedestrian": 3, "footway": 1.6, "path": 1.5, "cycleway": 2, "steps": 1.8, "track": 3}
WALK = {"pedestrian","footway","steps","path","cycleway"}
SITES = {"swayambhunath": (-1579,-1244,20), "boudha": (5450,-1878,48),
         "kasthamandap_today": (-153,40,13), "dharahara_today": (516,373,15)}
PLACES = {"New Baneshwor": (2840,1780), "Maitighar": (1352,1057),
          "Swayambhunath": (-1579,-1244), "Boudhanath": (5450,-1878),
          "Durbar Square": (-80,-12), "Dharahara": (516,373),
          "Thamel": (520,-1350), "Ratna Park": (920,-350), "New Road": (246,65),
          "Chabahil": (4000,-1630), "Pashupatinath": (4110,-720),
          "Durbar Marg": (1100,-860), "Asan": (512,-430), "Kalanki": (-2470,1150),
          "Koteshwor": (4200,2820), "Maharajgunj": (2370,-3890)}

def terrain():
    x,y = Transformer.from_crs(4326,32645,always_xy=True).transform(85.3066,27.7039)
    heights = np.empty((SIZE,SIZE),np.float32)
    with rasterio.open('data/raw/dem.tif') as source:
        reproject(rasterio.band(source,1),heights,dst_crs=32645,
                  dst_transform=rasterio.transform.from_origin(x-HALF-8,y+HALF+8,STEP,STEP),
                  resampling=Resampling.bilinear)
    # Smooth away roof spikes from the surface survey. Keep the city rideable.
    heights = gaussian_filter(heights,3.2)
    heights = (heights-heights[512,512])*.42
    heights.astype('<f4').tofile(OUT/'height.bin')
    return heights


def elevation(p):
    a = np.clip(p/STEP+SIZE//2,0,SIZE-1.001)
    x,z = a.astype(np.int32).T
    u,v = (a-np.column_stack((x,z))).T
    return ((1-u)*(1-v)*dem[z,x]+u*(1-v)*dem[z,x+1]+(1-u)*v*dem[z+1,x]+u*v*dem[z+1,x+1])


def coords(p,y):
    return np.column_stack((p[:,0],y,p[:,1]))


def cell(p):
    return math.floor(p[0]/CELL),math.floor(p[1]/CELL)


def metadata(p,kind,item):
    meta[cell(p)][kind].append(item)


def triangles(pts, code, uv=None, variation=0):
    """N triangles, attributes stored per vertex. Group without Python loops over faces."""
    if len(pts)==0:
        return
    a = np.zeros((*pts.shape[:2],7),np.float32)
    a[:,:,:3] = pts
    if uv is not None:
        a[:,:,3:5] = uv
    a[:,:,5] = code
    a[:,:,6] = variation
    a[:,:,:3] = a[:,:,:3].round(2)
    tile = np.floor(pts.mean(axis=1)[:,[0,2]]/CELL).astype(int)
    key = tile[:,0]*1000+tile[:,1]
    order = np.argsort(key,kind='stable')
    for ix in np.split(order,np.flatnonzero(np.diff(key[order]))+1):
        chunks[tuple(tile[ix[0]])].append(a[ix])


def quads(pts,code,uv=None,variation=0):
    for corners in ([0,1,2],[0,2,3]):
        triangles(pts[:,corners],code,uv[:,corners] if uv is not None else None,variation)


def number(tags, key, fallback):
    m = re.match(r'^[0-9]+(?:\.[0-9]+)?',tags.get(key,''))
    return float(m[0]) if m else fallback


def read_features(zone):
    homes, heights, types, lines, widths, flags, greens, rivers = [],[],[],[],[],[],[],[]
    g.prepare(zone)
    xmin,zmin,xmax,zmax = zone.bounds
    with (RAW/'ways.ndjson').open() as source:
        for line in source:
            ident,t,p = json.loads(line)
            x,z = p[0]
            b = t.get('building')
            if b and not (xmin<x<xmax and zmin<z<zmax):
                continue
            if len(p)<2:
                continue
            if b and b not in ('no','roof','construction','ruins') and len(p)>=4 and p[0]==p[-1]:
                if not g.intersects_xy(zone,x,z):
                    continue
                homes.append(g.Polygon(p))
                floor = number(t,'building:levels', 2+(ident%3))
                heights.append(max(2.7,min(90,number(t,'height',3.12*floor))))
                types.append(ident%1999)
                continue
            road = t.get('highway','').removesuffix('_link')
            stream = t.get('waterway')
            park = t.get('leisure') in ('garden','park','pitch','playground') or t.get('landuse') in ('forest','grass','recreation_ground') or t.get('natural') in ('wood','water')
            if not (road in ROAD or park or stream in ('river','stream','canal')):
                continue
            shape = g.LineString(p)
            if not g.intersects(zone,shape):
                continue
            if park and p[0]==p[-1] and len(p)>3:
                greens.append((p,t.get('natural')=='water'))
                continue
            clipped = shape if zone.contains(shape) else shape.intersection(zone)
            for s in g.get_parts(clipped):
                if s.geom_type!='LineString' or s.length<.35:
                    continue
                if road not in ROAD:
                    rivers.append((s,number(t,'width',16 if stream=='river' else 3)))
                    continue
                one = t.get('oneway') in ('yes','1','-1') or t.get('junction')=='roundabout'
                if t.get('oneway')=='-1':
                    s = g.reverse(s)
                major = road in ('motorway','trunk','primary','secondary','tertiary')
                width = number(t,'width',max(number(t,'lanes',0)*3,ROAD[road]))
                width = min(21,max(1.25,width))
                walk = road in WALK
                sky = walk and t.get('bridge') not in (None,'no') and t.get('layer','1')!='0'
                lines.append(s)
                widths.append(width)
                flags.append((walk,one,major,sky))
    return (np.array(homes),np.array(heights),np.array(types),np.array(lines),
            np.array(widths),np.array(flags),greens,rivers)


def buildings(homes,heights,types,protected):
    # Cut only the offending parts of real footprints. Keep the largest usable remnant.
    homes = g.buffer(homes,0)
    homes = g.simplify(homes,.22)
    tree = g.STRtree(protected)
    i,j = tree.query(homes,predicate='intersects')
    # Process at most one subtraction per building in each vector operation.
    while len(i):
        first = np.r_[True,i[1:]!=i[:-1]]
        homes[i[first]] = g.difference(homes[i[first]],protected[j[first]])
        i,j = i[~first],j[~first]
    parts,idx = g.get_parts(homes,return_index=True)
    areas = g.area(parts)
    best = np.zeros(len(homes))
    np.maximum.at(best,idx,areas)
    keep = (areas>=5)&(areas==best[idx])&(g.length(parts)<areas*1.7)
    parts,idx = parts[keep],idx[keep]
    print("Usable buildings",len(parts),flush=True)
    for pos in range(0,len(parts),4000):
        m = parts[pos:pos+4000]
        ids = idx[pos:pos+4000]
        rings, map_id = g.get_rings(m,return_index=True)
        pts, ri = g.get_coordinates(rings,return_index=True)
        hi = map_id[ri]
        ground = elevation(pts)
        top = np.full(len(m),-1000.)
        low = np.full(len(m),1000.)
        np.maximum.at(top,hi,ground)
        np.minimum.at(low,hi,ground)
        top += heights[ids]+.15
        edges = np.flatnonzero(ri[:-1]==ri[1:])
        a,b = pts[edges],pts[edges+1]
        k = hi[edges]
        base = low[k]-.28
        roof = top[k]
        corners = np.stack([coords(a,base),coords(b,base),coords(b,roof),coords(a,roof)],axis=1)
        tex = np.zeros((len(k),4,2))
        tex[:,1:3,0] = np.linalg.norm(b-a,axis=1)[:,None]
        tex[:,:2,1] = (base-roof)[:,None]
        quads(corners,4,tex,(types[ids[k]]+2048*np.maximum(1,np.rint(heights[ids[k]]/3.14)))[:,None])
        tris,mi = g.get_parts(g.constrained_delaunay_triangles(m),return_index=True)
        if len(mi):
            points = g.get_coordinates(tris).reshape(-1,4,2)[:,:3].reshape(-1,2)
            triangles(coords(points,np.repeat(top[mi],3)).reshape(-1,3,3),5,variation=types[ids[mi],None])
    return len(parts)


def strips(a,b,w,h,code,seed=0,overlap=.08):
    direction = b-a
    length = np.maximum(.001,np.linalg.norm(direction,axis=1))
    direction /= length[:,None]
    normal = direction[:,::-1]*[1,-1]
    a,b = a-direction*overlap,b+direction*overlap
    side = normal*np.asarray(w).reshape(-1,1)*.5
    points = np.stack((a+side,b+side,b-side,a-side),axis=1).reshape(-1,2)
    mesh = coords(points,elevation(points)+h).reshape(-1,4,3)
    uv = np.zeros((len(a),4,2))
    uv[:,1:3,0] = length[:,None]
    uv[:,0:2,1] = 1
    uv[:,2:,1] = -1
    quads(mesh,code,uv,seed)


def segments(lines,step=10):
    points,ids = g.get_coordinates(g.segmentize(lines,step),return_index=True)
    i = np.flatnonzero((ids[:-1]==ids[1:])&(np.sum(np.diff(points,axis=0)**2,axis=1)>.006))
    return points[i],points[i+1],ids[i]


def ground_mesh(zone):
    xmin,zmin,xmax,zmax = zone.bounds
    xs = np.arange(math.floor(xmin/CELL)-2,math.ceil(xmax/CELL)+2)
    zs = np.arange(math.floor(zmin/CELL)-2,math.ceil(zmax/CELL)+2)
    x,z = np.meshgrid(xs,zs)
    tiles = np.stack([x.ravel(),z.ravel()],axis=1)
    tiles = tiles[g.intersects_xy(zone.buffer(290),*(tiles*CELL+64).T)]
    for group in np.array_split(tiles,10):
        p = np.array([[x,z] for x in range(0,128,16) for z in range(0,128,16)])
        corner = (group[:,None,:]*128+p).reshape(-1,2)
        v = (corner[:,None,:]+[[0,0],[16,0],[16,16],[0,16]]).reshape(-1,2)
        quads(coords(v,elevation(v)-.10).reshape(-1,4,3),0)


def atlas(zone,lines,widths,flags,rivers,greens):
    canvas = Image.new('RGB',(4096,4096),'#293f43')
    draw = ImageDraw.Draw(canvas)
    def pixels(p):
        return [(int((x+HALF)/4),int((z+HALF)/4)) for x,z in p]
    draw.polygon(pixels(zone.exterior.coords),fill='#405458')
    for ring,wet in greens:
        draw.polygon(pixels(ring),fill='#4683a0' if wet else '#47765e')
    for river,w in rivers:
        draw.line(pixels(river.coords),fill='#76bfd7',width=max(2,int(w/4)))
    for j in np.argsort(widths):
        if not flags[j,0]:
            draw.line(pixels(lines[j].coords),fill='#e7c893' if flags[j,2] else '#859999',width=max(1,int(widths[j]/3)))
    canvas.save(OUT/'streets.png',compress_level=2)


def export(zone,full,features,marks,count,places):
    # Independent Deflate pages, grouped into shards well below GitHub's file size limit.
    index = {}
    shard = 0
    def start(i):
        return (OUT/f'kmc{i}.bin').open('wb')
    stream = start(shard)
    for x,z in sorted(chunks.keys()|meta.keys()):
        if stream.tell()>28_000_000:
            stream.close()
            shard+=1
            stream = start(shard)
        parts = chunks.get((x,z))
        # Contiguous attribute arrays can be submitted without iterating over vertices in GDScript.
        verts = np.concatenate(parts).reshape(-1,7) if parts else np.empty((0,7),np.float32)
        inside = verts[verts[:,5]==4,:3]
        data = json.dumps(meta[x,z],separators=(',',':')).encode()
        raw = struct.pack('<III',len(verts),len(inside),len(data))
        for a in [verts[:,:3],verts[:,3:5],verts[:,5:],inside]:
            raw += a.astype('<f4',copy=False).tobytes()
        raw += data
        blob = zlib.compress(raw,2)
        index[f"{x},{z}"] = [shard,stream.tell(),len(blob),len(raw)]
        stream.write(blob)
    stream.close()
    for old in OUT.glob('kmc*.bin'):
        if int(old.stem[3:])>shard:
            old.unlink()
    doc = dict(cells=index,stations=marks,places=places,landmarks=SITES,
               boundary=list(zone.simplify(2).exterior.coords),buildings=count,ways=len(features),
               area=zone.area,citywide=full)
    (OUT/'city.json').write_text(json.dumps(doc,separators=(',',':'),ensure_ascii=False))
    print('Exported',len(index),'cells',len(marks),'parking areas',shard+1,'shards',flush=True)


def build(full):
    import streets
    import sys
    global dem,chunks,meta
    dem = terrain()
    chunks = defaultdict(list)
    meta = defaultdict(lambda:defaultdict(list))
    zone = g.from_geojson((RAW/'boundary.json').read_text())
    if not full:
        zone = zone.intersection(g.box(1010,730,3260,2120))
    places = {n:p for n,p in PLACES.items() if zone.contains(g.Point(p))}
    lights = []
    for row in (RAW/'points.ndjson').read_text().splitlines():
        tags,p = json.loads(row)
        if tags.get('highway')=='traffic_signals':
            lights.append(p)
        name = tags.get('name:en',tags.get('name',''))
        if name and name.isascii() and tags.get('place') and zone.contains(g.Point(p)):
            places.setdefault(name,p)
    data = read_features(zone)
    homes,heights,types,lines,widths,flags,greens,rivers = data
    print('Read',len(homes),len(lines),flush=True)
    ground_mesh(zone)
    atlas(zone,lines,widths,flags,rivers,greens)
    protected,markers = streets.assemble(sys.modules[__name__],lines,widths,flags,greens,rivers,zone,lights)
    protected.extend(g.Point(x,z).buffer(r) for x,z,r in SITES.values())
    count = buildings(homes,heights,types,np.array(protected))
    export(zone,full,lines,markers,count,places)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output",type=Path,default=OUT)
    parser.add_argument('--city',action='store_true',help='Build the whole municipality instead of the test corridor')
    args = parser.parse_args()
    OUT = args.output
    OUT.mkdir(exist_ok=True,parents=True)
    build(args.city)
