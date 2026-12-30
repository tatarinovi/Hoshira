"""Проверка видимости слоя при одновременной примерке в отдельном процессе."""
import sys
from pathlib import Path
import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
from layer_render import run
from anatomy_layer import LAYER


def probe(out,control=False):
    objects = list(bpy.data.collections[LAYER].objects)
    mat, = {obj.data.materials[0] for obj in objects}
    assert all(ob in objects for ob in bpy.context.scene.objects if ob.type=='MESH' and mat in ob.data.materials[:])
    tree = mat.node_tree
    emission = next(n for n in tree.nodes if n.type=='EMISSION')
    tree.links.remove(emission.inputs[0].links[0])
    emission.inputs[0].default_value=(0.,1.,0.,1.)
    emission.inputs[1].default_value=3.
    if control:
        run(out,'study',1560,[0])
    else:
        run(out,'combined',1560,[])


if __name__=='__main__':
    probe(Path(sys.argv[sys.argv.index('--')+1]).resolve(),'--control' in sys.argv)
