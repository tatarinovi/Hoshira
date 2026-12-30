"""Веса на внутренней стороне бедра. Геометрия и точки покоя не меняются."""


def separate(body):
    left, right = (body.vertex_groups['UpperLeg.' + side] for side in 'LR')
    # Нижняя точка общей средней линии Body 02 находится на z = −676.14 мм.
    # От неё за 73 мм плавно гасим влияние дальней ноги на отдельные кольца.
    changed = 0
    for v in body.data.vertices:
        x, _, z = v.co
        if z >= -.6762 or abs(x) >= .052:
            continue
        near, far = (left, right) if x > 0 else (right, left)
        weights = {g.group: g.weight for g in v.groups}
        other = weights.get(far.index, 0.)
        if not other:
            continue
        local = weights[near.index]
        u = min(1., (-z-.6762)/.073)
        move = other * u*u*(3.-2.*u)
        near.add([v.index], local + move, 'REPLACE')
        if u == 1.:
            far.remove([v.index])
        else:
            far.add([v.index], other - move, 'REPLACE')
        changed += 1
    assert changed > 0
    print('Перенос веса на своё бедро:', changed)
