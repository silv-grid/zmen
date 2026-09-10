from fastapi import APIRouter, Depends, File, HTTPException, UploadFile

from ..core.auth import current_user
from ..core.settings import get_settings
from ..schemas.predict import PredictRequest, PredictResponse
from ..services.classifier_service import RiskClassifier
from ..services.ph_service import LitmusPaper
from ..services.sperm_service import SpermDetector

router = APIRouter(prefix="/zmen-pro", tags=["ZMEN PRO"])

_settings = get_settings()
_detector = SpermDetector(
    _settings.sperm_model_path, _settings.sperm_confidence_threshold
)
_classifier = RiskClassifier(_settings.classifier_model_path)


async def _read_upload(file: UploadFile) -> bytes:
    payload = await file.read()
    if not payload:
        raise HTTPException(status_code=400, detail="Uploaded file is empty")
    return payload


@router.post("/detect-ph/")
async def detect_ph(
    file: UploadFile = File(...), user: dict = Depends(current_user)
) -> dict:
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
async def sperm_count(
    file: UploadFile = File(...), user: dict = Depends(current_user)
) -> dict:
    payload = await _read_upload(file)
    try:
        return _detector.detect(payload)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.post("/predict/", response_model=PredictResponse)
async def predict(
    request: PredictRequest, user: dict = Depends(current_user)
) -> PredictResponse:
    return PredictResponse(
        classification_result=_classifier.predict(
            request.sperm_concentration, request.viscosity, request.ph_level
        )
    )
