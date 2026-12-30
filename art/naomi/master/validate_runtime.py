"""Сверка картинок браузера и контроль встроенного GLB без сети."""
from pathlib import Path
import base64
import hashlib
import json
import sys
import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
OUT=HERE/'review'
folder=Path(sys.argv[1])
data=json.loads((folder/'check.json').read_text())
assert data['ok'] and not data['external'] and not data['errors'] and not data['glErrors']
asset=(OUT/'raw'/'Studio.glb').read_bytes()
assert base64.b64encode(asset) in (HERE/'Naomi.html').read_bytes()
def shot(key):
    return np.asarray(Image.open(folder/(key+'.png')).convert('RGB'))
counts={}
for name in ('ears','clips','headphones','all','restored','Face','Hair','Voice','Body'):
    source='start' if name=='Body' else 'portrait'
    # Сравниваем только окно персонажа, без кнопок и полосы времени.
    a,b=shot(source)[95:-172],shot(name)[95:-172]
    counts[name]=int((a!=b).any(axis=2).sum())
    if name=='restored':
        assert counts[name]==0
    else:
        assert counts[name]>100,name
for name in ('Snap','Step'):
    a,b,c=(shot(name+suffix)[95:-172] for suffix in ('','Off','Return'))
    assert np.array_equal(a,c),name
    counts[name]=int((a!=b).any(axis=2).sum())
    assert counts[name]>100,name
data.update(glb_sha256=hashlib.sha256(asset).hexdigest(),changed_pixels=counts)
(OUT/'viewer.json').write_text(json.dumps(data,indent=2)+'\n')
print(counts)
