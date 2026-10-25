"""ELE-106: the pH strip still reads correctly after the app's image picker.

The Flutter pH page calls `pickImage(maxWidth: 1600, imageQuality: 85)`. On
Android (image_picker_android ImageResizer) an opaque PNG is decoded and
re-encoded as a JPEG at that quality; images narrower than 1600 px are not
resized. Phones may also hand back a recompressed or downscaled copy.

These tests rebuild the supplied fixtures (output/ai-test-images, 300x1000
bands of hue 20/hue/96/0) and push them through that transform and the real
route, so a change that makes the detector fragile to ordinary re-encoding
fails here. Detection thresholds are untouched; the negative fixtures must
stay rejected.
"""

import os

import cv2
import numpy as np
import pytest

os.environ.setdefault("REQUIRE_API_KEY", "false")

from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402
from app.services.ph_service import UNKNOWN_PH  # noqa: E402

PICKER_QUALITY = 85

# Same hue bands as output/ai-test-images/generate_ph_fixtures.py.
POSITIVE = {"ph-6": ((20, 20, 96, 0), "6"), "ph-7": ((20, 28, 96, 0), "7"), "ph-8": ((20, 45, 96, 0), "8")}
NEGATIVE = {"ph-unknown": (60, 0, 0, 0)}


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as test_client:
        yield test_client


def fixture_image(hues) -> np.ndarray:
    hsv = np.zeros((1000, 300, 3), dtype=np.uint8)
    for index, hue in enumerate(hues):
        hsv[index * 250 : (index + 1) * 250, :, :] = (hue, 255, 255)
    return cv2.cvtColor(hsv, cv2.COLOR_HSV2BGR)


def picker_jpeg(image: np.ndarray, quality: int = PICKER_QUALITY) -> bytes:
    return cv2.imencode(".jpg", image, [cv2.IMWRITE_JPEG_QUALITY, quality])[1].tobytes()


def detect(client, data: bytes, name: str) -> str:
    response = client.post("/zmen-pro/detect-ph/", files={"file": (name, data)})
    assert response.status_code == 200
    return response.json()["ph_level"]


@pytest.mark.parametrize("name", POSITIVE)
def test_positive_fixture_reads_through_the_picker_jpeg(client, name):
    hues, expected = POSITIVE[name]

    assert detect(client, picker_jpeg(fixture_image(hues)), f"scaled_{name}.png") == expected


@pytest.mark.parametrize("name", POSITIVE)
@pytest.mark.parametrize("quality", [100, 60, 30])
def test_positive_fixture_survives_other_jpeg_qualities(client, name, quality):
    hues, expected = POSITIVE[name]

    assert detect(client, picker_jpeg(fixture_image(hues), quality), f"{name}.jpg") == expected


@pytest.mark.parametrize("name", POSITIVE)
@pytest.mark.parametrize("scale", [0.5, 0.25])
def test_positive_fixture_survives_a_downscaled_copy(client, name, scale):
    hues, expected = POSITIVE[name]
    small = cv2.resize(fixture_image(hues), None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)

    assert detect(client, picker_jpeg(small), f"{name}.jpg") == expected


@pytest.mark.parametrize("name", NEGATIVE)
def test_negative_fixture_stays_rejected_through_the_picker_jpeg(client, name):
    image = fixture_image(NEGATIVE[name])

    assert detect(client, picker_jpeg(image), f"scaled_{name}.png") == UNKNOWN_PH


def test_blank_image_stays_rejected_as_a_ph_strip(client):
    blank = np.full((512, 512, 3), 230, np.uint8)

    assert detect(client, picker_jpeg(blank), "blank-control.png") == UNKNOWN_PH
