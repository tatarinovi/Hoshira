"""Повторная съёмка в отдельных процессах. Мастер не перезаписывается."""
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from anatomy_layer import STUDY, LAYER, FIT
from body_render import render


def run(out, variant, size, angles):
    sc = bpy.context.scene
    assert variant in ['base', 'combined', 'study', 'stone']
    name = STUDY if variant in ('study','stone') else 'ViewLayer'
    layer = sc.view_layers[name]
    bpy.context.window.view_layer = layer
    for view in sc.view_layers:
        view.use = (view == layer)
    if variant == 'combined':
        layer.layer_collection.children[LAYER].exclude = False
    assert layer.layer_collection.children[FIT].exclude == (name == STUDY)
    assert layer.layer_collection.children[LAYER].exclude == (variant == 'base')
    layer.update()
    render(out, 'clay' if variant == 'stone' else 'color', size, angles)


if __name__ == '__main__':
    out, variant, size, *angles = sys.argv[sys.argv.index('--')+1:]
    run(Path(out).resolve(),variant,int(size),list(map(int,angles)))
