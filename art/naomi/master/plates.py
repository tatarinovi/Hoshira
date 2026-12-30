"""Парные планы из одного сохранённого файла RC5 и контроль кроя."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from stage import setup, accessories, pose, shot


def run(dest, original=False):
    setup()
    accessories('04 Cat ears','12 Headphones')
    pose(None,1)
    tag='rc4' if original else 'rc5'
    shot(dest/f'{tag}_ears.png',-24,(0,-.02,.04),.375,660,660,10)
    accessories()
    shot(dest/f'{tag}_toe.png',35,(0,-.01,-1.411),.49,660,660,10,10)
    pose('Body',61)
    shot(dest/f'{tag}_arm.png',-26,(0,-.01,-.332),.56,660,660,10)
    if original:
        return
    shot(dest/'reach_back.png',149,(0,0,-.329),.61,660,660,10)
    for f,a in [(22,0),(65,-78),(104,-35)]:
        accessories('04 Cat ears','12 Headphones')
        pose('Snap',f)
        shot(dest/f'pair_{f}.png',a,(0,-.005,-.033),.483,680,680,10)
    accessories()
    for name,f,a,focus in [('Snap',60,0,(0,0,-.041)),('Step',51,-35,(0,-.02,-.64)),
                            ('Step',118,-60,(0,.173,-.843)),('Step',139,-90,(0,.25,-.976))]:
        for suffix in ('.Off',''):
            pose(name+suffix,f)
            shot(dest/f'test{f}{suffix}.png',a,focus,.49 if name=='Snap' else .84,690,690,10)


if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:]
    run(Path(args[0]),len(args)>1)
