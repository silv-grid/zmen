"""ONNX Random Forest classifier: Normal vs BPH."""

from pathlib import Path

import numpy as np
import onnxruntime as ort

_LABELS = {0: "Normal", 1: "BPH"}


class RiskClassifier:
    def __init__(self, model_path: Path) -> None:
        self._session = ort.InferenceSession(str(model_path))
        self._input_name = self._session.get_inputs()[0].name
        self._output_name = self._session.get_outputs()[0].name

    def predict(
        self, sperm_concentration: float, viscosity: float, ph_level: float
    ) -> str:
        features = np.array(
            [[sperm_concentration, viscosity, ph_level]], dtype=np.float32
        )
        result = self._session.run([self._output_name], {self._input_name: features})
        return _LABELS.get(int(result[0][0]), "Unknown")
