"""Сравнение двух анфасов без совмещения. Координаты от левого верхнего угла.
Границы прямоугольников справа и снизу исключены. Стороны указаны по кадру.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image


def read(path):
    with Image.open(path) as image:
        if image.size != (1080, 1080):
            raise ValueError(f'{path}: ожидается кадр 1080×1080')
        return np.asarray(image.convert('RGB'), dtype=np.int16)


def outline(old, new, box):
    """Площадь расхождения масок. Допуск в 1 пиксель учитывает восемь соседей."""
    x, y, right, bottom = box
    zone = np.s_[y:bottom, x:right]

    def outside(a, b):
        # Соседей ищем до обрезки. Не размываем и не удаляем тонкие пряди.
        padded = np.pad(b, 1)
        near = np.logical_or.reduce([padded[y+i:bottom+i, x+j:right+j]
                                     for i in range(3) for j in range(3)])
        return int((a[zone] & ~near).sum())

    return dict(box=box, xor_px=int((old[zone] ^ new[zone]).sum()),
                lost_beyond_1px=outside(old, new), gained_beyond_1px=outside(new, old))


def compare(old, new):
    """Разница каналов в шкале 0–255. Для счётчиков достаточно одного канала."""
    delta = np.abs(old - new)

    def pixels(box, mask=None):
        x, y, right, bottom = box
        zone = np.s_[y:bottom, x:right]
        values = delta[zone] if mask is None else delta[zone][mask[zone]]
        peak = values.max(axis=-1)
        return dict(box=box, sampled_px=peak.size, changed_px=int((peak > 0).sum()),
                    over_8_px=int((peak > 8).sum()), max_channel=int(peak.max(initial=0)),
                    mean_abs_rgb=round(float(values.mean()), 4) if peak.size else None)

    def silhouette(image):
        return np.abs(image - image[0, 0]).max(axis=-1) > 32

    def skin(image):
        red, _, blue = image.transpose(2, 0, 1)
        # Отбрасываем смешанные пиксели по краю волос только при оценке кожи.
        mask = (red > 175) & (red - blue > 35)
        return np.lib.stride_tricks.sliding_window_view(np.pad(mask, 1), (3, 3)).all(axis=(-2, -1))

    # Тёмная маска чёлки включает пересекающие её брови. Хвост лежит на плече.
    dark = [image[:, :, 0] < 165 for image in (old, new)]
    return dict(
        head=outline(silhouette(old), silhouette(new), (0, 0, 1080, 780)),
        long_lock=outline(*dark, (280, 780, 515, 1035)),
        fringe_left=outline(*dark, (365, 320, 573, 426)),
        fringe_right=outline(*dark, (598, 270, 718, 413)),
        eye_left=pixels((370, 426, 489, 491)),
        eye_right=pixels((586, 415, 707, 488)),
        face_skin=pixels((365, 305, 715, 700), skin(old) & skin(new)),
        chin=pixels((457, 648, 623, 710)))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('review', type=Path)
    review = parser.parse_args().review
    result = compare(*(read(review / folder / 'toon_+000.png') for folder in ('before', 'close')))
    (review / 'front_check.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
