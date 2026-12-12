"""Build the two city layers for the civilization montage in Blender 5.2.

blender -b --factory-startup --python-exit-code 1 -P tools/assets/build_cities.py
Each camera sees 200 units across. The layer covers two picture heights in WebGL.
Architecture is an evocation. Street layouts and the camera are inventions.
"""
import math
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

DEST = Path(__file__).resolve().parents[2] / 'assets' / 'cities'
DEST.mkdir(parents=True, exist_ok=True)
rng = Random(403)
roll = rng.uniform
stone = (0.69, 0.58, 0.42)
tile = (0.49, 0.16, 0.062)
wood = (0.097, 0.054, 0.022)
black = (0.036, 0.019, 0.016)
olive = (0.105, 0.116, 0.044)
clay = (0.54, 0.33, 0.18)
white = (0.91, 0.83, 0.67)
red = (0.38, 0.058, 0.022)
slate = (0.19, 0.18, 0.17)
# Batch the geometry into one mesh, sharing a palette between all buildings.
verts, faces, indices, palette = [], [], [], {}


def tint(c, f):
    return tuple(round(ch * f, 2) for ch in c)


def prism(base, cap, color):
    n, k = len(base), len(verts)
    verts.extend(base + cap)
    faces.append(tuple(reversed(range(k, k+n))))
    faces.append(tuple(range(k+n, k+n+n)))
    for i in range(n):
        j = (i + 1) % n
        faces.append((k+i, k+j, k+n+j, k+n+i))
    indices.extend([palette.setdefault(color, len(palette))] * (n + 2))


class Site:
    def __init__(self, x, y, z, angle=0):
        self.x, self.y, self.z = x, y, z
        self.c, self.s = math.cos(angle), math.sin(angle)

    def p(self, x, y, z):
        return self.x + self.c*x - self.s*y, self.y + self.s*x + self.c*y, self.z + z

    def block(self, x, y, z, w, d, h, color, taper=1.0):
        def corners(f, t):
            return [self.p(x+a*w*f/2, y+b*d*f/2, t)
                    for a, b in ((-1,-1), (1,-1), (1,1), (-1,1))]
        prism(corners(1.0, z), corners(taper, z+h), color)

    def post(self, x, y, z, w, h, color, taper=1.0, n=10, flute=False):
        def ring(f, t):
            def point(i):
                a = i * math.tau/n
                r = w*f*(0.91 if flute and i % 2 else 1.0)
                return self.p(x+r*math.cos(a), y+r*math.sin(a), t)
            return [point(i) for i in range(n)]
        prism(ring(1, z), ring(taper, z+h), color)

    def roof(self, z, w, d, h, color):
        def triangle(y):
            return [self.p(-w/2,y,z), self.p(w/2,y,z), self.p(0,y,z+h)]
        prism(triangle(d/2), triangle(-d/2), color)


def outcrop(x, y, z, w, d, h, color):
    def ring(center, factor):
        pts = []
        for i in range(7):
            a, r = math.tau*i/7, factor*roll(0.72, 1.16)
            pts.append((x+w*r*math.cos(a), y+d*r*math.sin(a), z+h*(center+roll(-0.16,0.16))))
        return pts
    prism(ring(0, 1), ring(0.69, 0.64), color)


def tree(x, y, z, height, tall):
    b = Site(x, y, z)
    b.post(0, 0, 0, 0.043*height, height*0.64, wood, 0.34, 6)
    for i in range(32):
        t = roll(0.36, 0.98)
        r = height*((1.2-t)*0.107 if tall else 0.20)
        x1 = x + roll(-r,r)
        z1 = z + height*(t if tall else roll(0.5,0.73))
        outcrop(x1, y+roll(-r,r), z1, r, r, r*1.18, tint(olive, roll(0.43,1.4)))
        for _ in range(3):
            outcrop(x1+roll(-r,r),y-r,z1+r*roll(0.26,0.88),r*0.4,r*0.5,r*0.53,
                    tint(olive, roll(0.47,1.5)))


