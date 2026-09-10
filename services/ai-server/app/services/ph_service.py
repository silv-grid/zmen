"""Litmus-band pH interpretation.

Ported from the original `pHLevel.py`. Two behavioural changes:
  * works on in-memory bytes instead of a path, so uploads are never written
    to disk (medical images should not be retained);
  * the threshold tree is expressed as data rather than nested `if`s.
"""

import cv2
import numpy as np
from scipy import stats

UNKNOWN_PH = "Unknown, Please refer to manual checking"

_FRAME_SIZE = (60, 200)  # (width, height) passed to cv2.resize
_BAND_COUNT = 4

# pH values decided by band-1 hue alone.
_BAND1_DIRECT = (
    ((168, 175), 0),
    ((145, 152), 1),
    ((5, 8), 2),
    ((8, 12), 3),
    ((12, 15), 4),
    ((15, 18), 5),
)

# When band 1 falls in (18, 22) the value is resolved by band 3, then band 2/4.
_BAND1_AMBIGUOUS = (18, 22)
_BAND3_BY_BAND2 = ((95, 98), (((18, 22), 6), ((27, 30), 7), ((44, 47), 8)))
_BAND3_DIRECT = (((99, 103), 9), ((110, 115), 10), ((128, 132), 11))
_BAND3_BY_BAND4 = ((138, 142), (((11, 14), 12), ((7, 11), 13), ((3, 6), 14)))


def _match(value: float, table) -> int | None:
    for (low, high), result in table:
        if low < value < high:
            return result
    return None


class LitmusPaper:
    """Extracts the dominant hue of each of four horizontal bands."""

    def __init__(self, image_bytes: bytes) -> None:
        self.bands = self._extract_bands(image_bytes)
        self.ph_level = str(self.identify(*self.bands))

    @staticmethod
    def _extract_bands(image_bytes: bytes) -> np.ndarray:
        buffer = np.frombuffer(image_bytes, dtype=np.uint8)
        image = cv2.imdecode(buffer, cv2.IMREAD_COLOR)
        if image is None:
            raise ValueError("Invalid image file")

        rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
        rgb = cv2.resize(rgb, _FRAME_SIZE)
        hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)

        band_height = hsv.shape[0] // _BAND_COUNT
        bands = np.zeros(_BAND_COUNT)
        for index in range(_BAND_COUNT):
            roi = hsv[index * band_height : (index + 1) * band_height, :]
            hue = roi[:, :, 0].flatten()
            bands[index] = stats.mode(hue, keepdims=True)[0][0]
        return bands

    @staticmethod
    def identify(band1: float, band2: float, band3: float, band4: float):
        direct = _match(band1, _BAND1_DIRECT)
        if direct is not None:
            return direct

        low, high = _BAND1_AMBIGUOUS
        if not low < band1 < high:
            return UNKNOWN_PH

        band3_range, band2_table = _BAND3_BY_BAND2
        if band3_range[0] < band3 < band3_range[1]:
            result = _match(band2, band2_table)
            return UNKNOWN_PH if result is None else result

        result = _match(band3, _BAND3_DIRECT)
        if result is not None:
            return result

        band3_range, band4_table = _BAND3_BY_BAND4
        if band3_range[0] < band3 < band3_range[1]:
            result = _match(band4, band4_table)
            return UNKNOWN_PH if result is None else result

        return UNKNOWN_PH
