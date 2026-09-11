from fastapi import APIRouter, File, HTTPException, UploadFile

from ..core.api_key import ApiKeyDep
from ..core.models import get_risk_classifier, get_sperm_detector
from ..schemas.predict import PredictRequest, PredictResponse
from ..services.ph_service import LitmusPaper

router = APIRouter(prefix="/zmen-pro", tags=["ZMEN PRO"], dependencies=[ApiKeyDep])


async def _read_upload(file: UploadFile) -> bytes:
    payload = await file.read()
    if not payload:
        raise HTTPException(status_code=400, detail="Uploaded file is empty")
    return payload


@router.post("/detect-ph/")
async def detect_ph(file: UploadFile = File(...)) -> dict:
    """Phase one: read a pH value from a litmus strip photo.

    Pure OpenCV/SciPy, no learned model — see docs/SCORING.md §1.
    """
    payload = await _read_upload(file)
    try:
        litmus = LitmusPaper(payload)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    return {
        "filename": file.filename,
        "bands": litmus.bands.tolist(),
        "ph_level": litmus.ph_level,
    }


@router.post("/sperm-count/")
async def sperm_count(file: UploadFile = File(...)) -> dict:
    """Phase two: estimate concentration from a microscopy photo."""
    payload = await _read_upload(file)
    detector = get_sperm_detector()
    try:
        return detector.detect(payload)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.post("/predict/", response_model=PredictResponse)
async def predict(request: PredictRequest) -> PredictResponse:
    """Phase three: classify Normal vs BPH from the three measured features."""
    classifier = get_risk_classifier()
    return PredictResponse(
        classification_result=classifier.predict(
            request.sperm_concentration, request.viscosity, request.ph_level
        )
    )
