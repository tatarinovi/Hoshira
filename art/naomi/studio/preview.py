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
        ('layout(std140)', 'layout(location=5) in vec2 uv;\nout vec2 st; out vec3 eyeSpace; uniform bool recolor;\nlayout(std140)'),
        ("'WEIGHTS_0'].forEach", "'WEIGHTS_0','TEXCOORD_0'].forEach"),
        ('in vec4 C;', 'in vec4 C; in vec2 st; in vec3 eyeSpace; uniform bool knit; uniform sampler2D fabric,relief;'),
        ('vec3 rgb = C.rgb;', 'vec3 rgb = C.rgb; if (knit) rgb *= texture(fabric, st).rgb;'),
        ('float light = dot(', """if (knit) {
            vec3 dp1=dFdx(eyeSpace), dp2=dFdy(eyeSpace);
            vec2 a=dFdx(st), b=dFdy(st);
            vec3 tx=cross(dp2,n), ty=cross(n,dp1);
            vec3 t=tx*a.x+ty*b.x, bit=tx*a.y+ty*b.y;
            float inv=inversesqrt(max(1.e-18,max(dot(t,t),dot(bit,bit))));
            vec3 bump=texture(relief,st).rgb*2.-1.;
            n=normalize(n+.51*inv*(t*bump.x-bit*bump.y));
        }
        float light = dot("""),
        ('draws.push({vao,group,', 'draws.push({vao,group,meta:node.extras,'),
        ('C = color;',  '''C = color; st=uv; eyeSpace=p;
    if(recolor || (color.b > .35 && color.r > .32 && color.g < color.r*.62))
        C.rgb = min(vec3(1.),color.rgb * accent);'''),
        ("'retreat','lit','skin'", "'retreat','lit','skin','accent','anchor','knit','fabric','relief','recolor'"),
        ('function pose(clip,time,headphones,moving)', 'function pose(clip,time,headphones,moving,overlay,adjust)'),
        ('gl.bufferSubData(gl.UNIFORM_BUFFER,0,palette);', '''if (adjust) adjust(time*30);
        gl.bufferSubData(gl.UNIFORM_BUFFER,0,palette);'''),
        ('if (changed || headphones!==lastPress) {', '''if (overlay) overlay();
        if (overlay || changed || headphones!==lastPress) {'''),
        ('return {draws,clips,pose,uniforms,hair};','return {draws,clips,pose,uniforms,hair,states,file,bytes,length};'),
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
    assert all(node['extras']['group'] in {'face','base','hair','eclipse','clips','headphones','ears','nova','lunaria','afterglow','basic'}
               for node in model['nodes'] if 'mesh' in node)
    assert not any(word in data[20:20+n] for word in [b'Detail.',b'08 Anatomy',b'Fit.'])
    assert not any('uri' in b for b in model['buffers'])
    scripts=[engine()]
    for part in ['space','behavior','dialogue','wardrobe']:
        scripts.append((HERE/part/(part+'.js')).read_text())
    scripts.append((HERE/'behavior/headset.js').read_text())
    scripts.append((HERE/'motion/barefoot.js').read_text())
    scripts.append((HERE/'ui/app.js').read_text())
    page=(HERE/'ui/template.html').read_text()
    page=page.replace('/*THEME*/',(HERE/'ui/theme.css').read_text())
    page=page.replace('/*CODE*/','\n;\n'.join(scripts)).replace('__STUDIO__',base64.b64encode(data).decode('ascii'))
    dest.write_text(page,encoding='utf-8')


if __name__=='__main__':
    assemble(*map(Path,sys.argv[1:]))
