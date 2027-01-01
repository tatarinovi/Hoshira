"""Regression for Pillow formats without an is_animated attribute."""
import runpy
import tempfile
from pathlib import Path
from unittest.mock import patch
from PIL import Image

worker = runpy.run_path(str(Path(__file__).resolve().parents[1] / "ui/services/layer_worker.py"))
render = worker["render"]
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    photo = Image.new("RGB", (128, 72), "orange")
    photo.save(folder / "wall.jpg")
    photo.save(folder / "animated.gif", save_all=True,
               append_images=[Image.new("RGB", photo.size, "blue")])
    def predict(image, model, size, segmentation, provider):
        mask = Image.new("L", (8, 8))
        mask.paste(255, (2, 2, 6, 6))
        return mask

    with patch.dict(render.__globals__, WEIGHTS={"obj":"test", "depth":"test"},
                    digest=lambda _: "test", predict=predict):
        render(folder / "wall.jpg", folder, folder, "CPUExecutionProvider")
        with Image.open(folder / "front.png") as result:
            assert result.mode == "RGBA" and result.size == photo.size
        try:
            render(folder / "animated.gif", folder, folder, "CPUExecutionProvider")
        except ValueError as exc:
            assert str(exc) == "unsupported dimensions"
        else:
            raise AssertionError("Animated images must still be rejected")
print("LAYER_JPEG_PASS")
