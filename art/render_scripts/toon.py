"""Shared Blender helpers: toon material, inverted-hull outline, shapes, camera, batch rendering.

Runs with the `bpy` module (pip install bpy) or inside Blender. Shading is computed from the
surface normal and emitted directly, so Cycles needs no lights and few samples, and output is
identical on every machine.
"""
import math
import os

import bpy  # must come first: it makes addon_utils importable
import addon_utils
from mathutils import Matrix, Vector

LIGHT = Vector((-0.45, -0.65, 0.62)).normalized()  # upper left, towards the camera
OUTLINE = (0.095, 0.05, 0.06)


def reset(resolution, ortho, center_z, samples=12, pitch=6.0):
    """Empty scene with a transparent orthographic camera looking along +Y."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles")
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 0
    scene.cycles.transparent_max_bounces = 24
    scene.render.film_transparent = True
    scene.render.use_persistent_data = True
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("World")
    camera = bpy.data.cameras.new("Camera")
    camera.type = "ORTHO"
    camera.ortho_scale = ortho
    node = bpy.data.objects.new("Camera", camera)
    tilt = math.radians(pitch)
    node.location = (0, -20 * math.cos(tilt), center_z + 20 * math.sin(tilt))
    node.rotation_euler = (math.radians(90) - tilt, 0, 0)
    scene.collection.objects.link(node)
    scene.camera = node
    return scene


def srgb(hex_color):
    """Hex string to linear RGB."""
    values = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in values)


_materials = {}


def toon(color, flat=False, glow=0.0):
    """Three-step cel material. `flat` skips shading (eyes, glows)."""
    key = (color, flat, glow)
    if key in _materials:
        try:
            _materials[key].name
            return _materials[key]
        except ReferenceError:
            pass
    material = bpy.data.materials.new("toon_" + color)
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    emission = tree.nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = 1.0 + glow
    base = srgb(color)
    if flat:
        emission.inputs["Color"].default_value = (*base, 1)
    else:
        geometry = tree.nodes.new("ShaderNodeNewGeometry")
        dot = tree.nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        dot.inputs[1].default_value = LIGHT
        ramp = tree.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "LINEAR"
        # Cool, slightly saturated shadow and a warm highlight, with narrow soft edges.
        shadow = (base[0] * 0.52, base[1] * 0.5, base[2] * 0.62, 1)
        light = tuple(min(1.0, c * 1.18 + 0.035) for c in base)
        stops = [(0.0, shadow), (0.47, shadow), (0.53, (*base, 1)), (0.86, (*base, 1)), (0.90, (*light, 1))]
        elements = ramp.color_ramp.elements
        while len(elements) < len(stops):
            elements.new(0.5)
        for element, (position, value) in zip(elements, stops):
            element.position = position
            element.color = value
        remap = tree.nodes.new("ShaderNodeMath")
        remap.operation = "MULTIPLY_ADD"
        remap.inputs[1].default_value = 0.5
        remap.inputs[2].default_value = 0.5
        tree.links.new(geometry.outputs["Normal"], dot.inputs[0])
        tree.links.new(dot.outputs["Value"], remap.inputs[0])
        tree.links.new(remap.outputs[0], ramp.inputs[0])
        tree.links.new(ramp.outputs[0], emission.inputs["Color"])
    tree.links.new(emission.outputs[0], out.inputs["Surface"])
    _materials[key] = material
    return material


def outline_material():
    """Inverted hull: visible only on back faces."""
    if "outline" in bpy.data.materials:
        return bpy.data.materials["outline"]
    material = bpy.data.materials.new("outline")
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    mix = tree.nodes.new("ShaderNodeMixShader")
    geometry = tree.nodes.new("ShaderNodeNewGeometry")
    clear = tree.nodes.new("ShaderNodeBsdfTransparent")
    ink = tree.nodes.new("ShaderNodeEmission")
    ink.inputs["Color"].default_value = (*OUTLINE, 1)
    tree.links.new(geometry.outputs["Backfacing"], mix.inputs[0])
    # Solidify flips the shell, so its outside reads as back-facing from the camera.
    tree.links.new(ink.outputs[0], mix.inputs[1])
    tree.links.new(clear.outputs[0], mix.inputs[2])
    tree.links.new(mix.outputs[0], out.inputs["Surface"])
    return material


def finish(obj, color, outline=0.035, flat=False, parent=None, smooth=True, glow=0.0):
    """Applies material, smoothing, outline and parenting to a mesh object."""
    obj.data.materials.clear()
    obj.data.materials.append(toon(color, flat, glow))
    if smooth:
        for polygon in obj.data.polygons:
            polygon.use_smooth = True
    if outline > 0:
        obj.data.materials.append(outline_material())
        shell = obj.modifiers.new("Outline", "SOLIDIFY")
        shell.thickness = outline
        shell.offset = 1.0
        shell.use_flip_normals = True
        shell.use_rim = False
        shell.material_offset = 1
    if parent is not None:
        obj.parent = parent
    return obj


def _place(obj, location, rotation, scale):
    obj.location = location
    obj.rotation_euler = [math.radians(a) for a in rotation]
    obj.scale = scale if isinstance(scale, (tuple, list)) else (scale,) * 3
    # Bake scale so outline thickness stays even.
    obj.data.transform(Matrix.Diagonal((*obj.scale, 1)))
    obj.scale = (1, 1, 1)
    return obj


def ball(color, location=(0, 0, 0), scale=1.0, rotation=(0, 0, 0), segments=28, **kw):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, radius=1)
    return finish(_place(bpy.context.object, location, rotation, scale), color, **kw)


def cone(color, location=(0, 0, 0), r1=1.0, r2=0.0, depth=1.0, rotation=(0, 0, 0), scale=1.0, vertices=28, bevel=0.0, **kw):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth)
    obj = _place(bpy.context.object, location, rotation, scale)
    if bevel:
        _bevel(obj, bevel)
    return finish(obj, color, **kw)


def tube(color, location=(0, 0, 0), radius=1.0, depth=1.0, rotation=(0, 0, 0), scale=1.0, bevel=0.0, **kw):
    return cone(color, location, radius, radius, depth, rotation, scale, bevel=bevel, **kw)


def box(color, location=(0, 0, 0), size=(1, 1, 1), rotation=(0, 0, 0), bevel=0.04, **kw):
    bpy.ops.mesh.primitive_cube_add(size=1)
    obj = _place(bpy.context.object, location, rotation, size)
    if bevel:
        _bevel(obj, bevel)
    return finish(obj, color, **kw)


def _bevel(obj, width):
    modifier = obj.modifiers.new("Bevel", "BEVEL")
    modifier.width = width
    modifier.segments = 3
    modifier.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="Bevel")


def torus(color, location=(0, 0, 0), major=1.0, minor=0.2, rotation=(0, 0, 0), scale=1.0, **kw):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=36, minor_segments=14)
    return finish(_place(bpy.context.object, location, rotation, scale), color, **kw)


def curve(color, points, radius=0.05, taper=None, location=(0, 0, 0), rotation=(0, 0, 0), **kw):
    """Smooth tube through points. `taper` lists a radius factor per point."""
    data = bpy.data.curves.new("curve", "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = radius
    data.bevel_resolution = 5
    data.use_fill_caps = True
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for i, point in enumerate(points):
        knot = spline.bezier_points[i]
        knot.co = point
        knot.handle_left_type = knot.handle_right_type = "AUTO"
        knot.radius = taper[i] if taper else 1.0
    temp = bpy.data.objects.new("curve", data)
    bpy.context.scene.collection.objects.link(temp)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(temp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(temp)
    obj = bpy.data.objects.new("curve", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return finish(_place(obj, location, rotation, 1.0), color, **kw)


def extrude(color, outline_points, depth=0.1, location=(0, 0, 0), rotation=(0, 0, 0), bevel=0.02, **kw):
    """Flat polygon in the XZ plane given thickness along Y."""
    count = len(outline_points)
    vertices = [(x, -depth / 2, z) for x, z in outline_points] + [(x, depth / 2, z) for x, z in outline_points]
    faces = [tuple(range(count)), tuple(range(2 * count - 1, count - 1, -1))]
    faces += [(i, i + count, (i + 1) % count + count, (i + 1) % count) for i in range(count)]
    mesh = bpy.data.meshes.new("poly")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    import bmesh
    edit = bmesh.new()
    edit.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(edit, faces=edit.faces)
    edit.to_mesh(mesh)
    edit.free()
    obj = bpy.data.objects.new("poly", mesh)
    bpy.context.scene.collection.objects.link(obj)
    _place(obj, location, rotation, 1.0)
    if bevel:
        _bevel(obj, bevel)
    kw.setdefault("smooth", False)
    return finish(obj, color, **kw)


def empty(name, location=(0, 0, 0), parent=None):
    node = bpy.data.objects.new(name, None)
    node.location = location
    node.parent = parent
    bpy.context.scene.collection.objects.link(node)
    return node


def render(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def pack(image):
    """Eight steps of transparency are plenty for smooth edges and make the imported texture a fifth smaller."""
    image.putalpha(image.getchannel("A").point(lambda v: round(round(v * 7 / 255) * 255 / 7)))
    return image


def save_blend(name):
    root = os.path.join(os.path.dirname(__file__), "..", "src", "blender")
    os.makedirs(root, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(root, name + ".blend")), compress=True)
