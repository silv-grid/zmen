"""Sperm detection and concentration estimation via the TFLite detector.

Ported from the original `detector.py`. Changes:
  * the interpreter is built once per process rather than rebuilt on every
    upload (the old code reloaded a 4.5 MB model per request);
  * images are read from bytes, never written to disk;
  * the concentration formula is named and documented rather than inlined;
  * TensorFlow is imported inside the detector, so this module — and the
    formula below — can be imported and tested without it.
"""

from pathlib import Path

import cv2
import numpy as np

# Original formula, preserved exactly:
#     round((((count * 20) / (0.2 * 0.1)) * 1000) / 1_000_000)
# Reading: `count` objects seen in a 0.2 x 0.1 mm counting-grid field, scaled by
# the 20x chamber dilution factor, converted from per-uL to per-mL (x1000) and
# then expressed in millions per mL.
_FIELD_AREA_MM2 = 0.2 * 0.1
_DILUTION_FACTOR = 20
_UL_TO_ML = 1000
_TO_MILLIONS = 1_000_000


def estimate_concentration(detection_count: int) -> int:
    """Millions of sperm per mL, from a raw detection count."""
    per_ul = (detection_count * _DILUTION_FACTOR) / _FIELD_AREA_MM2
    return round((per_ul * _UL_TO_ML) / _TO_MILLIONS)


class SpermDetector:
    def __init__(self, model_path: Path, confidence_threshold: float = 0.3) -> None:
        # Imported here rather than at module scope: TensorFlow is a heavy,
        # version-sensitive dependency, and the concentration formula above
        # must stay importable (and testable) without it.
        import tensorflow as tf

        self._interpreter = tf.lite.Interpreter(str(model_path))
        self._interpreter.allocate_tensors()
        self._input_details = self._interpreter.get_input_details()
        self._output_details = self._interpreter.get_output_details()
        self._confidence_threshold = confidence_threshold

    def detect(self, image_bytes: bytes) -> dict:
        input_data = self._preprocess(image_bytes)

        self._interpreter.set_tensor(self._input_details[0]["index"], input_data)
        self._interpreter.invoke()

        num_detections = int(
            self._interpreter.get_tensor(self._output_details[2]["index"])[0]
        )
        scores = self._interpreter.get_tensor(
            self._output_details[3]["index"]
        ).squeeze()

        valid_detections = int(
            sum(score > self._confidence_threshold for score in scores[:num_detections])
        )

        return {
            "num_detections": num_detections,
            "valid_detections": valid_detections,
            "confidence_threshold": self._confidence_threshold,
            # NOTE: derived from num_detections, not valid_detections — the
            # inherited behaviour, kept deliberately. See docs/SCORING.md §2.
            "concentration": estimate_concentration(num_detections),
        }

    def _preprocess(self, image_bytes: bytes) -> np.ndarray:
        buffer = np.frombuffer(image_bytes, dtype=np.uint8)
        image = cv2.imdecode(buffer, cv2.IMREAD_COLOR)
        if image is None:
            raise ValueError("Invalid image file")

        shape = self._input_details[0]["shape"]
        rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
        resized = cv2.resize(rgb, (shape[1], shape[2]))
        return np.expand_dims(resized, axis=0).astype(np.uint8)
