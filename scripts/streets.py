"""Derive local driving edges, signal stops, sidewalks and street fixtures."""
import math
from collections import defaultdict
import numpy as np
import shapely as g


def assemble(b,lines,widths,flags,greens,rivers,zone,lights):
    walk,one,major,sky = flags.T
    paved = (widths>=5.5)&~walk
    pad = widths/2 + paved*1.55
    exclusion = list(g.buffer(lines,pad+.77,quad_segs=4))
    # Mapped footbridges across streets have a raised deck and two stair flights.
    surface = ~sky
    roads = g.buffer(lines[~walk],widths[~walk]/2+.14,quad_segs=3)
    tree = g.STRtree(roads)
    for deck in g.get_parts(g.line_merge(g.MultiLineString(lines[sky].tolist()))):
        if deck.length<5 or not len(tree.query(deck,predicate='intersects')):
            continue
        v = np.array(deck.coords,copy=True)
        a,c = v[0],v[-1]
        delta = c-a
        if np.linalg.norm(delta)<5:
            continue
        u = delta/np.linalg.norm(delta)
        for end,sign in ((a,-1),(c,1)):
            for _ in range(25):
                if not len(tree.query(g.Point(end).buffer(1.45),predicate='intersects')):
                    break
                end += sign*u
        stairs = []
        for end,sign in ((a,-1),(c,1)):
            choices = [g.LineString([end,end+t*11.5]) for t in (u*sign,u[::-1]*[1,-1],u[::-1]*[-1,1])]
            best = min(choices,key=lambda s:len(tree.query(s.buffer(.98),predicate='intersects')))
            stairs.append(list(best.coords[-1]))
            exclusion.append(best.buffer(1.65))
        b.metadata((a+c)/2,'spans',[a.tolist(),c.tolist(),*stairs])
    driving = lines[surface]
    a,c,i = b.segments(driving,7.)
    k = np.where(surface)[0][i]
    wide = paved[k]
    b.strips(a[wide],c[wide],widths[k[wide]]+3.1,.015,2)
    # Major streets are the upper asphalt layer at minor intersections.
    for test,y in [(walk[k],.025),(~major[k]&~walk[k],.055),(major[k],.084)]:
        idx = k[test]
        seed = widths[idx]*np.where(one[idx],-1,1)
        b.strips(a[test],c[test],widths[idx],y,2 if y==.025 else 1,seed[:,None],.23)
    water = []
    for path,width in rivers:
        water.append(path.buffer(min(width,35)*.5))
    if water:
        exclusion.extend(water)
        a,c,i = b.segments(np.array([p for p,w in rivers]))
        b.strips(a,c,np.array([min(w,35) for p,w in rivers])[i],-.014,3)
    for ring,wet in greens:
        shape = g.Polygon(ring).buffer(0)
        if shape.is_empty or shape.area>9e5:
            continue
        tris = g.get_parts(g.constrained_delaunay_triangles(shape))
        p = g.get_coordinates(tris).reshape(-1,4,2)[:,:3].reshape(-1,2)
        if len(p):
            b.triangles(b.coords(p,b.elevation(p)-.064).reshape(-1,3,3),3 if wet else 6)
    # Sidewalk lines are cut out of every road crossing so walkers never
    # advance through a carriageway or across a median.
    paths = list(lines[walk&surface])
    for sign in [-1,1]:
        offsets = g.offset_curve(lines[paved],sign*(widths[paved]/2+.81),quad_segs=2)
        paths.extend(g.get_parts(offsets))
    paths = np.array(paths)
    i,j = tree.query(paths,predicate="intersects")
    while len(i):
        first = np.r_[True,i[1:]!=i[:-1]]
        paths[i[first]] = g.difference(paths[i[first]],roads[j[first]])
        i,j = i[~first],j[~first]
    clean = g.get_parts(paths)
    clean = clean[(g.length(clean)>5.)&(g.get_type_id(clean)==1)]
    a,c,i = b.segments(clean,30.)
    for start,end in zip(a,c):
        if np.linalg.norm(start-end)>4.2:
            b.metadata((start+end)/2,"walk",[*start,*end])

    # Lane links use unshifted junction endpoints. Vehicles steer between
    # linked offsets rather than jumping laterally across an intersection.
    a,c,i = b.segments(lines,38.)
    groups = defaultdict(set)
    incoming = []
    stations = []
    lamps = []
    for k,(p,q) in enumerate(zip(a,c)):
        j = i[k]
        if walk[j] or widths[j]<3.4:
            continue
        d = q-p
        length = np.linalg.norm(d)
        u = d/length
        left = u[::-1]*[1,-1]
        if major[j]:
            groups[tuple(p)].add(tuple(q))
            groups[tuple(q)].add(tuple(p))
        for start,end in ([(p,q)] if one[j] else [(p,q),(q,p)]):
            incoming.append((start,end,widths[j],bool(one[j]),bool(major[j])))
        if paved[j] and length>16:
            side = 1 if one[j] or k%2 else -1
            foot = (p+q)*.5+left*side*(widths[j]/2+1.22)
            if not len(tree.query(g.Point(foot),predicate='intersects')):
                yaw = math.atan2(-u[0],-u[1])
                lamps.append([*foot,yaw,side])
                if length>23 and major[j] and zone.contains(g.Point(foot)):
                    stations.append((foot,u,yaw,left*side))
    hubs = [g.Point(p) for p,s in groups.items() if len(s)>2]
    hubs += [g.Point(p) for p in lights]
    hubs += [g.Point(2981,1813),g.Point(1353,1068)]
    signal_tree = g.STRtree(hubs)
    for start,end,width,single,main in incoming:
        dot = end-start
        stop = main and len(signal_tree.query(g.Point(end),predicate="dwithin",distance=6))>0
        b.metadata((start+end)*.5,'lanes',[*start,*end,round(width,2),int(single),int(main),int(stop)])
    print("Driving edges",len(incoming),"paths",len(clean),flush=True)
    # Park the fleet off the travel lane. Reserve the bays before cutting buildings.
    markers = []
    start = np.array([2853.,1797.05])
    fwd = np.array([-0.967,-0.255])
    stations.insert(0,(start,fwd,math.atan2(-fwd[0],-fwd[1]),np.array([-.255,.967])))
    for foot,u,yaw,lateral in stations:
        if any((foot[0]-x)**2+(foot[1]-z)**2<540**2 for x,z,_ in markers):
            continue
        pos = foot+lateral*2.4
        line = g.LineString([pos-u*8,pos+u*8])
        if len(tree.query(line.buffer(1.78),predicate='intersects')):
            continue
        if not markers and np.linalg.norm(pos-start)>5:
            raise RuntimeError("Unsafe start")
        markers.append([*pos,yaw])
        exclusion.append(line.buffer(2.05))
        b.strips((pos-u*8)[None,:],(pos+u*8)[None,:],3.2,.055,7)
    for x,z,yaw,side in lamps:
        if not any((x-p)**2+(z-q)**2<11**2 for p,q,_ in markers):
            b.metadata((x,z),'lamps',[x,z,yaw,side])
    return exclusion,markers
