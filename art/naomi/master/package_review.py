"""Упаковка по явному списку файлов. Приватная сцена остаётся на рабочем компьютере."""
from pathlib import Path
import hashlib
import json
import subprocess
import zipfile
import platform
import datetime
import numpy
import PIL

ROOT=Path(__file__).resolve().parent
REVIEW=ROOT/'review'
SKILL=Path.home()/'.codex/skills/blender-anime-reconstruction'
SOURCE=ROOT.parent/'natural/master.blend'


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def report(name):
    return json.loads((REVIEW/(name+'.json')).read_text())


def videos():
    result={}
    for mode in ('Snap','Step','Hem','Gear'):
        src=REVIEW/(mode+'.mp4')
        frames=subprocess.check_output(['ffmpeg','-v','error','-xerror','-i',str(src),
                                        '-map','0:v:0','-f','framemd5','-'],text=True)
        frames=[s.split(',')[-1].strip() for s in frames.splitlines() if not s.startswith('#')]
        info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries',
             'stream=codec_type,codec_name,width,height,r_frame_rate,duration','-of','json',str(src)]))
        stream,=info['streams']
        assert stream['codec_name']=='h264' and stream['r_frame_rate']=='30/1' and float(stream['duration'])==6
        assert len(frames)==180 and len(set(frames))>175
        result[mode]=dict(**stream,frames=len(frames),unique_frames=len(set(frames)),sha256=sha(src))
    (REVIEW/'clips.json').write_text(json.dumps(result,indent=2)+'\n')


