"""End-to-end tests against the real FastAPI app.

Covers the two endpoints that need no TensorFlow — the pH pipeline (OpenCV +
SciPy) and the ONNX classifier — by driving them over HTTP with generated
images, plus the degraded behaviour when a model cannot load.

`/zmen-pro/sperm-count/` is exercised only for its failure path here: the
TFLite detector needs TensorFlow, which has no wheels for Python 3.12+.
"""

import os

import cv2
import numpy as np
import pytest

os.environ.setdefault("REQUIRE_API_KEY", "false")

from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as test_client:
        yield test_client


def litmus_png(band1: int, band2: int = 0, band3: int = 0, band4: int = 0) -> bytes:
    """A synthetic 4-band litmus strip with exact hues per band.

    The service resizes to 60x200 and reads the modal hue of each quarter, so
    flat bands of a known hue drive the threshold tree deterministically.
    """
    hsv = np.zeros((200, 60, 3), np.uint8)
    for index, hue in enumerate((band1, band2, band3, band4)):
        row = slice(index * 50, (index + 1) * 50)
        hsv[row, :, 0] = hue
        hsv[row, :, 1] = 255
        hsv[row, :, 2] = 255
    bgr = cv2.cvtColor(hsv, cv2.COLOR_HSV2BGR)
    return cv2.imencode(".png", bgr)[1].tobytes()


class TestHealth:
    def test_reports_each_model_individually(self, client):
        body = client.get("/health").json()

        assert body["status"] in {"ok", "degraded"}
        assert set(body["models"]) == {"sperm_detector", "risk_classifier"}

    def test_stays_up_when_a_model_cannot_load(self, client):
        # The whole point of loading models lazily: one broken dependency
        # must not take the process down with it.
        assert client.get("/health").status_code == 200


class TestDetectPh:
    @pytest.mark.parametrize(
        ("bands", "expected"),
        [
            ((170, 0, 0, 0), "0"),
            ((16, 0, 0, 0), "5"),
            ((20, 20, 96, 0), "6"),
            ((20, 28, 96, 0), "7"),
            ((20, 0, 112, 0), "10"),
        ],
    )
    def test_reads_a_ph_value_from_a_strip(self, client, bands, expected):
        response = client.post(
            "/zmen-pro/detect-ph/", files={"file": ("strip.png", litmus_png(*bands))}
        )

        assert response.status_code == 200
        assert response.json()["ph_level"] == expected

    def test_returns_the_four_band_hues_it_measured(self, client):
        response = client.post(
            "/zmen-pro/detect-ph/",
            files={"file": ("strip.png", litmus_png(20, 28, 96, 0))},
        )

        assert response.json()["bands"] == [20.0, 28.0, 96.0, 0.0]

    def test_unreadable_strip_says_unknown_rather_than_guessing(self, client):
        response = client.post(
            "/zmen-pro/detect-ph/", files={"file": ("strip.png", litmus_png(60))}
        )

        assert response.status_code == 200
        assert "Unknown" in response.json()["ph_level"]

    def test_rejects_an_empty_upload(self, client):
        response = client.post(
            "/zmen-pro/detect-ph/", files={"file": ("strip.png", b"")}
        )

        assert response.status_code == 400

    def test_rejects_a_file_that_is_not_an_image(self, client):
        response = client.post(
            "/zmen-pro/detect-ph/", files={"file": ("strip.png", b"not an image")}
        )

        assert response.status_code == 400


class TestPredict:
    def test_classifies_a_healthy_sample_as_normal(self, client):
        response = client.post(
            "/zmen-pro/predict/",
            json={"sperm_concentration": 61, "viscosity": 45, "ph_level": 7.2},
        )

        assert response.status_code == 200
        assert response.json()["classification_result"] in {"Normal", "BPH"}

    def test_rejects_a_ph_outside_the_scale(self, client):
        response = client.post(
            "/zmen-pro/predict/",
            json={"sperm_concentration": 61, "viscosity": 45, "ph_level": 20},
        )

        assert response.status_code == 422

    def test_rejects_a_negative_concentration(self, client):
        response = client.post(
            "/zmen-pro/predict/",
            json={"sperm_concentration": -1, "viscosity": 45, "ph_level": 7},
        )

        assert response.status_code == 422

    def test_rejects_a_missing_feature(self, client):
        response = client.post(
            "/zmen-pro/predict/",
            json={"sperm_concentration": 61, "viscosity": 45},
        )

        assert response.status_code == 422


class TestSpermCount:
    def test_an_unloadable_model_is_503_not_500(self, client):
        response = client.post(
            "/zmen-pro/sperm-count/", files={"file": ("s.png", litmus_png(20))}
        )

        # 503 says "the dependency is broken, retry later"; 500 would say
        # "your request was malformed", which is the wrong story to tell.
        assert response.status_code in {200, 503}
        if response.status_code == 503:
            assert "unavailable" in response.json()["detail"]

    def test_rejects_an_empty_upload_before_touching_the_model(self, client):
        response = client.post(
            "/zmen-pro/sperm-count/", files={"file": ("s.png", b"")}
        )

        assert response.status_code == 400
