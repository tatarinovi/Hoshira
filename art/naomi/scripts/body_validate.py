"""Проверить контрольные материалы и контейнеры после повторного импорта."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
import base64
import numpy as np
from PIL import Image

out=Path(sys.argv[1])
review=out/'review'
def digest(f):
    return hashlib.sha256(f.read_bytes()).hexdigest()


def video(mp4):
    meta=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(mp4)]))
    stream,=meta['streams']
    assert stream['codec_name']=='h264' and stream['avg_frame_rate']=='30/1'
    assert float(stream['duration'])==6 and int(stream['nb_frames'])==180
    assert (stream['width'],stream['height'])==(720,1200)
    # Проверяем последовательность прямо из передаваемого MP4.
    result=subprocess.check_output(['ffmpeg','-v','error','-nostdin','-threads','3','-i',str(mp4),
                                    '-vf','scale=180:300','-f','rawvideo','-pix_fmt','rgb24','-'])
    v=np.frombuffer(result,np.uint8).reshape(180,300,180,3)
    assert len({hashlib.sha256(row.tobytes()).digest() for row in v})==180
    err=np.abs(np.roll(v,1,axis=0).astype('i2')-v).mean(axis=(1,2,3))
    assert err[0]<=np.max(err[1:])*1.12
    return dict(frames=len(v),seconds=6,fps=30,height=1200,width=720,last_to_first=float(err[0]),
                within=[float(min(err[1:])),float(max(err[1:]))],sha256=digest(mp4))


def main():
    validate=json.loads((review/'audit.json').read_text())
    assert validate['ok']
    assert not any(v['count'] for v in validate['fit_contacts'].values())
    check=json.loads((review/'imports'/'inspection.json').read_text())
    assert len(check['imports'])==2
    preview=(out/'preview.html').read_bytes()
    assert base64.b64encode((out/'Naomi-body-ears.glb').read_bytes()) in preview
    report=dict(master=digest(out/'master.blend'),imports=check['imports'])
    assert not json.loads((review/'delta.json').read_text())['errors']
    for name in ('joints_01', 'joints'):
        audit=json.loads((review/(name+'.json')).read_text())
        assert len(audit['sections'])==28 and not audit['errors']
        assert not audit['rig']['skin_armature_modifiers']
    stats=audit['support']
    assert stats['forefoot_both_on_plane'] and stats['heel_both_on_plane']
    assert all(stats[side]['Toe'+str(n)]['on_plane'] for n in range(1,6) for side in ('.L','.R'))
    report['joint_regions']=len(audit['sections'])
    report['before_pairs']=0
    for file in (review/'before').glob('*.png'):
        with Image.open(file) as before, Image.open(review/'raw'/file.name) as after:
            assert before.size==after.size
        report['before_pairs']+=1
    assert report['before_pairs']==79
    if (out/'Naomi-body-360.mp4').is_file():
        report['video']=video(out/'Naomi-body-360.mp4')
    png=list(review.rglob('*.png'))
    for path in png:
        with Image.open(path) as im:
            im.verify()
    report['png']=len(png)
    for k in ('clay','color','desk'):
        paths=sorted((review/'raw').glob(k+'_*.png'))
        assert len(paths)==8
        measures=[]
        for path in paths:
            with Image.open(path) as im:
                p=np.asarray(im,dtype=int)
            mask=np.max(abs(p-p[0,0]),axis=2)>30
            y,x=np.where(mask)
            assert x.min()>0 and x.max()<im.width-1 and y.min()>0 and y.max()<im.height-1,path
            measures.append(int(y.max()-y.min()+1))
        report[k]=dict(views=len(paths),heights=measures)
    print(report)
    (review/'verification.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':
    main()