def main():
    videos()
    base,studio,identity=map(report,['glb','studio','identity'])
    master=ROOT/'Naomi_Master.blend'
    assert identity['sha256']==sha(master) and identity['equal_coordinates']==60345
    assert identity['content_match'] and not identity['base_mesh_deltas'] and not identity['mismatch']
    assert sha(SOURCE)==report('approved')['sha256']
    assert all(sha(ROOT.parent/'checkpoints'/folder/'master.blend')==identity[k]
               for folder,k in [('06','head06'),('body02','body02')])
    assert not base['private_layer'] and not studio['private_layer']
    assert set(base['by_group'])=={'base','face','hair','eclipse'}
    assert set(studio['by_group'])==set(base['by_group'])|{'clips','ears','headphones'}
    assert base['sha256']==sha(ROOT/'Naomi.glb')
    assert studio['sha256']==sha(REVIEW/'raw/Studio.glb')==report('viewer')['glb_sha256']
    assert not report('poses')['contacts'] and all(report('poses')['checks'][m]['frames']==181 for m in ('DQ','LBS'))
    assert all(not row['self_contacts'] and not row['eclipse'] for row in report('reach'))
    assert not report('controls')['headband_ear_contacts']
    assert report('controls')['morphs']==studio['morphs']==base['morphs']+report('controls')['headset_morphs']
    assert all(not row['skin_contacts'] for row in report('headphones')['motion'].values())
    assert report('motion_rc5')['ok'] and not report('motion_rc5')['idle']['draws']
    for key in ('step','step_off'):
        test=report(key)
        assert not test['contacts'] and all(test['checks'][m]['frames']==181 for m in ('DQ','LBS'))
    for clip in report('secondary').values():
        assert clip['frames']==181 and all(not row['strand_hits'] and not row['headphone_hits']
                                           for row in clip['checks'].values())
    assert report('controls')['headset_morphs']==45 and identity['bones']==92
    assert base['joints']==studio['joints']==84 and len(identity['actions'])==8
    assert sha(ROOT/'checkpoints/RC4.blend')=='90736cd2b97d3a98ba6b94aaef3e6ccfc706cfed38ba14d7190fee20160b2096'
    assert all(not report(name)['errors'] and report(name)['gl_error']==0 for name in ('runtime_off','runtime'))
    # Старые сравнения с RC4 и видео RC5 остаются в исходном архиве.
    assert identity['groups']['10 Eclipse']==base['by_group']['eclipse']==49
    pics=['start','Body','Step','Snap','Face','all']
    files=[ROOT/'Naomi.glb',ROOT/'Naomi.html']+[REVIEW/'raw/browser'/(k+'.png') for k in pics]
    skill_files=['SKILL.md','scripts/weights.py','scripts/same.py']
    inputs=[f for pattern in ['*.py','*.cjs','*/*.py','*/*.cjs','next_actions.json','contract.md']
            for f in ROOT.glob(pattern)]
    manifest={
        'version':'1.0-rc5.1','status':'На согласовании рига и костюма. Готовы только контрольные Actions.',
        'master':{'path':master.name,'sha256':sha(master),'private':True,'published':False},
        'baseline':{'rc5':sha(ROOT/'checkpoints/RC5/Naomi_Master.blend'),'rc4':sha(ROOT/'checkpoints/RC4.blend'),'rc3':sha(ROOT/'checkpoints/RC3.blend'),'anatomy02':sha(SOURCE),'body02':identity['body02'],'head06':identity['head06'],
                    'immutable':['checkpoints/RC5/Naomi_Master.blend','checkpoints/RC4.blend','../checkpoints/body02/master.blend','../checkpoints/06/master.blend']},
        'contract':{'file':'contract.md','rest':'review/skeleton.json','orientation':'Z up / -Y forward',
                    'units':'m','rig':'NaomiRig','bones':identity['bones'],'skin':'Skin.CrownToFeet',
                    'mesh_count_body':1,'fps':30,'qc':identity['actions'],'motion_queue':'next_actions.json'},
        'collections':identity['groups'],
        'dependencies':{'blender':'5.3.1 / 6dba84d904e6','engine':'Cycles','skill':'blender-anime-reconstruction 5 (2026-12-25)',
              'skill_hashes':{s:sha(SKILL/s) for s in skill_files},
              'python_qa':platform.python_version(),'numpy_qa':numpy.__version__,'pillow_qa':PIL.__version__,
              'ffmpeg':subprocess.check_output(['ffmpeg','-version'],text=True).split()[2],
              'helium':report('runtime')['browser'],'playwright':'1.62.1','node':'26.15.0',
              'viewer':'WebGL2, JavaScript, без внешних ресурсов','runtime_glb':'2.0 / KHR_materials_unlit, 4 influences / vertex'},
        'log':[
            'Проверены Anatomy 02, Body 02 и Head 06. Для пяти разделов созданы идентичные временные копии.',
            'RC1. Единый скелет, Eclipse, мимика, управление волосами и независимые аксессуары.',
            'RC2. Уточнены обод и движение длинной пряди. Две конфигурации GLB и автономная проверка в браузере.',
            'RC3. После независимой проверки изменены веса колена и плеча, положение сустава плеча. Добавлены ShoulderLift и PupilArc, уточнено раскрытие глаз, увеличен запас кадра над ушками.',
            'RC4. Изменены только наушники, деформация волос под амбушюрами, каналы восьми костей волос и реакция на вращение в автономном просмотрщике. Заколки, ушки и основные меши сохранены.',
            'RC5. 19 костей волос с затуханием, коррекция у воротника, поджатие мягкой части наушников и меньший рельеф меха.',
            'RC5. Складки Eclipse, шесть каналов подола, корректоры пройм, скруглённые носки и тонкая подошва.',
            'RC5. Два парных испытания в WebGL2. Независимая проверка и повторная запись после корректировки кадрирования.',
            'RC5.1. Удалён только Eclipse.Shorts. Остальные 152 меша основного GLB совпадают с RC5.'
        ],
        'runtime_excluded':['06 Fitting','08 Anatomy detail','контроллеры IK/FK','камеры','обводка Ink'],
        'review_files':{str(f.relative_to(ROOT)):sha(f) for f in files},
        'scripts':{str(f.relative_to(ROOT)):sha(f) for f in sorted(inputs)},
        'measurements':{f.name:sha(f) for f in sorted(REVIEW.glob('*.json')) if f.stem not in ('static','motion_rc3','motion_rc4','springs','rig','input')},
        'time_utc':{'start':'2026-12-30T21:07:33+00:00','rc4_start':'2026-12-30T21:41:47+00:00','rc5_start':'2026-12-30T21:58:35+00:00','packaged':datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds')}
    }
    (ROOT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    out=ROOT/'Naomi-review.zip'
    with zipfile.ZipFile(out,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=5) as z:
        for f in files:
            assert f.is_file() and not f.is_symlink() and f.suffix in ('.html','.glb','.mp4','.png')
            z.write(f,f.relative_to(ROOT))
    with zipfile.ZipFile(out) as z:
        assert z.testzip() is None and set(z.namelist())==set(manifest['review_files'])
    print('Проверено файлов',len(files),'архив',out.stat().st_size,'байт')


if __name__=='__main__':
    main()
