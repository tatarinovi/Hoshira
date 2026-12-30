"""Локальная поставка сцены с исходниками. Ни кеши, ни установленные инструменты не нужны."""
from pathlib import Path
import hashlib
import sys
from zipfile import ZipFile, ZIP_DEFLATED

NAMES=['body_archive.py','body_audit.py','body_capture.sh','body_render.py','body_sheets.py',
       'body_validate.py','check.py','encode.sh','export.py','extremities.py','figure.py',
       'finish.py','fitting.py','lower.py','make_body.sh','render.py','studio.py','thorax.py','viewer.py',
       'feet.py','hands.py','joints.py','body_delta.py']


def sha(data):
    return hashlib.sha256(data).hexdigest()


def pack(root,refs,destination):
    files=[root/'checkpoints/06/master.blend',root/'checkpoints/body01/master.blend']
    files.extend(root/'scripts'/f for f in NAMES)
    files.extend(root/'body'/s for s in ('README.md','master.blend','Naomi-body.glb','Naomi-body-ears.glb',
                                          'preview.html','Naomi-body-360.mp4'))
    for suffix in ('png','json'):
        files.extend(sorted((root/'body/review').rglob('*.'+suffix)))
    members={str(f.relative_to(root)):f for f in files}
    for name in ('base.png','rig.png','body.png'):
        if (refs/name).is_file():
            members['references/'+name]=refs/name
    assert all(f.is_file() and not f.is_symlink() for f in members.values())
    changes=(root/'journal.md').read_text().split('## Тело 01')[0]
    manifest={'journal.md':sha(changes.encode())}
    with ZipFile(destination,'x',ZIP_DEFLATED,compresslevel=5) as archive:
        archive.writestr('journal.md',changes)
        for name,f in members.items():
            manifest[name]=sha(f.read_bytes())
            archive.write(f,name)
        archive.writestr('SHA256SUMS',''.join(f'{v}  {n}\n' for n,v in manifest.items()))
    with ZipFile(destination) as archive:
        assert archive.testzip() is None
        assert len(archive.namelist())==len(manifest)+1
        for name,value in manifest.items():
            assert sha(archive.read(name))==value
    print(len(manifest),'проверенных файлов',destination.stat().st_size,sha(destination.read_bytes()))


if __name__=='__main__':
    base=Path(__file__).resolve().parents[1]
    pack(base,Path(sys.argv[1]),Path(sys.argv[2]))
