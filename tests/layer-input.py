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

    with patch.dict(render.__globals__, PROFILES={"balanced":{"obj":"test", "depth":"test"}},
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


# Synthetic ONNX endpoints exercise both input ranks and output semantics
# without network requests, GPU access or new weights.
import numpy as np
import onnxruntime as ort
from types import SimpleNamespace
from unittest.mock import Mock

session = Mock()
session.get_providers.return_value = ["CPUExecutionProvider"]
session.get_outputs.return_value = [SimpleNamespace(name="predicted")]
with patch.object(ort, "InferenceSession", return_value=session):
    for name, rank, segmentation, first in [
        ("u2netp.onnx", 4, True, 0), ("da2-small-q8.onnx", 4, False, 0),
        ("da3-small/model.onnx", 5, False, 255), ("birefnet-lite.onnx", 4, True, 186)]:
        session.get_inputs.return_value = [SimpleNamespace(name="pixels", shape=[1]*rank, type="tensor(float)")]
        session.run.return_value = [np.array([[[1.,2.],[3.,4.]]])]
        output = worker["predict"](photo,Path(name),(14,28),segmentation,"CPUExecutionProvider")
        assert output.getpixel((0,0)) == first
        assert session.run.call_args.args[1]["pixels"].shape == (1,)*(rank-3)+(3,28,14)
print("LAYER_PROFILE_PASS")
