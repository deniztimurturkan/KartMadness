# Builds the lollipop and waffle peak in Blender: meshes, painted textures, FBX files and renders.
#   blender --background --factory-startup --python art/make_props.py
# 1 Blender unit = 1 stud. All shapes are original.
import math
import os

import bpy
import numpy as np
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
TAU = math.pi * 2
rng = np.random.default_rng(7)


def rgb(r, g, b):
    return np.array([r, g, b], np.float32) / 255


RASPBERRY, PINK, CREAM, RED = rgb(224, 74, 112), rgb(244, 150, 180), rgb(250, 238, 222), rgb(222, 52, 82)
WAFFLE, TOAST, GOLD = rgb(232, 170, 92), rgb(166, 98, 48), rgb(252, 206, 110)
CHOCOLATE, MILK, MINT = rgb(92, 52, 46), rgb(138, 86, 68), rgb(140, 214, 176)
BUTTER, SKY, GRAPE = rgb(252, 206, 92), rgb(110, 190, 236), rgb(150, 108, 204)


# ---------------------------------------------------------------- textures


def noise(size, cells):
    """Smooth noise that wraps in both directions."""
    grid = rng.random((cells, cells), np.float32)
    at = np.arange(size) * cells / size
    i = at.astype(int)
    f = (at - i).astype(np.float32)
    f = f * f * (3 - 2 * f)
    j = (i + 1) % cells
    top = grid[i][:, i] * (1 - f) + grid[i][:, j] * f
    bottom = grid[j][:, i] * (1 - f) + grid[j][:, j] * f
    return top * (1 - f[:, None]) + bottom * f[:, None]


