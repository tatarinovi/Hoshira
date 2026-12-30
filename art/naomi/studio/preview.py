"""Автономная сборка. В HTML нет сетевых адресов, доступа к shell или ключам."""
from pathlib import Path
import base64
import json
import struct
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from master.runtime.viewer import PAGE


def engine():
    # Включаем в сборку тот же локальный движок, что и в утверждённом RC5.
    # Контроль точек расширения не даёт незаметно выпустить сломанную сборку.
    src = PAGE.split('<script>\n',1)[1].split('function start(data)',1)[0]
    changes = [
        # В ANGLE/GL при аппаратном MSAA один и тот же статичный кадр иногда
        # терял заливку. Студия использует буфер увеличенного разрешения.
        ('antialias:true,preserveDrawingBuffer:true','antialias:false,preserveDrawingBuffer:true'),
        ('uniform float center, outline, retreat;', 'uniform float center, outline, retreat;\nuniform vec3 accent;\nuniform vec2 anchor;'),
        ('p.y -= center;', 'p.y -= center; p.xz -= anchor;'),
        ('C = color;', '''C = color;
    if(color.b > .35 && color.r > .32 && color.g < color.r*.62)
        C.rgb = min(vec3(1.),color.rgb * accent);'''),
        ("'retreat','lit','skin'", "'retreat','lit','skin','accent','anchor'"),
        ('function pose(clip,time,headphones,moving)', 'function pose(clip,time,headphones,moving,overlay)'),
        ('if (changed || headphones!==lastPress) {', '''if (overlay) overlay();
        if (overlay || changed || headphones!==lastPress) {'''),
        ('return {draws,clips,pose,uniforms,hair};','return {draws,clips,pose,uniforms,hair,states,file};'),
    ]
    for mark,replacement in changes:
        if src.count(mark)!=1: raise ValueError('Изменился движок RC5, проверьте '+mark)
        src=src.replace(mark,replacement)
    return src


def assemble(path,dest):
    data=path.read_bytes()
    magic,version,size,n,kind=struct.unpack_from('<4sIII4s',data)
    assert (magic,version,size,kind)==(b'glTF',2,len(data),b'JSON')
    model=json.loads(data[20:20+n])
    assert len(model['skins'])==1
    assert all(node['extras']['group'] in {'face','base','hair','eclipse','clips','headphones','ears'}
               for node in model['nodes'] if 'mesh' in node)
    assert not any(word in data[20:20+n] for word in [b'Detail.',b'08 Anatomy',b'Fit.'])
    assert not any('uri' in b for b in model['buffers'])
    scripts=[engine()]
    for part in ['space','behavior','dialogue','wardrobe']:
        scripts.append((HERE/part/(part+'.js')).read_text())
    scripts.append((HERE/'ui/app.js').read_text())
    page=(HERE/'ui/template.html').read_text()
    page=page.replace('/*THEME*/',(HERE/'ui/theme.css').read_text())
    page=page.replace('/*CODE*/','\n;\n'.join(scripts)).replace('__STUDIO__',base64.b64encode(data).decode('ascii'))
    dest.write_text(page,encoding='utf-8')


if __name__=='__main__':
    assemble(*map(Path,sys.argv[1:]))
