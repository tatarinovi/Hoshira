"""Локальная посадка Eclipse при сборке студийной копии RC5.1."""


def fit_armhole(mesh):
    """Оставить зазор между нижним кантом левой проймы и плечом при подъёме руки."""
    basis = mesh.shape_keys.reference_key
    lift = mesh.shape_keys.key_blocks['ArmholeLift.L']
    # Эллипсоид в миллиметрах по нейтральной выкройке охватывает только
    # сторону канта у плеча. На границе смещение и его наклон сходят к нулю.
    for src, dst in zip(basis.data, lift.data):
        x, y, z = src.co * 1000
        r2 = ((x - 117.2) / 1.6)**2 + ((y - 2.7) / 13)**2 + ((z + 287.5) / 1.8)**2
        if r2 < 1:
            dst.co.x -= .00027 * (1 - r2)**2
    mesh.update()
