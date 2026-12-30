"""Отклонение контуров на фиксированной проекции, только геометрия без волос."""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image


def contours(folder):
    # X и Y в пикселях на исходном листе №1. Неизмеряемые края под волосами исключены.
    # Отдельно задан левый на рисунке и правый глаз, реальные просветы анфаса.
    regions = {
        'eye_right':(0,[(160,309),(165,305),(171,302),(177,300),(182,300),(189,301),
                       (196,304),(201,308),(205,313),(171,326),(179,327),(192,326)]),
        'eye_left':(0,[(256,313),(261,306),(267,301),(275,297),(283,296),(291,297),
                       (300,299),(305,302),(309,304),(271,325),(281,325),(290,325)]),
        'jaw':(0,[(161,375),(171,390),(185,405),(199,415),(214,424),(225,431),(233,432),
                  (242,430),(252,424),(269,414),(282,404),(295,390),(303,376)]),
        'profile':(90,[(882,302),(881,318),(879,330),(872,341),(860,353),(863,360),
                       (871,374),(873,384),(879,390),(880,397),(886,405),(891,423),
                       (895,433),(902,434),(918,431),(935,427)])}
    report={}
    for name,(angle,points) in regions.items():
        image=Image.open(folder/f'bare_{angle:+04d}.png').convert('L')
        assert image.width==image.height
        # Порог 130 оставляет тушь и тёмную кайму, исключает кожу.
        v,u=np.nonzero(np.asarray(image)<130)
        ppm=image.width/.434
        X=(u+.5-image.width/2)*1200/ppm+(232 if angle==0 else 973)
        Y=(v+.5-image.height/2)*1200/ppm+314+33*1.2
        d=[round(float(np.hypot(X-x,Y-y).min()),2) for x,y in points]
        report[name]=dict(n=len(points),median_px=round(float(np.median(d)),2),max_px=max(d),
                          marks=points,distance_px=d)
    return report


if __name__=='__main__':
    path=Path(sys.argv[1])
    measurements=contours(path)
    print(json.dumps(measurements,ensure_ascii=False))
    (path/'contours.json').write_text(json.dumps(measurements,indent=2)+'\n')