def acropolis():
    # Build up the limestone scarp from tilted, overlapping fracture faces.
    b = Site(-48, 9, 0, 0.04)
    b.block(0,0,-25,60,52,29.8,slate,0.88)
    for i in range(700):
        x = roll(-90,-6)
        h = 4.9 - 0.008*(x+48)**2 - 0.026*max(x+30,0)**2
        top = h - roll(0.1,15)
        y = -20-(h-top)*0.62 + roll(-1.8,1.8)
        outcrop(x,y,top-9,roll(1.2,4.5),roll(1,4),roll(9,14),tint(slate, roll(0.6,1.8)))
        if i % 4 == 1:
            tree(x, y-1, top-1, roll(1.3,4.4), i % 4 == 1)
    for i in range(29):
        x = -28 + 2*i
        b.block(x, -25.6, 1, 1.99, 2.1, 4.6, tint(stone,roll(0.53,0.8)))
        b.block(x, -25.6, 5.6, 2, 2.4, 0.34, stone)

    # Broken masonry and a buttress of natural rock under the east end.
    for i in range(220):
        x = roll(-28,-10)
        y = roll(-23,-11)
        top = min(3.1, 2.7-0.12*(x+19)) - max(0,x+17)*1.3
        outcrop(x,y,top-7,roll(1,3),roll(1,3),roll(5.6,10.7),tint(slate,roll(0.6,1.35)))
    # The cella sits inside an eight-by-seventeen peristyle. The camera
    # looks into the shaded second rank of columns at a shallow angle.
    b = Site(-46, 8.5, 5.6, 0.45)
    for i in range(4):
        b.block(0,0,i*0.32,26-i*0.68,55-i*0.68,0.32,stone)
    b.block(0,0,1.27,15.5,39,8.1,stone)
    b.block(0,-19.52,1.27,4.1,0.15,6.1,black)
    for i in range(8):
        for j in range(17):
            if 0 < i < 7 and 0 < j < 16:
                continue
            x, y = (i-3.5)*3.13, (j-8)*3.13
            b.post(x,y,1.25,0.78,7.44,white,0.77,40,True)
            b.post(x,y,8.67,0.63,0.36,stone,1.45,16)
            b.block(x,y,9.01,1.8,1.8,0.29,white)
    for z, h, col, w in [(9.28,1,white,23.94),(10.28,0.18,red,24.31),
                         (10.46,0.8,stone,24.12),(11.26,0.29,white,25)]:
        b.block(0,0,z,w,28+w,h,col)
    for i in range(29):
        b.block(-11.6+0.83*i,-26.12,10.46,0.39,0.22,0.84,slate)
    b.roof(11.55,25,53.1,2.52,tile)
    b.roof(11.55,24.98,53.38,2.3,white)
    b.roof(11.65,21.8,53.46,1.87,tint(stone,0.54))
    for i in [-12,0,12]:
        b.post(i,-26.46,11.63 if i else 14.04,0.32,0.85,stone,0.32)
    # The town follows the contour at the foot of the hill.
    for row in range(11):
        for i in range(42):
            x = -105+5.2*i+roll(-1,1)
            y = 25-row*8.35+roll(-2,2)
            if x < -11 and y > -25:
                continue
            level = -15.8-0.48*row + 1.6*math.cos(x*0.14+row*0.32) - 0.001*x*x
            if x < -12:
                level += 5
            house = Site(x,y,level,roll(-0.55,0.45))
            w, d, h = roll(3,6.5),roll(3.4,8),roll(3.5,7)
            house.block(0,0,-12,w,d,h+12,tint(stone,roll(0.53,1.0)))
            house.roof(h,w+0.58,d+0.47,w*0.19,tint(tile,roll(0.52,1.3)))
            house.block(0,0,h+w*0.19,0.28,d+0.65,0.16,tile)
            for u in [-1,1]:
                house.block(u*w*0.226,-d/2,h-1.8,0.57,0.07,1,wood)
            if row > 7:
                house.block(0,-d/2,h-5,0.95,0.12,1.3,black)
            if rng.random()<0.6:
                tree(x+w/2,y-2,level+0.3,roll(4.1,10.3),rng.random()<0.48)


