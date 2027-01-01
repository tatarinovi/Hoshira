"""Exercise on-disk mask revisions using a synthetic 2:1 wallpaper."""
from pathlib import Path
import os
import runpy
from PIL import Image, ImageDraw

home = Path(os.environ["HOME"])
root = home / "cache/hoshira/layers"
source = home / "test #1.png"
base = runpy.run_path(str(home / "ui/services/layer_worker.py"))
worker = runpy.run_path(str(home / "ui/services/mask_worker.py"))
edit = worker["edit"]
digest = worker["digest"]
manual = worker["manual_parent"]
image = Image.new("RGB", (1200,600), "#3e4558")
ImageDraw.Draw(image).rectangle((450,0,750,600),fill="#92443e")
image.save(source)
original = digest(source)
key = base["key"](source)
dst = root / key
dst.mkdir(parents=True)
mask = Image.new("L", image.size)
ImageDraw.Draw(mask).rectangle((450,0,750,600),fill=255)
mask.save(dst / "mask.png")
mask.resize((60,30)).save(dst / "depth.png")
image.putalpha(mask)
image.save(dst / "front.png")
baseline = digest(dst / "front.png")
assert edit(source,root,key,None) == {"width":1200,"height":600,"parent":key}
brush = {"tool":"brush","erase":False,"smooth":True,"points":[[.25,.3],[.28,.5]],"radius":.04}
lasso = {"tool":"lasso","erase":True,"smooth":True,"points":[[.42,.4],[.58,.4],[.5,.7]],"radius":0}
request = {"reset":False,"strokes":[brush,lasso]}
token = edit(source,root,key,request)["token"]
assert token != key and manual(root,token) == key
assert edit(source,root,key,request)["token"] == token
assert worker["manual_valid"](source,root/token)
if "lookup_info" in base:
    assert base["lookup_info"](source,root,token) == {"token":token,"profile":"balanced","manual":True}
assert digest(dst / "depth.png") == digest(root/token/"depth.png")
with Image.open(root/token/"front.png") as result:
    alpha = result.getchannel("A")
    assert alpha.getpixel((600,300)) == 0
    assert alpha.getpixel((300,180)) == 255
    assert alpha.getpixel((20,20)) == 0
    assert alpha.getpixel((600,120)) == 255
    assert sum(alpha.histogram()[1:-1]) > 100
brush["erase"] = True
token2 = edit(source,root,token,request)["token"]
assert token2 != token and manual(root,token2) == key
assert edit(source,root,token2,{"reset":True,"strokes":[]}) == {"token":key}
assert digest(source) == original and digest(dst / "front.png") == baseline
(root/token2/"mask.png").write_bytes(b"corrupt")
assert not worker["manual_valid"](source,root/token2)
assert not manual(root,token2)
for invalid in ["../"+key,token2,"f"*64]:
    try:
        edit(source,root,invalid,None)
        raise AssertionError("bad layer accepted")
    except ValueError:
        pass
other = home / "other.png"
Image.new("RGB", (1200,600)).save(other)
try:
    edit(other,root,key,request)
    raise AssertionError("source change not rejected")
except ValueError:
    pass
print(key)
