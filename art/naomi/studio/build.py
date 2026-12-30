"""Изолированная сборка лаборатории поверх RC5 без изменений исходного мастера."""
from pathlib import Path
import hashlib
import json
import sys

import bpy
import numpy as np
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from master import portable
from master.portable import C, xyz
from studio.motion import library, headset, thigh
from studio.wardrobe import settle
from studio.wardrobe.foundation import outfit as foundation

SOURCE = json.loads((ROOT/'master/manifest.json').read_text())['master']['sha256']


def prepare(dest):
    from studio.wardrobe.eclipse import fit_armhole

    actual = Path(bpy.data.filepath)
    assert hashlib.sha256(actual.read_bytes()).hexdigest() == SOURCE
    assert 'Eclipse.Shorts' not in bpy.data.objects
    assert not dest.exists() and dest.suffix == '.blend'
    rig = bpy.data.objects['NaomiRig']
    assert len(rig.data.bones)==92 and not rig.animation_data.action
    thigh.separate(bpy.data.objects["Skin.CrownToFeet"])
    foundation.build(rig)
    foundation.adjust_lining()
    headset.install(rig)
    settle.install(rig)
    settle.fit(rig, bpy.data.collections['10 Eclipse'])
    # Сохраняем исходные прядки для редактирования в скрытой коллекции.
    archive=bpy.data.collections.new('17 Ears • archived tufts')
    bpy.context.scene.collection.children.link(archive)
    ears=bpy.data.collections['04 Cat ears']
    for ob in list(ears.objects):
        if ob.name.startswith('Cat.Tuft.') and ob.name.split('.')[2] not in ('01','02'):
            archive.objects.link(ob)
            ears.objects.unlink(ob)
    for layer in bpy.context.scene.view_layers:
        layer.layer_collection.children[archive.name].exclude=True
    previous = set(bpy.data.actions.keys())
    fit_armhole(bpy.data.objects['Eclipse.Armhole'].data)
    created = library.build(rig)
    assert not rig.animation_data.action and set(created)==set(library.LENGTHS)
    assert set(bpy.data.actions.keys()) == previous.union(created)
    scene = bpy.context.scene
    scene.frame_end = 1 + max(library.LENGTHS.values())
    scene.frame_set(1)
    scene['Source.RC5.1'] = SOURCE
    scene['Studio.Actions'] = ', '.join(created)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)
    dest.chmod(0o600)


class LibraryPackage(portable.Package):
    """Меши и скелет экспортирует проверенный модуль RC5. У клипов своя длина."""

    def library_action(self, action, length):
        rig = self.rig
        scene = bpy.context.scene
        assert scene.render.fps==30 and list(action.frame_range)==[1.,float(length+1)]
        rig.animation_data.action = action
        rig.animation_data.action_slot = action.slots[0]
        channels = {}
        for i in range(length+1):
            scene.frame_set(i+1)
            pose = rig.pose.bones
            for j,bone in enumerate(self.bones):
                m = pose[bone.name].matrix
                parent = self.parents[j]
                mat = pose[parent].matrix.inverted() @ m if parent else C @ m
                for prop,vec in xyz(mat).items():
                    channels.setdefault((j,prop),[]).append(vec)
            for j,obj in self.morphs.items():
                keys = obj.data.shape_keys.key_blocks
                channels.setdefault((j,'weights'),[]).append([k.value for k in list(keys)[1:]])
        scene.frame_set(1)
        rig.animation_data.action = None
        out = dict(name=action.name,samplers=[],channels=[])
        time = self.access(np.arange(length+1,dtype='f')/30,bounds=True)
        for (node,prop),rows in channels.items():
            v = np.asarray(rows,dtype='f')
            baseline = 0 if prop=='weights' else np.asarray(self.rest[node][prop])
            if prop=='rotation':
                if v[0]@baseline<0: v[0]*=-1
                for i in range(1,len(v)):
                    if v[i]@v[i-1]<0: v[i]*=-1
            assert np.isfinite(v).all()
            if action.name not in ("Dock.Rest","Headset.On","Headset.Off"):
                assert abs(v[-1]-v[0]).max()<.0002,(action.name,node,prop,v[0],v[-1])
            if abs(v-baseline).max()<2e-6: continue
            values = self.access(v.ravel() if prop=='weights' else v)
            out['channels'].append(dict(sampler=len(out['samplers']),target=dict(node=node,path=prop)))
            out['samplers'].append(dict(input=time,interpolation='LINEAR',output=values))
        print(action.name, length, len(out['channels']),flush=True)
        self.push('animations',out)

    def export(self, folder):
        # В этой сессии только чтение. Сетка уже взята из Basis, для выборки
        # нужны матрицы поз и драйверы, вычисление обводки можно пропустить.
        for obj in bpy.data.objects:
            if obj.type=='MESH':
                for mod in obj.modifiers:
                    mod.show_viewport=False
        self.skeleton()
        extras=[]
        for name,group in portable.ALLOW.items():
            for obj in bpy.data.collections[name].all_objects:
                if obj.type!='MESH': continue
                if group in ('clips','ears','headphones'): extras.append((obj,group))
                else: self.part(obj,group)
        self.part(bpy.data.objects['Basics.Briefs'],'base')
        for name,length in library.LENGTHS.items():
            if name.startswith("Headset."): continue
            self.library_action(bpy.data.actions[name],length)
        self.save(folder/'Naomi-Actions.glb')
        for mesh,delta in self.headset:
            mesh['primitives'][0]['targets']=[dict(POSITION=self.access(delta,target=34962,bounds=True))]
            mesh.update(weights=[0.],extras=dict(targetNames=['Headset.Press']))
        bpy.context.view_layer.layer_collection.children['12 Headphones'].exclude=False
        bpy.context.view_layer.update()
        for obj,group in extras: self.part(obj,group)
        self.library_action(bpy.data.actions['Headset.On'],headset.LENGTH)
        self.library_action(bpy.data.actions["Headset.Off"],headset.LENGTH)
        self.save(folder/'Studio.glb')


if __name__=='__main__':
    mode,path = sys.argv[sys.argv.index('--')+1:]
    directory = Path(path).resolve()
    directory.mkdir(parents=True,exist_ok=True)
    if mode=='prepare':
        prepare(directory/'Naomi-Workshop.blend')
    elif mode=='export':
        assert bpy.context.scene.get('Source.RC5.1')==SOURCE
        LibraryPackage().export(directory)
    else:
        raise ValueError(mode)