def uruk():
    b = Site(19,6,-2.9,-0.33)
    b.block(0,0,-4,53,44,14.5,clay,0.79)
    for i in range(26):
        b.block(-21.5+i*1.72,-17.9,-1,1.28,5.4,11.58,
                tint(clay,roll(0.88,1.04)),0.73)
    for i in range(21):
        b.block(-21,-16+i*1.62,-2,4,1.15,12.6,tint(clay,roll(0.94,1.15)),0.65)
    b.block(0,0,10.5,43.9,36,0.53,clay)
    b.block(0,1,11,25,18,6.7,white)
    for i in range(13):
        for y in [-8,10]:
            b.block(-12.25+2.04*i,y,11,1.2,1.25,6.8,white)
        if i < 9:
            b.block(-12.5,-7+2*i,11,1.23,1.27,6.8,white)
    b.block(0,1,17.67,26.4,19.4,0.24,stone)
    b.block(-12.64,-0.1,11,0.33,1.5,3.9,black)
    b.block(4.92,-8.07,11,1.53,0.28,3.5,black)
    # Stair and landing projecting in front of the buttressed wall.
    for i in range(40):
        b.block(11-i*0.54,-22,-3,0.55,4.2,3+0.35*(i+1),stone)
        b.block(11-i*0.54,-24,-3,0.55,0.46,3.6+0.35*(i+1),clay)
    b.block(-12,-21,-3,4.6,6.42,14,clay)
    for row in range(6):
        for i in range(36):
            x = -100+i*5.74+roll(-1,1)
            y = 19-row*9.5+roll(-1.2,1.2)
            if abs(x-19)<26 and y>-18:
                continue
            h = roll(1.4,4.65) + 0.95*math.cos(x*0.12)
            a = Site(x,y,-3.8,roll(-0.38,0.27))
            w, d = roll(3.8,7.3), roll(4.1,8.8)
            a.block(0,0,-5,w,d,h+5,tint(clay,roll(0.71,1.33)),0.97)
            for s in [-1,1]:
                a.block(0,s*d/2,h-0.2,w,0.34,0.53,clay)
                a.block(s*w/2,0,h-0.2,0.35,d,0.53,clay)
            a.block(0.5,-d/2,h-2.8,1,0.2,2.2,wood)
            for j in range(6):
                a.block(-w*0.4+j*w*0.16,-d/2,h-0.43,0.13,0.83,0.16,wood)
            if rng.random()<0.32:
                a.post(-1,-1,h,0.4,roll(0.45,1.65),stone,0.72)
    bank = Site(0,-32,-9.6)
    bank.block(0,0,-6,205,4,11,clay)
    for i in range(52):
        if i % 5 in (0, 1):
            bank.block(-100+i*4, -2,-4,2.9,2.4,roll(9.1,10.3),clay,0.86)
        bank.block(-100+i*4,-2.2,4.54,4,0.7,0.54,tint(clay,roll(0.7,1.2)))


def render(name, build, side, pitch):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    verts.clear()
    faces.clear()
    indices.clear()
    palette.clear()
    build()
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 12
    scene.cycles.seed = 11
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.resolution_x, scene.render.resolution_y = 3072, 1024
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '8'
    scene.view_settings.view_transform = 'AgX'
    scene.world = bpy.data.worlds.new('Skylight')
    scene.world.color = (0.27,0.32,0.47)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    for rgb in palette:
        mat = bpy.data.materials.new('Pigment')
        mat.use_nodes = True
        shader = mat.node_tree.nodes['Principled BSDF']
        shader.inputs['Base Color'].default_value = (*rgb, 1)
        shader.inputs['Roughness'].default_value = 0.88
        mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index', indices)
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    bpy.ops.object.light_add(type='SUN')
    sun = bpy.context.object
    sun.rotation_euler = Vector((-side,0.16,-0.29)).to_track_quat('-Z','Y').to_euler()
    sun.data.energy, sun.data.angle = 7.6, 0.052
    sun.data.color = (1.0,0.71,0.43)
    bpy.ops.object.camera_add(location=(0,-440,440*pitch))
    cam = bpy.context.object
    cam.rotation_euler = (-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 200
    scene.camera = cam
    scene.render.filepath = str(DEST / (name + '.png'))
    bpy.ops.render.render(write_still=True)


render('acropolis', acropolis, 1, 0.081)
render('uruk', uruk, -1, 0.066)
