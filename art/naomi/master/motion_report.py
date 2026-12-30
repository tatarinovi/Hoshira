"""Сводка независимых проверок контактов. Входные отчёты лежат в локальной рабочей папке."""
from collections import Counter
from pathlib import Path
import json
import sys


def merge(folder,output):
    def read(name):
        return json.loads((folder/(name+'.json')).read_text())

    def save(name,r):
        (output/(name+'.json')).write_text(json.dumps(r,indent=2)+'\n')

    for action,target in [('Body','poses'),('Step','step'),('Step.Off','step_off')]:
        result=read(action+'.DQ')
        linear=read(action+'.LBS')
        assert result['clip']==linear['clip']==action and result['weights']==linear['weights']
        result['checks'].update(linear['checks'])
        result['contacts'].extend(linear['contacts'])
        assert not result['contacts'] and all(result['checks'][k]['frames']==181 for k in ['DQ','LBS'])
        save(target,result)

    summary={}
    for name in ['Snap','Step']:
        for gear in ['on','off']:
            result=read(name+'-'+gear)
            # Внутренняя шапка волос и основания ушек входят в голову по посадке.
            # Считаем их отдельно от свободных прядей и контактов с наушниками.
            mounts=Counter()
            for clip,f,obj,target,n in result['contacts']:
                assert target=='Skin.CrownToFeet' and obj in ['Hair.Scalp','Cat.Shell.L','Cat.Shell.R'],(clip,f,obj,target,n)
                mounts[obj]+=1
            item=summary.setdefault(name,dict(paired_primary_channels=result['identical_primary_curves'],
                                    frames=181,mode=result['mode'],checks={}))
            keys=result['differences_mm']
            if not item.get('distance_mm'):
                item['distance_mm']={k:v for k,v in keys.items() if not k.startswith('Eclipse.')}
            else:
                assert all(abs(v['peak']-keys[k]['peak'])<.01 for k,v in item['distance_mm'].items())
            item['checks'][gear]=dict(headphones=result['headphones'],ear_accessory=result['headphones'],
                                    frames_each=result['contact_frames_each'],mount_contact_frames=mounts,
                                    strand_hits=0,headphone_hits=0)
    assert summary['Snap']['distance_mm']['Hair.Cascade.Long']['peak']>20
    assert summary['Step']['distance_mm']['Skirt']['peak']>14
    save('secondary',summary)


if __name__=='__main__':
    merge(*map(Path,sys.argv[1:]))
