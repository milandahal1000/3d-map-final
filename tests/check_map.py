"""Validate every packed city cell and its use of street space."""
import json
from pathlib import Path
import struct
import zlib

import numpy as np
import shapely as g

root = Path(__file__).resolve().parents[1] / 'godot/map'
doc = json.loads((root/'city.json').read_text())
assert doc['citywide'] and 45e6 < doc['area'] < 55e6
assert doc['buildings'] > 100000
assert len(doc['stations']) >= 80
assert g.Polygon(doc['boundary']).is_valid
height = np.fromfile(root/'height.bin','<f4').reshape(1024,1024)
assert np.isfinite(height).all()
streams = {}
spans = []
walks = []
lanes = []
walls = []
for key, (shard, offset, length, expected) in doc['cells'].items():
    if shard not in streams:
        streams[shard] = (root/f'kmc{shard}.bin').open('rb')
    fp = streams[shard]
    assert fp.tell() == offset
    raw = zlib.decompress(fp.read(length))
    assert len(raw) == expected
    n, m, meta_len = struct.unpack_from('<III',raw)
    assert n % 3 == 0 and m % 3 == 0
    assert n*28 + m*12 + 12 + meta_len == len(raw)
    assert np.isfinite(np.frombuffer(raw,dtype='<f4',count=n*7+m*3,offset=12)).all()
    meta = json.loads(raw[-meta_len:])
    spans.extend(meta.get('spans',[]))
    walks.extend(meta.get('walk',[]))
    lanes.extend(meta.get('lanes',[]))
    if m:
        w = np.frombuffer(raw,dtype='<f4',count=3*m,offset=12+28*n).reshape(-1,3,3)
        # Each wall's lower triangle includes the two distinct base corners.
        w = w[w[:,0,1]==w[:,1,1],:2,:]
        walls.append(w[:,:,[0,2]].copy())
for fp in streams.values():
    assert fp.read()==b''
    fp.close()

lanes = np.array(lanes)
paths = np.array(walks).reshape(-1,2,2)
print('Cells',len(doc['cells']),'walls',sum(map(len,walls)),'lanes',len(lanes),
      'paths',len(paths),'spans',len(spans),'signal approaches',int(lanes[:,-1].sum()),flush=True)
assert len(spans)>0 and lanes[:,-1].sum()>0 and len(paths)>5000
assert all(len(s)==4 and np.isfinite(s).all() for s in spans)
# Buffer the actual rendered centerline by the minimum road reserve.
road = g.linestrings(lanes[:,:4].reshape(-1,2,2))
kerb = g.buffer(road,lanes[:,4]/2+.42,quad_segs=3)
foot = g.buffer(g.linestrings(paths),.82,quad_segs=3)
trees = g.STRtree(np.concatenate((kerb,foot)))
road_hit = path_hit = 0
for group in np.array_split(np.concatenate(walls),40):
    ii,jj = trees.query(g.linestrings(group),predicate="intersects")
    road_hit += int((jj<len(kerb)).sum())
    path_hit += int((jj>=len(kerb)).sum())
print("Road and pavement conflicts",road_hit,path_hit)
assert road_hit==0 and path_hit==0
print('Map checks passed')
