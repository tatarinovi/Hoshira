"""Сборка гардероба из приватной копии студии. Запускается через Blender."""
import hashlib
import importlib
import json
from pathlib import Path
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from master import portable, stage
from studio.build import LibraryPackage, SOURCE
from studio.motion.library import LENGTHS

GARMENTS = {'Nova': '13 Nova', 'Lunaria': '14 Lunaria', 'Afterglow': '15 Afterglow'}


def build(directory, variant):
    target = directory / (variant + '.blend')
    assert not target.exists()
    target.parent.mkdir(parents=True,exist_ok=True)
    before = set(bpy.data.objects)
    clips = set(bpy.data.actions)
    rig = stage.RIG
    items = list(GARMENTS) if variant=='Naomi-Wardrobe' else [variant]
    for item in items:
        module = importlib.import_module('studio.wardrobe.' + item.lower() + '.outfit')
        group = module.build(rig)
        if item == "Nova" and "Skirt.Compress" in rig:
            from studio.wardrobe import settle
            settle.fit(rig, group)
        assert group.name == GARMENTS[item] and len(group.objects)
        assert len(group.objects)==len(set(o.data for o in group.objects))
        for obj in group.objects:
            assert obj.name.startswith(item+'.') and obj not in before
            assert obj.type == 'MESH' and obj.data.uv_layers.active and obj.data.materials
            assert obj.data.users==1 and not (item=='Nova' and 'short' in obj.name.lower())
            assert any(m.type=='ARMATURE' and m.object==rig for m in obj.modifiers)
        before.update(group.objects)
        print(item,len(group.objects),'мешей',flush=True)
    if variant == 'Naomi-Wardrobe':
        # Копируется только исходная майка с UV и весами, никаких других
        # объектов примерки в разрешённый список экспорта не добавляется.
        fitted = bpy.data.objects['Fit.Top']
        tank = fitted.copy()
        tank.data = fitted.data.copy()
        tank.name = tank.data.name = 'Basics.Top'
        tank['kind'] = 'Basics.Jersey'
        tank.data.materials[0] = bpy.data.materials['Basics • Plum']
        base = bpy.data.collections.new('18 Base outfit')
        stage.SC.collection.children.link(base)
        base.objects.link(tank)
        assert tank.parent==rig and tank.data.uv_layers.active
        before.add(tank)
    assert set(bpy.data.objects)==before and set(bpy.data.actions)==clips
    for layer in stage.SC.view_layers:
        layers=layer.layer_collection.children
        for item in items:
            layers[GARMENTS[item]].exclude = layer!=stage.MAIN or variant!=item
        if '18 Base outfit' in layers:
            layers['18 Base outfit'].exclude = True
        if layer==stage.MAIN:
            layers['10 Eclipse'].exclude=variant!='Naomi-Wardrobe'
        layer.update()
    stage.SC['Wardrobe.Selected'] = variant if variant in GARMENTS else 'Eclipse'
    stage.SC['Wardrobe.Collections'] = json.dumps({k:GARMENTS[k] for k in items})
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(target),compress=True)
    target.chmod(0o600)


def stills(directory):
    stage.setup()
    stage.pose(None,1)
    assert stage.MAIN.layer_collection.children['10 Eclipse'].exclude
    for a in (0,-45,-90,180):
        stage.shot(directory / ('view-%03d.png'%abs(a)),a,(0,0,-.695),1.868,780,1300,8)


class WardrobePackage(LibraryPackage):
    def textures(self):
        self.doc['images']=[]
        self.doc['textures']=[]
        for label in ('Color','Normal'):
            im=bpy.data.images['Afterglow.Knit.'+label]
            data=bytes(im.packed_file.data)
            assert data.startswith(b'\x89PNG')
            view=self.push('bufferViews',dict(buffer=0,byteOffset=len(self.bin),byteLength=len(data)))
            self.bin.extend(data)
            self.bin.extend(b'\0'*(-len(self.bin)%4))
            image=self.push('images',dict(mimeType='image/png',bufferView=view,name=im.name))
            self.push('textures',dict(source=image))

    def write_catalogue(self,directory):
        for group in [*GARMENTS.values(),'04 Cat ears','11 Clips','12 Headphones']:
            stage.MAIN.layer_collection.children[group].exclude=False
        for obj in bpy.data.objects:
            if obj.type=='MESH':
                for mod in obj.modifiers:
                    mod.show_viewport=False
        stage.MAIN.update()
        self.skeleton()
        for name,group in portable.ALLOW.items():
            for obj in bpy.data.collections[name].all_objects:
                if obj.type=='MESH':
                    self.part(obj,group)
        for mesh,delta in self.headset:
            mesh['primitives'][0]['targets']=[dict(POSITION=self.access(delta,target=34962,bounds=True))]
            mesh.update(weights=[0.],extras=dict(targetNames=['Headset.Press']))
        self.part(bpy.data.objects['Basics.Briefs'],'base')
        self.part(bpy.data.objects['Basics.Top'],'basic')
        self.textures()
        counts={}
        for item,collection in GARMENTS.items():
            group=bpy.data.collections[collection]
            counts[item]=len(group.objects)
            for obj in group.objects:
                self.part(obj,item.lower())
                node=self.doc['nodes'][-1]
                for tag in ('accent','knit','accessory'):
                    if obj.get(tag): node['extras'][tag]=True
                if obj.get('knit'):
                    p=self.doc['meshes'][node['mesh']]['primitives'][0]
                    mat=self.doc['materials'][p['material']]
                    mat['pbrMetallicRoughness']['baseColorTexture']={'index':0}
                    mat['normalTexture']={'index':1,'scale':.5}
        for name,length in LENGTHS.items():
            self.library_action(bpy.data.actions[name],length)
        # В обычном просмотрщике открывается только Eclipse. Студия использует
        # все узлы и переключает видимость групп без повторного импорта.
        primary=self.doc['scenes'][0]
        def visible(i):
            return self.doc['nodes'][i].get('extras',{}).get('group') in (None,'base','face','hair','eclipse')
        primary['nodes']=[i for i in primary['nodes'] if visible(i)]
        out=directory/'Wardrobe.glb'
        assert len(self.doc['meshes'])==165+sum(counts.values())
        self.save(out)
        print(out,counts,hashlib.sha256(out.read_bytes()).hexdigest())


if __name__=='__main__':
    command,folder,*args=sys.argv[sys.argv.index('--')+1:]
    directory=Path(folder).resolve()
    assert stage.SC.get('Source.RC5.1')==SOURCE and set(LENGTHS)<=set(bpy.data.actions.keys())
    assert len([o for o in bpy.data.objects if o.type=='ARMATURE'])==1
    assert stage.MAIN.layer_collection.children['08 Anatomy detail'].exclude
    bpy.context.window.view_layer=stage.MAIN
    if command=='build':
        build(directory,*args)
    elif command=='render':
        stills(directory)
    elif command=='export':
        WardrobePackage().write_catalogue(directory)
    else:
        raise ValueError(command)
