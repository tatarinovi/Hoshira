"""Экспорт конкретного контракта Наоми в GLB. Никакие скрытые слои не обходятся."""
from pathlib import Path
import json
import struct
import sys
import bpy
import numpy as np
from mathutils import Matrix

C=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
ALLOW={'01 Anatomy':'base','02 Features':'face','03 Hair':'hair','10 Eclipse':'eclipse',
       '04 Cat ears':'ears','11 Clips':'clips','12 Headphones':'headphones'}
TYPE={'f':5126,'B':5121,'H':5123,'I':5125}
DIMS={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4',16:'MAT4'}


def data(seq,prop,count,dtype='f'):
    result=np.empty((len(seq),count),dtype=dtype)
    seq.foreach_get(prop,result.ravel())
    return result


def xyz(mat):
    t,q,s=mat.decompose()
    return dict(translation=list(t),rotation=[q.x,q.y,q.z,q.w],scale=list(s))


class Package:
    def __init__(self):
        self.bin=bytearray()
        self.doc=dict(asset={'version':'2.0','generator':'Naomi atelier / 1.0'},scene=0,
                      scenes=[{'name':'Naomi Eclipse','nodes':[]}],meshes=[],materials=[],nodes=[],
                      accessors=[],bufferViews=[],skins=[],animations=[],extensionsUsed=['KHR_materials_unlit'])
        self.materials={}
        self.morphs={}
        self.headset=[]
        self.rig=bpy.data.objects['NaomiRig']
        self.bones=[b for b in self.rig.data.bones if b.use_deform or b.name in
                    ('Root','Hips','Spine','Chest','Head','Neck','Jaw','Eye.L','Eye.R')]
        # Старые индексы JOINTS_0 остаются стабильными после расширения причёски.
        sys.path.insert(0,str(Path(__file__).resolve().parent/'hair'))
        from locks import BRANCHES
        extra={'Hair.'+name for name in BRANCHES}
        self.bones.sort(key=lambda bone:bone.name in extra)
        self.ids={b.name:i for i,b in enumerate(self.bones)}

    def push(self,key,item):
        self.doc[key].append(item)
        return len(self.doc[key])-1

    def access(self,a,kind='f',target=None,bounds=False,normalized=False):
        a=np.asarray(a,dtype=kind)
        assert a.size and np.isfinite(a).all()
        size=a.shape[1] if a.ndim==2 else 1
        view=dict(buffer=0,byteOffset=len(self.bin),byteLength=a.nbytes)
        if target:
            view['target']=target
        self.bin.extend(a.tobytes())
        self.bin.extend(b'\0'*(-len(self.bin)%4))
        entry=dict(componentType=TYPE[kind],type=DIMS[size],count=len(a),bufferView=self.push('bufferViews',view))
        if normalized:
            entry['normalized']=True
        if bounds:
            entry.update(min=a.reshape(-1,size).min(axis=0).tolist(),max=a.reshape(-1,size).max(axis=0).tolist())
        return self.push('accessors',entry)

    def skeleton(self):
        assert self.rig.matrix_world.is_identity
        self.parents=[]
        inverse=[]
        self.rest=[]
        for b in self.bones:
            parent=b.parent
            while parent and parent.name not in self.ids:
                parent=parent.parent
            self.parents.append(parent.name if parent else None)
            absolute=C@b.matrix_local
            bind=absolute if not parent else parent.matrix_local.inverted()@b.matrix_local
            transform=xyz(bind)
            self.rest.append(transform)
            self.push('nodes',dict(name=b.name,**transform))
            inverse.append(np.asarray(absolute.inverted()).T.flatten())
        for i,p in enumerate(self.parents):
            if p:
                self.doc['nodes'][self.ids[p]].setdefault('children',[]).append(i)
            else:
                self.doc['scenes'][0]['nodes'].append(i)
        assert self.doc['scenes'][0]['nodes']==[self.ids['Root']],self.doc['scenes']
        self.push('skins',dict(name='NaomiRig',joints=list(range(len(self.bones))),
                  skeleton=self.ids['Root'],inverseBindMatrices=self.access(inverse)))

    def skin(self,obj):
        n=len(obj.data.vertices)
        indices={g.index:self.ids[g.name] for g in obj.vertex_groups if g.name in self.ids and
                 self.rig.data.bones[g.name].use_deform}
        joints=np.zeros((n,4),'H')
        weights=np.zeros((n,4),'f')
        for v in obj.data.vertices:
            pairs=[(indices[g.group],g.weight) for g in v.groups if g.group in indices and g.weight>1e-7]
            assert 0<len(pairs)<=4,(obj.name,v.index,pairs)
            for i,(j,w) in enumerate(pairs):
                joints[v.index,i],weights[v.index,i]=j,w
        weights/=weights.sum(axis=1,keepdims=True)
        return joints,weights

    def part(self,obj,group):
        me=obj.data
        assert not obj.name.startswith(('Detail.','Fit.'))
        assert any(m.type=='ARMATURE' and m.object==self.rig for m in obj.modifiers),obj.name
        me.calc_loop_triangles()
        transform=np.asarray(C@obj.matrix_world)
        r=transform[:3,:3]
        verts=data(me.vertices,'co',3)
        if me.shape_keys:
            assert np.array_equal(verts,data(me.shape_keys.reference_key.data,'co',3))
        clearance=me.shape_keys and me.shape_keys.key_blocks.get('Collar.Clearance')
        if clearance:
            # Смещение под воротник постоянно во всех вариантах Eclipse.
            assert group=='hair' and len(me.shape_keys.key_blocks)==2 and clearance.value==1
            verts=data(clearance.data,'co',3)
        pos=verts@r.T+transform[:3,3]
        normal=data(me.vertices,'normal',3)@np.linalg.inv(r)
        norm=np.linalg.norm(normal,axis=1)
        normal[norm<1e-8]=(0,1,0)
        normal/=np.linalg.norm(normal,axis=1)[:,None]
        col=me.color_attributes.get('Pigment')
        assert col and col.domain=='POINT',obj.name
        tint=data(col.data,'color',4)
        # Отдельная вершина на каждом шве UV. Порядок морфов синхронный.
        corners=data(me.loops,'vertex_index',1,'i').ravel()
        assert me.uv_layers.active,obj.name
        uv=data(me.uv_layers.active.data,'uv',2)
        uv[:,1]=1-uv[:,1]
        key=np.column_stack([corners,uv.view('i')]).astype('i')
        _,first,back=np.unique(key,axis=0,return_index=True,return_inverse=True)
        ids=corners[first]
        tri=back.ravel()[data(me.loop_triangles,'loops',3,'i')]
        if np.linalg.det(r)<0:
            tri=tri[:,::-1]
        joints,weights=self.skin(obj)
        def vertex(a,fmt='f',**kw):
            return self.access(a[ids],fmt,34962,**kw)
        attr=dict(POSITION=vertex(pos,bounds=True),NORMAL=vertex(normal),
                  TEXCOORD_0=self.access(uv[first],target=34962),
                  JOINTS_0=vertex(joints,'H'),WEIGHTS_0=vertex(weights),
                  COLOR_0=vertex(np.rint(tint.clip(0,1)*65535),'H',normalized=True))
        name=me.materials[0].name
        alpha=bool((tint[:,3]<.9999).any())
        if (name,alpha) not in self.materials:
            self.materials[name,alpha]=self.push('materials',dict(name=name,doubleSided=True,
                alphaMode='BLEND' if alpha else 'OPAQUE',extensions={'KHR_materials_unlit':{}},
                pbrMetallicRoughness=dict(baseColorFactor=[1,1,1,1],metallicFactor=0,roughnessFactor=1)))
        p=dict(attributes=attr,material=self.materials[name,alpha],
               indices=self.access(tri.flatten(),'I' if len(ids)>65535 else 'H',34963))
        mesh=dict(name=obj.name,primitives=[p])
        if group=='hair' and me.shape_keys and 'Headset.Press' in me.shape_keys.key_blocks:
            # Это состояние аксессуара, а не дорожка Action. В GLB без наушников
            # лишние данные не нужны. Запишем дельты только в комплект просмотра.
            assert len(me.shape_keys.key_blocks)==2
            block=me.shape_keys.key_blocks['Headset.Press']
            delta=data(block.data,'co',3)-verts
            self.headset.append((mesh,(delta@r.T)[ids]))
        elif me.shape_keys and not clearance and len(me.shape_keys.key_blocks)>1:
            names=[]
            p['targets']=[]
            for block in list(me.shape_keys.key_blocks)[1:]:
                d=data(block.data,'co',3)-data(block.relative_key.data,'co',3)
                if block.vertex_group:
                    vg=obj.vertex_groups[block.vertex_group]
                    d*=np.array([next((g.weight for g in v.groups if g.group==vg.index),0) for v in me.vertices])[:,None]
                names.append(block.name)
                p['targets'].append(dict(POSITION=vertex(d@r.T,bounds=True)))
            mesh.update(weights=[0.]*len(names),extras={'targetNames':names})
        node=self.push('nodes',dict(mesh=self.push('meshes',mesh),skin=0,name=obj.name,
                                    extras={'group':group,'kind':obj.get('kind','cloth')}))
        self.doc['scenes'][0]['nodes'].append(node)
        if 'targets' in p:
            self.morphs[node]=obj

    def clip(self,action):
        scene=bpy.context.scene
        rig=self.rig
        rig.animation_data_create().action=action
        if len(action.slots):
            rig.animation_data.action_slot=action.slots[0]
        frames=range(1,182)
        curves={}
        for f in frames:
            scene.frame_set(f)
            pose=rig.pose.bones
            for i,b in enumerate(self.bones):
                par=self.parents[i]
                mat=pose[b.name].matrix
                values=xyz(pose[par].matrix.inverted()@mat if par else C@mat)
                for key,value in values.items():
                    curves.setdefault((i,key),[]).append(value)
            for i,o in self.morphs.items():
                curves.setdefault((i,'weights'),[]).append([k.value for k in list(o.data.shape_keys.key_blocks)[1:]])
        anim=dict(name=action.name,samplers=[],channels=[])
        times=self.access((np.arange(len(frames))/30).astype('f'),bounds=True)
        for (node,key),vals in curves.items():
            a=np.array(vals,'f')
            if key=='rotation':
                for i in range(1,len(a)):
                    if a[i]@a[i-1]<0:
                        a[i]*=-1
            baseline=0 if key=='weights' else np.array(self.rest[node][key])
            if key=='rotation' and baseline@a[0]<0:
                a*=-1
            if np.max(abs(a-baseline))<2e-6:
                continue
            accessor=self.access(a.ravel() if key=='weights' else a)
            anim['channels'].append(dict(sampler=len(anim['samplers']),target=dict(node=node,path=key)))
            anim['samplers'].append(dict(input=times,interpolation='LINEAR',output=accessor))
        assert anim['channels'],action.name
        self.push('animations',anim)
        print(action.name,len(anim['channels']),'каналов',flush=True)
        scene.frame_set(1)
        rig.animation_data.action=None

    def write(self,out,studio=None):
        self.skeleton()
        optional=[]
        for name,category in ALLOW.items():
            if name in bpy.data.collections:
                for ob in bpy.data.collections[name].all_objects:
                    if ob.type=='MESH':
                        if category in ('ears','clips','headphones'):
                            optional.append((ob,category))
                        else:
                            self.part(ob,category)
        print(len(self.doc['meshes']),'мешей',len(self.bones),'костей',flush=True)
        for act in sorted(bpy.data.actions,key=lambda a:a.name):
            if act.name.startswith('QC.'):
                self.clip(act)
        if not self.doc['animations']:
            self.doc.pop('animations')
        self.save(out)
        if studio is not None:
            for mesh,delta in self.headset:
                mesh['primitives'][0]['targets']=[dict(POSITION=self.access(delta,target=34962,bounds=True))]
                mesh.update(weights=[0.],extras=dict(targetNames=['Headset.Press']))
            for ob,category in optional:
                assert not ob.data.shape_keys
                self.part(ob,category)
            self.save(studio)

    def save(self,out):
        self.doc['buffers']=[dict(byteLength=len(self.bin))]
        payload=json.dumps(self.doc,ensure_ascii=False,separators=(',',':'),allow_nan=False).encode()
        payload+=b' '*(-len(payload)%4)
        out.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(payload)+len(self.bin),len(payload),b'JSON')+
                        payload+struct.pack('<I4s',len(self.bin),b'BIN\0')+self.bin)


if __name__=='__main__':
    Package().write(*map(Path,sys.argv[sys.argv.index('--')+1:]))