def step(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def uv_grid(size):
    at = (np.arange(size, dtype=np.float32) + 0.5) / size
    return np.meshgrid(at, at)  # u across, v up (Blender's first row is the bottom)


def normal_from_height(height, studs_wide, studs_high):
    """height is in studs. OpenGL-style tangent normals, which Roblox expects."""
    size = height.shape[0]
    du = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * studs_wide / size)
    dv = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * studs_high / size)
    n = np.dstack([-du, -dv, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def save(name, pixels, color=True):
    size = pixels.shape[0]
    image = bpy.data.images.new(name, size, size, alpha=True)
    if not color:
        image.colorspace_settings.name = "Non-Color"
    if pixels.ndim == 2:
        pixels = np.dstack([pixels] * 3)
    full = np.ones((size, size, 4), np.float32)
    full[..., :3] = np.clip(pixels, 0, 1)
    image.pixels.foreach_set(full.ravel())
    image.filepath_raw = os.path.join(OUT, name + ".png")
    image.file_format = "PNG"
    image.save()
    return image


def material(name, color, normal=None, rough=0.4, size=1024):
    """rough is a number or a picture. All three are saved as PNG for Roblox's SurfaceAppearance."""
    if np.isscalar(rough):
        rough = np.full((64, 64), rough, np.float32)
    if normal is None:
        normal = np.tile(np.array([0.5, 0.5, 1], np.float32), (64, 64, 1))
    images = (
        save(name + "_color", color),
        save(name + "_normal", normal, False),
        save(name + "_roughness", rough, False),
    )
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    textures = []
    for image in images:
        node = nodes.new("ShaderNodeTexImage")
        node.image = image
        textures.append(node)
    links.new(textures[0].outputs["Color"], shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeNormalMap")
    links.new(textures[1].outputs["Color"], bump.inputs["Color"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    links.new(textures[2].outputs["Color"], shader.inputs["Roughness"])
    return mat


# ---------------------------------------------------------------- meshes


def mesh_object(name, verts, faces, uvs, mat):
    """uvs holds one (u, v) per corner of each face."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    loop = 0
    for face_uv in uvs:
        for uv in face_uv:
            layer.data[loop].uv = uv
            loop += 1
    mesh.materials.append(mat)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.validate()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


class Builder:
    def __init__(self):
        self.verts, self.faces, self.uvs = [], [], []

    def grid(self, across, along, point, uv, wrap=True, flip=False):
        """point(i, j) gives a position, uv(i, j) its place on the texture."""
        first = len(self.verts)
        columns = across if wrap else across + 1
        for j in range(along + 1):
            for i in range(columns):
                self.verts.append(tuple(point(i, j)))
        for j in range(along):
            for i in range(across):
                corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if flip:
                    corners.reverse()
                self.faces.append([first + b * columns + (a % columns) for a, b in corners])
                self.uvs.append([uv(a, b) for a, b in corners])

    def object(self, name, mat):
        return mesh_object(name, self.verts, self.faces, self.uvs, mat)


def tube(builder, path, radius, sides, uv, squash=1.0):
    """A round (or flattened) bar along a path, with closed ends."""
    points = [Vector(p) for p in path]
    frames = []
    side = None
    for k, p in enumerate(points):
        tangent = (points[min(k + 1, len(points) - 1)] - points[max(k - 1, 0)]).normalized()
        if side is None:
            side = tangent.orthogonal().normalized()
        side = (side - tangent * side.dot(tangent)).normalized()
        frames.append((p, side.copy(), tangent.cross(side)))

    def point(i, j):
        k = min(max(j - 1, 0), len(frames) - 1)
        p, a, b = frames[k]
        r = 0 if j == 0 or j == len(frames) + 1 else (radius(k) if callable(radius) else radius)
        angle = i / sides * TAU
        return p + a * math.cos(angle) * r + b * math.sin(angle) * r * squash

    builder.grid(sides, len(frames) + 1, point, lambda i, j: uv(i / sides, j / (len(frames) + 1)))


# ---------------------------------------------------------------- lollipop

DISC, DEPTH, CENTRE = 6.5, 1.5, 19.0
ARMS, TWIST = 3, 2.2


def swirl(x, z):
    """Position within the spiral (0..1 repeating) for x, z measured in disc radii."""
    r = np.sqrt(x * x + z * z)
    return (np.arctan2(z, x) * ARMS / TAU + r * TWIST) % 1


def ridge(phase):
    return np.sin(phase * TAU * 2) * 0.5 + 0.5  # two rolled cords per arm


def lollipop():
    size = 1024
    u, v = uv_grid(size)
    x, z = u * 2 - 1, v * 2 - 1
    r = np.sqrt(x * x + z * z)
    phase = swirl(x, z)
    color = np.ones((size, size, 3), np.float32) * RASPBERRY
    soft = 0.012
    color = mix(color, CREAM, step(0.50 - soft, 0.50 + soft, phase) - step(0.75 - soft, 0.75 + soft, phase))
    color = mix(color, PINK, step(0.75 - soft, 0.75 + soft, phase) - step(1 - soft, 1, phase))
    color *= (0.93 + 0.07 * ridge(phase))[..., None]  # shade in the creases
    color = mix(color, RASPBERRY * 0.9, step(0.93, 0.99, r))
    grain = noise(size, 256)
    color = mix(color, CREAM, step(0.86, 0.9, grain) * 0.35)  # sugar crystals
    height = ridge(phase) * 0.12 * (1 - step(0.9, 1, r)) + grain * 0.012
    rough = 0.16 + noise(size, 64) * 0.08 - step(0.86, 0.9, grain) * 0.1
    candy = material("lollipop_candy", color, normal_from_height(height, DISC * 2, DISC * 2), rough)

    disc = Builder()
    segments, rings = 80, 30
    for face in (-1, 1):  # front faces -Y, back faces +Y

        def point(i, j, face=face):
            angle = i / segments * TAU
            q = 1 - j / rings  # 1 at the rim, 0 in the middle
            px, pz = math.cos(angle) * q, math.sin(angle) * q
            thick = DEPTH * (1 - q**4) ** 0.5
            thick += 0.28 * float(ridge(swirl(np.float32(px), np.float32(pz)))) * min(1, (1 - q) * 6)
            return (px * DISC, face * thick, CENTRE + pz * DISC)

        def uv(i, j):
            angle = i / segments * TAU
            q = 1 - j / rings
            return (0.5 + math.cos(angle) * q / 2, 0.5 + math.sin(angle) * q / 2)

        disc.grid(segments, rings, point, uv, flip=face > 0)
    disc.object("LollipopCandy", candy)

    u, v = uv_grid(512)
    stripes = (u * 1 + v * 9) % 1
    paper = mix(np.ones((512, 512, 3), np.float32) * CREAM, PINK, step(0.45, 0.5, stripes) - step(0.62, 0.67, stripes))
    paper *= (0.96 + 0.04 * noise(512, 128))[..., None]
    stick = Builder()
    tube(stick, [(0, 0, h) for h in np.linspace(0, CENTRE - DISC + 0.8, 8)], 0.62, 14, lambda a, b: (a, b))
    stick.object("LollipopStick", material("lollipop_stick", paper, rough=0.55))

    u, v = uv_grid(512)
    satin = np.ones((512, 512, 3), np.float32) * MINT
    satin = mix(satin, CREAM, step(0.8, 0.95, np.sin(v * TAU * 6) * 0.5 + 0.5) * 0.5)
    bow = Builder()
    knot_at = CENTRE - DISC - 0.5
    for way in (-1, 1):
        loop = []
        for k in range(17):
            a = k / 16 * TAU
            out = (1 - math.cos(a)) * 1.9
            loop.append((way * out, -0.9 - 0.2 * math.sin(a), knot_at + math.sin(a) * 1.3 + way * 0.0))
        tube(bow, loop, 0.5, 10, lambda a, b: (a, b), 0.45)
        tail = [(way * (0.3 + t * 2.2), -0.9, knot_at - t * 4 + math.sin(t * 3) * 0.4) for t in np.linspace(0, 1, 8)]
        tube(bow, tail, lambda k: 0.55 - k * 0.02, 8, lambda a, b: (a, b), 0.25)
    tube(bow, [(x, -0.95, knot_at) for x in np.linspace(-0.65, 0.65, 6)], 0.75, 12, lambda a, b: (a, b))
    bow.object("LollipopBow", material("lollipop_bow", satin, rough=0.3))


# ---------------------------------------------------------------- waffle peak

HEIGHT, BASE, TIP = 96.0, 34.0, 8.0
AROUND, UP = 14, 13  # waffle squares


def radius_at(t):
    return TIP + (BASE - TIP) * (1 - t) ** 0.9


def lattice(u, v):
    """1 on the raised ribs of the diamond grid, 0 in the pockets."""
    a = (u * AROUND + v * UP) % 1
    b = (u * AROUND - v * UP) % 1
    rib = lambda p: 1 - step(0.07, 0.2, np.minimum(p, 1 - p))
    return np.maximum(rib(a), rib(b))


def peak():
    size = 1024
    u, v = uv_grid(size)
    rib = lattice(u, v)
    toast = noise(size, 7) * 0.6 + noise(size, 23) * 0.4
    color = mix(np.ones((size, size, 3), np.float32) * (WAFFLE * 0.82), GOLD, rib)
    color = mix(color, TOAST, step(0.5, 0.85, toast) * (0.35 + 0.45 * rib))
    color *= (0.92 + 0.16 * noise(size, 180))[..., None]  # crumb
    height = rib * 0.9 + noise(size, 180) * 0.12 + noise(size, 40) * 0.2
    rough = 0.55 + noise(size, 90) * 0.2 - rib * 0.08
    wafer = material("peak_waffle", color, normal_from_height(height, TAU * 22, HEIGHT * 1.04), rough)

    cone = Builder()
    across, along = 112, 78

    def point(i, j):
        a, t = i / across, j / along
        r = radius_at(t) + float(lattice(np.float32(a), np.float32(t))) * 1.3
        return (math.cos(a * TAU) * r, math.sin(a * TAU) * r, t * HEIGHT)

    cone.grid(across, along, point, lambda i, j: (i / across, j / along))
    cone.object("PeakCone", wafer)

    u, v = uv_grid(512)
    swirls = noise(512, 6) * 0.7 + noise(512, 19) * 0.3
    choc = mix(np.ones((512, 512, 3), np.float32) * CHOCOLATE, MILK, step(0.45, 0.75, swirls))
    sauce = material("peak_chocolate", choc, normal_from_height(noise(512, 24) * 0.25, 90, 40), 0.14 + noise(512, 12) * 0.08)

    # The chocolate dome, with drips of different lengths.
    drips = [14, 5, 9, 4, 17, 6, 11]
    profile = [(9.9, 90), (13.2, 93), (13.4, 99), (11, 105), (7, 109), (3, 111), (0, 111.5)]
    cap = Builder()
    around = 96

    def drip(a):
        k = a * len(drips)
        nearest = int(k) % len(drips)
        away = abs(k - int(k) - 0.5) * 2
        return drips[nearest] * max(0, 1 - away**2 * 2.4) ** 0.5

    def cap_point(i, j):
        a = i / around
        swell = 1 + 0.05 * math.sin(a * TAU * 3)
        if j <= 6:  # the hanging edge
            t = 1 - j / 6
            fall = drip(a) * t
            z = 93 - fall
            hug = radius_at(min(z, HEIGHT) / HEIGHT) + 2.1
            if j == 0:
                hug -= 1.2
            r = max(hug, 0) if fall > 1 else 13.2 - t * 1.5
            return (math.cos(a * TAU) * r * swell, math.sin(a * TAU) * r * swell, z)
        r, z = profile[j - 5]
        return (math.cos(a * TAU) * r * swell, math.sin(a * TAU) * r * swell, z)

    cap.grid(around, 11, cap_point, lambda i, j: (i / around * 3, j / 11))
    cap.object("PeakChocolate", sauce)

    u, v = uv_grid(512)
    cherry_color = mix(np.ones((512, 512, 3), np.float32) * RED, RED * 0.6, step(0.4, 0.0, v))
    cherry_color = mix(cherry_color, PINK, step(0.9, 0.93, noise(512, 100)) * 0.3)
    skin = material("peak_cherry", cherry_color, rough=0.08)
    cherry = Builder()

    def ball(i, j):
        a, t = i / 32, j / 20
        lat = (t - 0.5) * math.pi
        dimple = 1 - 0.16 * math.exp(-((1 - t) ** 2) * 60)
        r = 5.2 * dimple
        return (1 + math.cos(a * TAU) * math.cos(lat) * r, math.sin(a * TAU) * math.cos(lat) * r, 115 + math.sin(lat) * r)

    cherry.grid(32, 20, ball, lambda i, j: (i / 32, j / 20))
    cherry.object("PeakCherry", skin)
    stem = Builder()
    tube(stem, [(1 + 3 * t * t, 0, 119 + 7 * t) for t in np.linspace(0, 1, 10)], 0.45, 8, lambda a, b: (a, b))
    stem.object("PeakStem", material("peak_stem", np.ones((64, 64, 3), np.float32) * (MINT * 0.55), rough=0.5))

    # Sprinkles: one mesh, each reading its colour from a strip of the texture.
    colors = [CREAM, PINK, MINT, BUTTER, SKY, GRAPE]
    strip = np.zeros((64, 64, 3), np.float32)
    for k in range(64):
        strip[:, k] = colors[k * len(colors) // 64]
    candy = material("peak_sprinkles", strip, rough=0.25)
    sprinkles = Builder()
    for k in range(150):
        a = rng.random()
        j = 6.3 + rng.random() * 3.9
        low, high = Vector(cap_point(a * around, int(j))), Vector(cap_point(a * around, int(j) + 1))
        at = low.lerp(high, j - int(j))
        out = (at - Vector((0, 0, 97))).normalized()
        along_surface = out.orthogonal().normalized()
        along_surface.rotate(__import__("mathutils").Quaternion(out, rng.random() * TAU))
        middle = at + out * 0.35
        u_at = (k % len(colors) + 0.5) / len(colors)
        tube(sprinkles, [middle - along_surface * 0.9, middle, middle + along_surface * 0.9], 0.34, 6, lambda a, b: (u_at, 0.5))
    sprinkles.object("PeakSprinkles", candy)


# ---------------------------------------------------------------- export and render


def export(name, prefix):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.data.objects:
        if obj.name.startswith(prefix):
            obj.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(OUT, name + ".fbx"),
        use_selection=True,
        path_mode="COPY",
        embed_textures=True,
        axis_forward="-Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_UNITS",
        mesh_smooth_type="FACE",
    )
    for obj in bpy.context.selected_objects:
        triangles = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        print("MESH", obj.name, triangles, "triangles")
        assert triangles < 20000, obj.name + " is over Roblox's limit"


def render(name, eye, target, lens=60):
    camera = bpy.data.cameras.new(name)
    camera.lens = lens
    obj = bpy.data.objects.new(name, camera)
    bpy.context.collection.objects.link(obj)
    obj.location = eye
    obj.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene = bpy.context.scene
    scene.camera = obj
    scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)


def stage():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 720, 900
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (0.62, 0.55, 0.75, 1)
    background.inputs["Strength"].default_value = 0.75
    for label, energy, angle, turn, tint in (
        ("sun", 2.6, 8, (math.radians(48), 0, math.radians(35)), (1, 0.93, 0.85)),
        ("fill", 0.8, 40, (math.radians(70), 0, math.radians(-60)), (0.85, 0.8, 1)),
    ):
        light = bpy.data.lights.new(label, "SUN")
        light.energy, light.angle, light.color = energy, math.radians(angle), tint
        obj = bpy.data.objects.new(label, light)
        obj.rotation_euler = turn
        scene.collection.objects.link(obj)
    bpy.ops.mesh.primitive_plane_add(size=2000)
    ground = bpy.context.object
    ground.name = "Ground"
    mat = bpy.data.materials.new("ground")
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (0.8, 0.3, 0.4, 1)
    shader.inputs["Roughness"].default_value = 0.8
    ground.data.materials.append(mat)


bpy.ops.wm.read_factory_settings(use_empty=True)
lollipop()
export("lollipop", "Lollipop")
peak()
export("waffle_peak", "Peak")
stage()


def show(prefix):
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name != "Ground":
            obj.hide_render = not obj.name.startswith(prefix)


show("Lollipop")
render("render_lollipop", (16, -58, 24), (0, 0, 13.5))
show("Peak")
render("render_peak", (110, -260, 120), (0, 0, 60))
print("DONE")
