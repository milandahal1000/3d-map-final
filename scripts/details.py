"""Bake near shop locations, hill vegetation and a ground shadow map.

Reads the generated surfaces only. Packed walls and roads supply the same
geometry on export and in physics. OSM-derived overlays retain ODbL terms.
"""
from collections import defaultdict
from pathlib import Path
import json
import struct
import zlib
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import shapely as g
from scipy.spatial import cKDTree

out = Path("godot/map")
doc = json.loads((out/"city.json").read_text())
shards = {}
shadow = Image.new('L',(4096,4096))
draw = ImageDraw.Draw(shadow)
cells = {}
points = []
lanes = []
poles = []
forests = []
rng = np.random.default_rng(4517)
for key,(file,offset,length,raw) in doc["cells"].items():
    if file not in shards:
        shards[file] = (out/f'kmc{file}.bin').open('rb')
    f = shards[file]
    f.seek(offset)
    data = zlib.decompress(f.read(length))
    n,m,l = struct.unpack_from('<III',data)
    meta = json.loads(data[-l:])
    lanes.extend(meta.get("lanes",[]))
    for x,z,yaw,side in meta.get("lamps",[]):
        if abs(int(x*17+z*3))%3==0:
            poles.append((x,z,yaw))
    if not n:
        continue
    kinds = np.frombuffer(data,dtype='<f4',count=n*2,offset=12+n*20).reshape(-1,3,2)[:,0,0]
    pos = np.frombuffer(data,dtype='<f4',count=n*3,offset=12).reshape(-1,3,3)
    # Project exterior wall faces toward the north-west for the daytime sun.
    wall = pos[(kinds==4)&(pos[:,0,1]==pos[:,1,1])]
    if len(wall):
        c = wall[:,:2,:][:,:,[0,2]]
        h = wall[:,2,1]-wall[:,0,1]
        v = c[:,1]-c[:,0]
        w = np.linalg.norm(v,axis=1)
        good = (w>2.25)&(h>1.8)
        coord = (c[good]+[3200,5200])/2.5
        cast = coord+h[good,None,None]*np.array([.58,-.46])/2.5
        for poly in np.concatenate([coord,cast[:,::-1]],axis=1).astype(int).reshape(-1,8).tolist():
            draw.polygon(poly,fill=143)
        points.append(wall[(w>4.3)&(w<31.)&(h>4.8)])
    parks = pos[kinds==6]
    if len(parks):
        forests.extend(parks.mean(axis=1)[:,[0,2]].tolist())
for f in shards.values():
    f.close()
print('Extracted facades',flush=True)
# A separate soft contact band keeps shading available with dynamic shadows off.
shadow.filter(ImageFilter.GaussianBlur(.53)).save(out/'shade.png',compress_level=2)

def add(point,kind,item):
    k = '%d,%d'%(math.floor(point[0]/128),math.floor(point[1]/128))
    if k in doc["cells"]:
        if k not in cells:
            cells[k] = defaultdict(list)
        cells[k][kind].append([round(float(v),3) for v in item])


poles_arr = np.asarray(poles)[:,:2]
pole_index = cKDTree(poles_arr)
for x,z,yaw in poles:
    a = np.array([x,z])
    axis = np.array([math.sin(yaw),math.cos(yaw)])
    for side in [-1,1]:
        candidates = []
        for j in pole_index.query_ball_point(a,78):
            diff = poles_arr[j]-a
            d = np.linalg.norm(diff)
            if d>8 and diff.dot(axis)*side>d*.96:
                candidates.append((d,j))
        if candidates:
            d,j = min(candidates)
            if x<poles[j][0]:
                add(a,"wire",[x,z,*poles[j][:2]])

walls = np.concatenate(points)
v = walls[:,1]-walls[:,0]
direction = v[:,[2,0]]*[1,-1]
direction /= np.linalg.norm(direction,axis=1)[:,None]
mid = walls[:,:2,:].mean(axis=1)[:,[0,2]]
roads = np.array(lanes)
line = g.linestrings(roads[:,:4].reshape(-1,2,2))
tree = g.STRtree(line)
indices = tree.nearest(g.points(mid))
facing = (roads[indices,:2]+roads[indices,2:4])*.5-mid
# Exterior rings from GEOS buffer are clockwise in projected X/Z space.
dist = g.distance(line[indices],g.points(mid))
visible = (np.sum(facing*direction,axis=1)<0)&(dist<10.8)&(dist>roads[indices,4]*.5+.94)
for i in np.where(visible)[0]:
    x,z = mid[i]
    if (i%4==0 or roads[indices[i],6] or (abs(x-2852)<95 and abs(z-1799)<95)):
        add(mid[i],"shops",[x,z,math.atan2(-direction[i,0],-direction[i,1]),i%3])

# Place trees on mapped green areas, and around the hilltop, clear of streets.
field = rng.uniform(-152,152,(2400,2))
field = field[(np.linalg.norm(field,axis=1)>26)&(np.linalg.norm(field,axis=1)<151)]
wood = np.concatenate((field+[-1579,-1244],np.array(forests).reshape(-1,2)))
neighbors = tree.nearest(g.points(wood))
clear = (g.distance(line[neighbors],g.points(wood))>roads[neighbors,4]*.5+2.1)
# Keep the dense hilltop grove clear of roofs.
roof = []
for key,(file,offset,length,raw) in doc["cells"].items():
    x,z = map(int,key.split(','))
    if not (-16<=x<=-10 and -14<=z<=-7):
        continue
    with (out/f'kmc{file}.bin').open('rb') as f:
        f.seek(offset)
        data = zlib.decompress(f.read(length))
    n,m,l = struct.unpack_from('<III',data)
    kinds = np.frombuffer(data,dtype='<f4',count=n*2,offset=12+n*20).reshape(-1,3,2)[:,0,0]
    pos = np.frombuffer(data,dtype='<f4',count=n*3,offset=12).reshape(-1,3,3)
    roof.extend(pos[kinds==5][:,:,[0,2]])
if roof:
    buildings = g.STRtree(g.polygons(np.array(roof)))
    i,j = buildings.query(g.points(wood),predicate='dwithin',distance=1.8)
    clear[i] = False
for p in wood[clear]:
    add(p,"trees",[*p,rng.uniform(.62,1.45)])
with (out/'features.bin').open('wb') as f:
    directory = {}
    for key,rows in cells.items():
        b = json.dumps(rows,separators=(',',':')).encode()
        directory[key] = [f.tell(),len(b)]
        f.write(b)
(out/'features.json').write_text(json.dumps(directory,separators=(',',':')))
print('Extras',[(k,sum(len(v.get(k,[])) for v in cells.values())) for k in ['shops','wire','trees']])
