"""Generate deterministic PNG fixtures matching the server's existing tests.

Run with services/ai-server/.venv/bin/python. These are software fixtures,
not calibrated strip photographs or clinical validation data.
"""
from pathlib import Path

import cv2
import numpy as np

OUT = Path(__file__).resolve().parent
CASES = {
    'ph-6.png': (20, 20, 96, 0),
    'ph-7.png': (20, 28, 96, 0),
    'ph-8.png': (20, 45, 96, 0),
    'ph-unknown.png': (60, 0, 0, 0),
}

for name, hues in CASES.items():
    hsv = np.zeros((1000, 300, 3), dtype=np.uint8)
    for index, hue in enumerate(hues):
        hsv[index * 250:(index + 1) * 250, :, :] = (hue, 255, 255)
    assert cv2.imwrite(str(OUT / name), cv2.cvtColor(hsv, cv2.COLOR_HSV2BGR))
    print(name)

assert cv2.imwrite(str(OUT / 'blank-control.png'), np.full((512, 512, 3), 230, np.uint8))
print('blank-control.png')
