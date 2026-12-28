"""Run from Blender's built-in Python with --factory-startup in background."""
from pathlib import Path
import sys
import math
import bpy
from mathutils import Vector as V
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio import SCENE as scene, S, ROOT, collection, palette, world, parts
import portrait
import hair

if not bpy.app.background or bpy.data.filepath:
    raise RuntimeError("Use a fresh background session to avoid overwriting edits")
out = Path(sys.argv[sys.argv.index("--")+1]).resolve()
mode = sys.argv[sys.argv.index("--")+2]
a2 = "--a2" in sys.argv
variant = "A2" if a2 else "Haori"
if mode not in ("face","details","test","model","spin","idle","motion","sheet","match"):
    raise ValueError(f"Unknown build mode: {mode}")
out.mkdir(exist_ok=True,parents=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
palette()
if a2:
    import a2_head
    import a2_outfit
    blinks = a2_head.build()
else:
    portrait.face()
    blinks = [portrait.eye(s) for s in (-1, 1)]
    hair.bob()
for key in blinks:
    key.value = 0

if a2 and mode != 'face':
    phones = a2_outfit.build()
elif mode != 'face':
    import figure
    figure.body()
    import haori
    haori.haori()

if mode in ('model','spin','idle','motion','sheet','match'):
    import rig
    if not a2:
        phones = figure.headset()
    skeleton = rig.skeleton(variant)
    rig.animate(skeleton,blinks,a2=a2)
    if a2:
        rig.pose_a2(skeleton)
    frames = scene.frame_end
    phones.hide_render = not a2
    phones.hide_viewport = not a2

scene.view_settings.view_transform = 'Standard'
scene.render.engine = 'CYCLES'
scene.cycles.samples = 16 if mode in ('face','model') else 5
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 3
scene.cycles.diffuse_bounces = 1
scene.cycles.glossy_bounces = 1
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.resolution_percentage = 100
if scene.world.node_tree is None:
    scene.world.use_nodes = True
scene.world.node_tree.nodes.get("Background").inputs[0].default_value = (.57,.50,.58,1)
scene.world.node_tree.nodes.get("Background").inputs[1].default_value = .70
stage = collection("Studio • not exported")


def lamp(title, loc, power, sz, color):
    data = bpy.data.lights.new(title,'AREA')
    obj = bpy.data.objects.new(title, data)
    stage.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (V((0,0,1.1))-obj.location).to_track_quat('-Z','Y').to_euler()
    data.energy = power
    data.color = color
    data.shape = 'DISK'
    data.size = sz


lamp("Pearl",(-2,-3,3.5),104, 3.3,(1,.88,.84))
lamp("Sky",(2,-2,2),48, 2.7,(.89,.82,1))
lamp("Bounce",(0,-1.8,.8),12, 2.4,(1,.8,.77))
lamp("Rim",(-1,1.9,2.8),111, 1.8,(.89,.68,1))
if a2:
    scene.cycles.filter_width = 1.56
    scene.world.node_tree.nodes.get("Background").inputs[1].default_value = .46
    bpy.data.lights["Sky"].energy = 64
    bpy.data.lights["Pearl"].energy = 79
    bpy.data.lights["Bounce"].energy = 6
    lamp("Hair light",(-2,.15,3.2),46,1.2,(1,.81,.94))
cam = bpy.data.objects.new("Portrait",bpy.data.cameras.new("Orthographic"))
stage.objects.link(cam)
scene.camera = cam


def camera(angle=0, close=False, height=1024):
    a = math.radians(angle)
    center = world((0,0,111 if close else 496))
    cam.location = center + V((math.sin(a),-math.cos(a),0))*4
    cam.rotation_euler = (center-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = S*(228 if close else 1030)
    scene.render.resolution_y = height
    scene.render.resolution_x = height if close else height//2


def render(path):
    scene.render.filepath = str(out/path)
    bpy.ops.render.render(write_still=True)


def portrait_camera():
    camera(9.4,True,720)
    cam.data.ortho_scale=S*213
    cam.location.x -= S*5.83


def gesture_camera():
    portrait_camera()
    cam.location.x -= S*12.7
    cam.location.z -= S*9.38


def paint_a2():
    import a2_paint
    scene.frame_set(1)
    portrait_camera()
    a2_paint.apply(cam)
    scene.frame_set(rig.GESTURE)
    gesture_camera()
    a2_paint.apply(cam,"Gesture")
    scene.frame_set(1)
    portrait_camera()


if a2 and mode in ('match','motion','sheet','idle','spin'):
    paint_a2()


if mode == 'match':
    scene.cycles.samples = 6
    portrait_camera()
    render("match.png")
    if a2:
        scene.frame_set(rig.GESTURE)
        gesture_camera()
        render("gesture.png")
        camera(9.4,False,1190)
        render("pose.png")


def arrange():
    camera(0, False, 1080)
    if a2:
        body = cam.copy()
        body.name = "Full body"
        body.data = cam.data.copy()
        stage.objects.link(body)
        portrait_camera()
    bpy.ops.object.select_all(action='DESELECT')
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'OUTLINER':
                area.spaces.active.show_restrict_column_viewport = True
                area.spaces.active.show_restrict_column_render = True
            if area.type != 'VIEW_3D':
                continue
            v = area.spaces.active
            v.overlay.show_overlays = False
            v.shading.type = 'MATERIAL'
            v.shading.use_scene_lights = True
            v.shading.use_scene_world = True
            v.region_3d.view_distance = .63 if a2 else 2.9
            v.region_3d.view_location = world((0,0,130 if a2 else 496))
            v.region_3d.view_rotation = cam.rotation_euler.to_quaternion()
            v.region_3d.view_perspective = 'ORTHO'
            v.clip_start = .002


if mode == 'details':
    for i,(angle,z,span) in enumerate([(0,110,226),(60,110,226),(-60,110,226),(0,941,180),(53,941,180),(0,391,460),(180,391,460)]):
        camera(angle, True, 576)
        cam.location.z=world((0,0,z)).z
        cam.data.ortho_scale=S*span
        scene.cycles.samples = 12
        render(f"details{i}.png")

if mode in ('face','test'):
    for i,a in enumerate([0,45,90,180]):
        camera(a, mode=='face', 440 if mode=='face' else 880)
        render(f"{mode}{i}.png")

if mode == 'motion':
    for i,frame in enumerate([39,44,78,116,146,181]+([193,199,204,211,235] if a2 else [])):
        scene.frame_set(frame)
        camera(0,True,464)
        cam.location.z=world((0,0,123)).z
        if frame == 181:
            phones.hide_render = False
            phones.hide_viewport = False
        render(f"motion{i}.png")

if mode == 'sheet':
    scene.cycles.samples=22
    for i,a in enumerate([0,50,90,180]):
        camera(a,False,1280)
        render(f"sheet{i}.png")
    for i,a in enumerate([0,42,90,180]):
        camera(a,True,736)
        render(f"portrait{i}.png")

if mode in ('spin','idle'):
    scene.cycles.samples=5
    (out/mode).mkdir(exist_ok=True)
    start = [v for v in sys.argv[sys.argv.index('--')+3:] if v != '--a2']
    for i in range(int(start[0]) if start else 0,frames):
        scene.frame_set(i+1)
        if mode == 'spin':
            camera(360*i/frames,False,832)
        else:
            camera(0,True,640)
            cam.data.ortho_scale=S*310
            cam.location.z=world((0,0,149)).z
        render(f"{mode}/{i:04}.png")

if mode == 'model':
    arrange()
    for frame, label in [(1,"Idle"), (39,"Blink"), (68,"Look"), (116,"Blink"), (138,"Return")]:
        scene.timeline_markers.new(label,frame=frame)
    stem = out/('Naomi-'+variant)
    skeleton.select_set(True)
    bpy.context.view_layer.objects.active=skeleton
    for ob in parts:
        if a2 or phones not in ob.users_collection:
            ob.select_set(True)
    # Include the identical boundary key in the file, play it only once in Blender.
    scene.name=variant+' Idle'
    scene.frame_end=frames+1
    bpy.ops.export_scene.gltf(
        filepath=str(stem.with_suffix('.glb')), export_format='GLB',
        use_selection=True, export_animations=True, export_animation_mode='SCENE',
        export_anim_scene_split_object=False, export_anim_slide_to_zero=True,
        export_all_vertex_colors=False, export_force_sampling=True, export_skins=True, export_morph=True,
        export_morph_animation=True, export_vertex_color='ACTIVE',
        export_frame_range=True, export_yup=True)
    if a2:
        paint_a2()
        scene.timeline_markers.new("Headphones",frame=rig.GESTURE)
        cam.keyframe_insert(data_path="location",frame=rig.FRAMES+1)
        cam.keyframe_insert(data_path="location",frame=frames+1)
        gesture_camera()
        cam.keyframe_insert(data_path="location",frame=rig.GESTURE)
    # A calibrated front plate only for inspection in the Blender viewport.
    ref = collection("09 Reference • "+("A2" if a2 else "A"))
    plate = bpy.data.objects.new(variant+" • front alignment",None)
    plate.empty_display_type='IMAGE'
    image = 'Human-A2.png' if a2 else 'Haori.png'
    plate.data=bpy.data.images.load(str(ROOT/image),check_existing=True)
    if not plate.data.packed_file:
        plate.data.pack()
    plate.data.filepath="//"+image
    scale = 968/519 if a2 else 1
    plate.empty_display_size = S*1536*scale
    plate.rotation_euler.x=math.pi/2
    plate.location=world(((768-752)*scale,-180,14+(512-10)*scale) if a2 else (768-329,-180,512))
    plate.empty_image_depth='BACK'
    plate.show_empty_image_perspective=False
    ref.objects.link(plate)
    ref.hide_render=True
    ref.hide_viewport=True
    scene.frame_end=frames
    scene.frame_set(1)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.wm.save_as_mainfile(filepath=str(stem.with_suffix('.blend')), compress=True)
