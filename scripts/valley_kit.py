"""Original metre-scale street kit. Run blender -b -t 2 -P scripts/valley_kit.py.
Design coordinates use Godot axes, +Z towards the street. Each object is one
batch with vertex colours. Keep animated parts separate at their pivot.
"""
import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector, Matrix

OUT = Path(__file__).resolve().parents[1] / "godot/models/valley_kit.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
verts, faces, dyes = [], [], []
material = bpy.data.materials.new("Pigment")
material.use_nodes = True
nodes = material.node_tree.nodes
color = nodes.new("ShaderNodeVertexColor")
color.layer_name = "Col"
material.node_tree.links.new(color.outputs[0], nodes.get("Principled BSDF").inputs["Base Color"])
names = []


def part(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in verts], [], faces)
    mesh.update()
    assert not mesh.validate()
    attr = mesh.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    for i, dye in enumerate(dyes):
        attr.data[i].color_srgb = (*[c / 255 for c in bytes.fromhex(dye)], 1)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    names.append(name)
    verts.clear()
    faces.clear()
    dyes.clear()


def solid(points, polys, dye):
    start = len(verts)
    verts.extend(points)
    dyes.extend([dye] * len(points))
    faces.extend(tuple(i + start for i in poly) for poly in polys)


def box(x, y, z, w, h, d, dye, rot=0, axis="X"):
    mat = Matrix.Rotation(rot, 3, axis)
    points = [Vector((x, y, z)) + mat @ Vector((a * w/2, b * h/2, c * d/2))
              for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    solid(points, [(0, 1, 3, 2), (4, 6, 7, 5), (2, 3, 7, 6),
                   (0, 4, 5, 1), (0, 2, 6, 4), (1, 5, 7, 3)], dye)


def lathe(a, b, profile, dye, n=12, oval=1):
    v = Vector(b) - Vector(a)
    mat = Vector((0, 1, 0)).rotation_difference(v).to_matrix()
    points, polys = [], []
    for j, (h, r) in enumerate(profile):
        for i in range(n):
            t = math.tau * i / n
            points.append(Vector(a) + v*h + mat @ Vector((r*math.cos(t), 0, r*oval*math.sin(t))))
            if j:
                k = j*n+i
                m = j*n+(i+1) % n
                polys.append((k-n, m-n, m, k))
    polys.extend([tuple(range(n)), tuple(range(len(points)-n, len(points)))])
    solid(points, polys, dye)


def rod(a, b, r, dye, n=8):
    lathe(a, b, [(0, r), (1, r)], dye, n)


def roundel(x, y, z, w, h, d, dye, n=10):
    lathe((x, y-h, z), (x, y+h, z), [(0, .2*w), (.15, .72*w), (.4, w),
          (.66, .97*w), (.88, .65*w), (1, .2*w)], dye, n, d/w)


dark, red, gold, white = "432519", "b53122", "edaf43", "ffebc7"
teak, timber, bronze, iron = "945031", "602f21", "ac6930", "242934"
blue, green, yellow = "1e647e", "368d71", "ffbf37"
# Projecting three-bay carved sanjhya. Deep reveals and stepped cornices.
box(0, 0, .05, 2.28, 1.42, .12, dark)
for k in (-1, 0, 1):
    x = k*.72
    box(x, 0, .13, .66, 1.18, .08, "211714")
    for i in range(-3, 4):
        box(x+i*.08, 0, .19, .022, 1.17, .033, teak)
    for i in range(-6, 7):
        box(x, i*.086, .19, .64, .024, .029, timber if i % 3 else teak)
    for side in (-1, 1):
        box(x+side*.334, 0, .207, .09, 1.45, .135, timber)
        for y in (-.525, .525):
            box(x+side*.334, y, .235, .135, .095, .175, teak)
    box(x, .34, .24, .64, .058, .06, teak)
    box(x, .46, .27, .135, .135, .042, bronze, .785, "Z")
    box(x, -.84, .185, .11, .29, .31, dark, -.46)
for sign in (-1, 1):
    for i, dye in enumerate([teak, dark, bronze, timber]):
        box(0, sign*(.607+i*.061), .155, 2.28+i*.10, .063, .33+i*.055, dye)
part("Sanjhya")

# Woven awnings with alternating scallops, angled supports and garlands.
for name, dye in [("Masala", red), ("Indigo", blue), ("Jade", green)]:
    for i in range(13):
        x = (i-6)*.2
        tone = dye if i % 3 else white
        box(x, 2.57, .54, .201, .048, 1.18, tone, .28)
        box(x, 2.32, 1.095, .2, .18+(i % 2)*.04, .036, tone)
        box(x, 2.246, 1.118, .195, .022, .01, yellow)
    for side in (-1, 1):
        rod((side*1.21, 1.98, .04), (side*1.21, 2.395, 1.08), .024, iron)
        for i in range(9):
            roundel(side*1.14, 2.18-i*.095, .38, .073, .061, .066, yellow if i % 3 else "e16d18", 6)
    part(name)
for i, crop in enumerate([red, green, "e58424"]):
    x = (i-1)*.49
    for y in [.1, .25, .40]:
        box(x, y, .23, .45, .128, .428, teak if i != 1 else bronze)
    for j in range(4):
        for k in range(3):
            roundel(x+(j-1.5)*.1, .48+.025*(j % 2), .1+k*.12, .063, .064, .058, crop, 6)
part("Produce")

# Gilded hanging ghanta and carved shelter.
for s in [-1, 1]:
    box(s*.83, 1.31, 0, .216, 2.62, .27, timber)
    box(s*.83, .18, 0, .42, .36, .49, "998575")
    for y in [.5, 2.1, 2.26]:
        box(s*.83, y, 0, .28, .075, .32, gold)
    box(s*.63, 2.29, 0, .14, .75, .16, teak, -.71*s, "Z")
    box(0, 2.91, .29*s, 2.59, .135, .80, red, .47*s)
    box(0, 2.73, .625*s, 2.69, .075, .094, gold)
box(0, 3.12, 0, 2.56, .12, .15, bronze)
box(0, 2.58, 0, 2.27, .23, .38, dark)
rod((0, 2.55, 0), (0, 1.96, 0), .04, bronze)
lathe((0, 1, 0), (0, 2.11, 0), [(0,.51), (.05,.52), (.10,.435), (.23,.37), (.72,.29),
    (.82,.24), (.87,.115), (.91,.176), (1,.055)], bronze, 24)
for h, r in [(1.07,.49), (1.32,.37), (1.69,.33)]:
    rod((0,h,0), (0,h+.04,0), r, gold, 24)
roundel(0,.92,0,.098,.16,.098,gold)
part("Ghanta")
for i in range(21):
    x = (i-10)*.39
    y = .036*x*x
    dye = [blue, white, red, green, yellow][i % 5]
    box(x, y-.2, 0, .35, .43, .016, dye, x*.07, "Z")
    box(x, y-.21, .011, .11, .096, .012, bronze, .785, "Z")
    rod((x-.2, .036*(x-.2)**2, 0), (x+.2, .036*(x+.2)**2, 0), .009, dark, 5)
part("Flags")

# A stone votive chaitya with recessed niches and thirteen bronze rings.
for y, w, h, c in [(.11,1.68,.22,"88756c"),(.29,1.46,.14,"9d8775"),(.52,1.18,.32,white),
                    (.75,1.32,.14,"ad9276"),(1.4,.54,.27,gold)]:
    box(0,y,0,w,h,w,c)
lathe((0,.81,0),(0,1.39,0),[(0,.63),(.3,.602),(.6,.51),(.81,.4),(1,.20)],"f1e3ca",20)
for i in range(13):
    rod((0,1.54+i*.062,0),(0,1.60+i*.062,0),.281-.016*i, gold if i%2 else bronze,16)
roundel(0,2.44,0,.12,.14,.12,gold)
for s in [-1, 1]:
    box(0,.51,.599*s,.29,.32,.028,dark)
    box(.599*s,.51,0,.028,.32,.29,dark)
part("Chaitya")

# Solar arrays and air conditioning for the contemporary streets.
for x in (-.93, .93):
    for z in (-.5, .5):
        box(x, .36-z*.33, z, .047, .72-z*.66, .047, iron)
box(0,.72,0,2.22,.088,1.36,"a8aaa8",.31)
for i in range(8):
    for j in range(5):
        z = (j-2)*.243
        box((i-3.5)*.27,.772-.32*z,z,.26,.022,.239,"244168" if (i+j)%3 else "305280",.31)
part("Solar")
box(0,0,.202,.88,.52,.39,"d1cdba")
rod((-.13,0,.402),(-.13,0,.416),.21,iron,18)
for j in range(-4,5):
    box(-.13,j*.04,.425,.405,.018,.016,"a59d91")
box(.28,.12,.413,.18,.08,.032,blue)
part("Cooler")

# Articulated street dog. The front of the dog is -Z.
tan, fur = "b66532", "dc9b54"
roundel(0,.45,.015,.138,.166,.335,tan)
roundel(0,.48,-.19,.14,.183,.168,fur)
roundel(0,.627,-.287,.142,.145,.14,fur)
roundel(0,.58,-.41,.087,.077,.111,white)
roundel(0,.605,-.492,.059,.044,.045,iron)
for s in [-1,1]:
    roundel(.066*s,.665,-.396,.019,.021,.02,"211817")
    lathe((.10*s,.68,-.25),(.145*s,.84,-.245),[(0,.068),(1,.009)],timber,6)
rod((0,.525,-.21),(0,.563,-.235),.137,"bf2933",12)
part("Hound")
for i in range(2):
    rod((0,0,0),(0,-.193,i*.058),.057,tan)
    rod((0,-.18,i*.058),(0,-.374,0),.037,fur)
    roundel(0,-.374,-.018,.047,.04,.066,white)
    part(["Foreleg","Hindleg"][i])
rod((0,0,0),(0,.15,.147),.035,tan)
rod((0,.15,.147),(0,.234,.074),.029,white)
part("Tail")
roundel(0,.142,0,.074,.085,.149,"737b89")
roundel(0,.235,-.088,.055,.065,.057,"334c51")
rod((0,.23,-.116),(0,.217,-.169),.015,bronze,5)
for s in [-1,1]:
    rod((s*.026,.014,.008),(s*.026,.1,0),.009,"c84336",5)
    roundel(.042*s,.249,-.115,.008,.008,.008,red,6)
box(0,.164,.131,.112,.023,.153,"424956",-.2)
part("Pigeon")
roundel(.10,0,.031,.137,.022,.085,"5e6672",8)
for i in range(4):
    box(.19-i*.032,0,.113,.037,.019,.123,"343842",-.24,"Y")
part("Wing")

# Classic twin clocks. The speedometer needle pivots around the larger dial.
chrome, rubber, leather = "c6cfd0", "171c20", "472c20"
for s in (-1,1):
    rod((0,-.056,0),(s*.193,-.007,.031),.014,chrome,16)
    rod((s*.19,-.007,.031),(s*.317,.011,.067),.018,rubber)
    rod((s*.207,.004,.021),(s*.31,.053,-.011),.008,chrome)
    roundel(s*.254,.016,.07,.053,.048,.06,leather)
    rod((s*.264,.006,.068),(s*.361,-.137,.245),.056,"795039",12)
    for i in range(4):
        roundel(s*(.224+i*.02),.026,.042,.014,.024,.025,"362722")
    for i in range(2):
        rod((s*.193,.016+i*.015,.035),(s*.23,.023+i*.015,.046),.009,iron)
    rod((s*.18,.002,0),(s*.228,.13,-.064),.005,chrome)
    roundel(s*.235,.135,-.064,.048,.034,.012,iron)
    roundel(s*.235,.135,-.059,.044,.031,.011,"9ba6ac")
for x, r in [(0,.064),(-.101,.034),(.101,.034)]:
    lathe((x,0,-.067),(x,0,.005),[(0,r*.85),(.77,r),(.99,r),(1,r*.91)],chrome,32)
    rod((x,0,.005),(x,0,.007),r*.91,rubber,36)
    for j in range(41):
        a = -2.28+j*.114
        box(x+math.sin(a)*r*.756,math.cos(a)*r*.756,.008,.0016,r*(.17 if j%5==0 else .073),
            .001,yellow if j > 32 else white,-a,"Z")
    if x:
        box(x,.007,.009,.002,.027,.001,red,-.53,"Z")
    rod((x,0,.009),(x,0,.013),.005,chrome)
roundel(0,-.148,.09,.137,.108,.176,"97251f",24)
box(0,-.072,.135,.027,.068,.151,"e1af58",.35)
part("Cockpit")
box(0,.017,0,.0038,.055,.002,"ff4e25")
part("Needle")

# A carved portal for a 2.5 m storey. The local origin sits on the plinth,
# with the back of the timber frame against the street-facing brickwork.
box(0, .947, .06, 1.71, 1.91, .16, "281816")
for side in (-1, 1):
    x = side * .306
    box(x, .872, .154, .58, 1.68, .05, "6e3322")
    for y in (.44, 1.28):
        box(x, y, .186, .465, .67, .028, dark)
        box(x, y, .21, .378, .557, .037, "843a24")
        box(x, y, .25, .205, .205, .055, bronze, math.pi/4, "Z")
        rod((x, y, .263), (x, y, .31), .078, gold, 8)
    for y in (.072, .846, 1.681):
        box(x, y, .213, .593, .057, .034, bronze)
        for i in (-1, 0, 1):
            rod((x+.183*i, y, .223), (x+.183*i, y, .249), .017, gold, 6)
    for i, dye in enumerate([bronze, dark, gold, timber]):
        box(side*(.632+.075*i), .896, .185, .078, 1.82, .14-i*.021, dye)
    for y in (.12, 1.67):
        box(side*.747, y, .198, .317, .14, .16, gold)
        box(side*.747, y, .289, .21, .057, .03, red)
    for i in range(9):
        box(side*.75, .326+.145*i, .267, .087, .087, .056, gold, math.pi/4, "Z")
box(0, .875, .20, .043, 1.75, .106, bronze)
for i, dye in enumerate([dark, gold, red, bronze]):
    box(0, 1.797+i*.071, .171, 1.89+.072*i, .078, .27+i*.047, dye)
# Flower swags and a pair of tiered brass oil stands.
for i in range(-14, 15):
    x = i * .064
    y = 1.925 - .3*abs(math.sin(math.pi*i/14))
    roundel(x, y, .427, .049, .047, .046, "f27612" if i % 4 else yellow, 5)
for side in (-1, 1):
    x = side*1.086
    lathe((x, 0, .133), (x, .885, .133),
          [(0,.138),(.08,.146),(.19,.067),(.74,.024),(.78,.132),(.82,.145),
           (.94,.029),(1,.014)], bronze)
    rod((x,.705,.133), (x,.737,.133), .151, gold)
part("Portal")

# A 4.7 m eave section. Each bracket runs from the masonry out to the soffit.
for y, w, h, z, dye in [(-.042,.135,.1,.917,bronze),(-.12,.166,.056,.94,gold),
                        (-.174,.093,.063,.898,dark),(-.198,.12,.034,.892,bronze)]:
    box(0, y, z, 4.7, h, w, dye)
for i in (-3, -1, 1, 3):
    x = .368*i
    a, b = (x,-.967,.005), (x,-.166,.784)
    lathe(a, b, [(0,.076),(.15,.113),(.22,.079),(.71,.044),(.83,.118),(1,.09)], timber, 6)
    for t in (.18, .74):
        c = Vector(a).lerp(Vector(b), t)
        rod(c, c+Vector((0,.044,.043)), .127, bronze, 6)
    box(x,-.841,.055,.224,.286,.149,teak)
    box(x,-.298,.647,.232,.193,.242,dark)
for j in range(-5, 6):
    x = j*.413
    rod((x,-.201,.897), (x,-.303,.897), .012, bronze, 5)
    lathe((x,-.397,.897), (x,-.281,.897), [(0,.075),(.18,.063),(.76,.043),(1,.022)], gold, 7)
    box(x,-.424,.897,.044,.075,.016,bronze,math.pi/4,"Z")
part("Tundal")

# Stepped gilt cap, lotus mouldings and a tapering spire.
lathe((0,0,0), (0,1.58,0), [(0,.276),(.095,.305),(.15,.167),(.218,.072),
      (.312,.249),(.39,.268),(.51,.121),(.58,.207),(.63,.132),(.74,.166),
      (.80,.067),(.88,.084),(1,.011)], bronze, 16)
for h, radius in [(.129,.316),(.279,.166),(.64,.27),(.91,.218),(1.15,.176),(1.371,.088)]:
    rod((0,h,0), (0,h+.067,0), radius, gold, 16)
for i in range(12):
    angle = math.tau*i/12
    roundel(.237*math.sin(angle),.504,.237*math.cos(angle),.072,.135,.072,gold,6)
part("Gajura")

# Tapered concrete utility pole. The insulator grooves and the two lower
# cable straps are attachment points for the spans in neighborhood.gd.
lathe((0,-.24,0), (0,7.68,0), [(0,.145),(.22,.12),(1,.079)], "958e80", 10)
for y, r, h, dye in [(.05,.161,.32,"655d52"),(.51,.145,.56,"d4cbbc"),
                       (.96,.141,.34,"973f30"),(1.48,.133,.7,"e3dbbf"),
                       (5.96,.109,.12,iron),(6.34,.107,.095,iron),(7.25,.102,.16,iron)]:
    rod((0,y-h/2,0), (0,y+h/2,0), r, dye, 10)
box(0,7.25,0,1.72,.092,.115,"55565a")
for side in [-1,1]:
    rod((0,6.82,0),(side*.56,7.24,0),.029,iron,5)
for x in [-.7, 0., .7]:
    lathe((x,7.28,0),(x,7.62,0),[(0,.036),(.3,.05),(.42,.091),(.58,.048),
          (.7,.089),(.8,.052),(.93,.047),(1,.063)],"49423c",8)
# Junction box, descending conduit and a coil of spare cable.
rod((.113,1.2,0),(.113,5.96,0),.022,"444142",6)
box(.17,3.59,0,.22,.48,.32,"66686b")
box(.287,3.59,0,.032,.43,.29,"89867b")
box(.306,3.65,0,.012,.127,.16,yellow)
for i in range(14):
    def coil(t):
        return (.14, 5.58+.31*math.cos(t), .31*math.sin(t))
    rod(coil(i*math.tau/14), coil((i+1)*math.tau/14), .038, "2c2824", 5)
part("PowerPole")

# Cyan is a mask for the powered glass in fixture.gdshader. The bent arm
# points down local +X, towards the mapped lane on either side of the street.
bulb = "00ffff"
for y in (4.62, 4.89):
    rod((0,y-.038,0), (0,y+.038,0), .142, iron, 10)
rod((.08,4.86,0), (.95,5.17,0), .044, "707979")
rod((.08,4.62,0), (.82,5.12,0), .022, iron)
rod((.94,5.17,0), (1.45,5.17,0), .044, "707979")
box(1.52,5.17,0,.68,.105,.285,"51555a")
box(1.52,5.103,0,.72,.05,.32,"39383d")
lathe((1.52,5.005,0),(1.52,5.082,0),[(0,.19),(.58,.29),(1,.314)],bulb,12,.42)
part("RoadLamp")

# Modular shop bays, pivot at the wall. Leave the sign face to Godot so
# it can use the bilingual atlas and follow the neighbourhood power supply.
def shopfront(name, dye):
    box(0,1.2,.033,3.34,2.52,.105,"201c1e")
    box(0,.068,.31,3.36,.24,.655,"897467")
    for x in [-1.58, -.51, 1.58]:
        box(x,1.24,.16,.115,2.26,.245,timber)
        box(x,.275,.18,.148,.19,.29,teak)
    # Recessed entry and a display case with a metal foot rail.
    box(-1.04,1.18,.097,.87,1.96,.064,"372929")
    box(-1.04,1.47,.132,.73,1.03,.03,"414039")
    box(-.73,1.03,.17,.036,.275,.046,bronze)
    box(.52,.51,.321,1.95,.68,.56,dye)
    for x in [-.1,.52,1.14]:
        box(x,.52,.61,.55,.5,.045,teak)
        box(x,.52,.64,.43,.39,.018,timber)
    box(.52,.87,.347,2.04,.079,.62,"ba905e")
    for h in [1.26,1.68,2.1]:
        box(.52,h,.21,2.,.043,.247,teak)
    # Tin sign frame, sloping fabric awning and a narrow stitched valance.
    box(0,2.733,.118,3.39,.755,.24,dye)
    box(0,3.13,.15,3.4,.07,.31,iron)
    for i in range(15):
        x = (i-7)*.224
        colour = white if i in [1, 2, 12, 13] else dye
        box(x,2.318,.607,.224,.039,1.048,colour,.147)
        box(x,2.158,1.111,.224,.158+.026*(i%2),.044,colour)
        box(x,2.098,1.136,.224,.018,.01,yellow)
    for side in [-1,1]:
        rod((side*1.6,1.92,.19),(side*1.6,2.21,1.103),.023,iron,5)
    box(.52,2.185,.83,1.88,.075,.125,"6e726e")
    rod((-.32,2.124,.83),(1.36,2.124,.83),.039,bulb)
    for x in [-.34,1.38]:
        box(x,2.15,.83,.088,.17,.134,"cac9bd")
    if name == "Chiya":
        # Stacked momo steamers, tea urn with tap and rows of glasses.
        for j in range(4):
            rod((1.14,.91+j*.122,.396),(1.14,1.026+j*.122,.396),.225,"b4b2a2",12)
        lathe((1.14,1.39,.396),(1.14,1.517,.396),
              [(0,.235),(.27,.223),(.72,.041),(1,.042)],"d1cfc4",12)
        lathe((.086,.91,.392),(.086,1.52,.392),
              [(0,.153),(.19,.121),(.34,.194),(.82,.165),(.9,.117),(1,.062)],bronze,12)
        rod((.086,1.084,.5),(.086,1.084,.633),.022,gold,6)
        for i in range(7):
            rod((-.305+i*.249,1.71,.212),(-.305+i*.249,1.93,.212),.073,"e0c68c",6)
    elif name == "Kirana":
        for i in range(8):
            for j in range(3):
                x = -.327+.239*i
                y = .912+.414*j
                box(x,y+.151,.214,.194,.288,.168,[green,red,yellow,blue][(i+j*3)%4])
                box(x,y+.151,.302,.126,.069,.014,white)
        for i, crop in enumerate([green, "e46e20", red]):
            x = -.13+i*.65
            box(x,.966,.482,.59,.131,.306,teak)
            for j in range(4):
                rod((x-.2+j*.13,1.02,.48),(x-.2+j*.13,1.13,.48),.065,crop,6)
    else:
        for i in range(10):
            x = -.346 + i*.193
            tone = [red,blue,yellow,green,"902c62"][i%5]
            box(x,1.676,.35,.147,.88,.088,tone)
            for j in [1.335,1.43,2.025]:
                box(x,j,.399,.15,.03,.014,white)
            box(x,1.717,.402,.102,.102,.018,gold,.785,"Z")
        for i in range(4):
            for j in range(3):
                box(-.19+i*.47,.948+.082*j,.44,.422,.076,.358,[white,green,red,blue][(i+j)%4])
    part(name)


for name, colour in [("Chiya","217476"), ("Kirana","b64526"), ("Dhaka","79305c")]:
    shopfront(name, colour)

# Folded, tapered leaves with a raised midrib. Leaves and blooms above the
# bases sway in Godot, so keep all stone and brick below the first blades.
def rosette(x, y, z, size, seed):
    for i in range(13):
        angle = seed + i*2.4
        radial = Vector((math.cos(angle), 0, math.sin(angle)))
        up = Vector((0,1,0))
        foot = Vector((x,y,z)) + radial*.037
        scale = size * (.87+.14*math.sin(i))
        span = up.cross(radial) * scale * .081
        out = radial * scale * (.255-.011*i)
        arch = up * scale * (.29+.025*i)
        base = foot + arch*.45 + out*.17
        crest = foot + arch + out*.66
        tip = foot + arch*(.64+.06*i) + out*1.36
        solid([foot,base-span,base+up*.046,base+span,crest-span*.81,
               crest+up*.043,crest+span*.81,tip],
              [(0,1,2),(0,2,3),(1,4,5,2),(2,5,6,3),(4,7,5),(5,7,6)],
              ["395225","65862f","477430","8eaa45","2c6239"][(i+seed)%5])


for i in range(7):
    rosette((i-3)*.285,-.046,.093*math.sin(i*2.),1.15+.39*math.sin(i*5.),i)
for i in range(9):
    x = i*.225-.89
    box(x,.014,.26*math.cos(i*3.),.194,.118,.155,"8c816a",i*1.46,"Y")
part("Understory")

box(0,.155,0,1.94,.44,.686,"763d2a")
for s in [-1,1]:
    for j in range(2):
        for i in range(7):
            box((i-3)*.276,.092+j*.173,s*.352,.264,.154,.052,["984d33","b56243","a4522f"][(i+j)%3])
box(0,.392,0,2.04,.113,.82,"baaa8b")
box(0,.453,0,1.83,.018,.626,"453327")
for i in range(6):
    x = (i-2.5)*.29
    rosette(x,.44,0,.69,i+3)
    for j in range(3):
        y = .864+.119*math.cos(i+2*j)
        end = (x+.092*(j-1),y,.186*math.sin(i*2+j))
        rod((x,.45,0),end,.009,"516f27",4)
        lathe((end[0],y-.066,end[2]),(end[0],y+.068,end[2]),
              [(0,.023),(.29,.067),(.72,.077),(1,.042)],["e9750d","ffbf1f","ffa21a"][(i+j)%3],6)
part("Marigolds")

# Slatted street bench on cast iron runners, with a lidded litter bin.
for side in [-1,1]:
    for z in [-.224,.224]:
        box(.279+side*.604,.184,z,.074,.52,.075,iron)
    box(.279+.604*side,.413,0,.088,.072,.585,iron)
    box(.279+.604*side,.68,-.256,.063,.565,.072,iron,-.157)
for i in range(5):
    box(.279,.479,(i-2)*.116,1.705,.066,.103,teak)
for i in range(3):
    box(.279,.632+i*.136,-.202-i*.022,1.705,.113,.044,"a75d32",-.157)
    for s in [-1,1]:
        rod((.279+s*.604,.632+i*.136,-.19-i*.022),(.279+s*.604,.632+i*.136,-.167-i*.022),.014,iron,6)
lathe((-.866,-.067,0),(-.866,.749,0),[(0,.191),(.91,.225),(1,.235)],"275848")
rod((-.866,.726,0),(-.866,.867,0),.193,"1e2622")
lathe((-.866,.864,0),(-.866,.963,0),[(0,.253),(.37,.25),(1,.18)],"276957")
for x in [-1.07,-.662]:
    box(x,.801,0,.053,.193,.059,iron)
for i in range(12):
    a = math.tau*i/12
    box(-.866+.218*math.sin(a),.419,.218*math.cos(a),.047,.546,.024,"327462",a,"Y")
part("Bench")

assert bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True,
                                 export_animations=False, export_vertex_color="ACTIVE") == {"FINISHED"}
bpy.ops.wm.read_factory_settings(use_empty=True)
assert bpy.ops.import_scene.gltf(filepath=str(OUT)) == {"FINISHED"}
assert sorted(o.name for o in bpy.context.scene.objects) == sorted(names)
for obj in bpy.context.scene.objects:
    assert len(obj.data.color_attributes) and all(v > 0 for v in obj.dimensions), obj.name
    if obj.name in {"Tundal", "Portal", "Gajura"}:
        assert min(f.area for f in obj.data.polygons) > 1e-8
        print(obj.name, "metres", [round(v, 3) for v in obj.dimensions], "triangles", len(obj.data.polygons))
print("Round trip", len(names), "meshes,", sum(len(o.data.polygons) for o in bpy.context.scene.objects), "triangles")
