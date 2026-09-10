from pydantic import BaseModel, Field


class PredictRequest(BaseModel):
    sperm_concentration: float = Field(..., ge=0, description="Millions per mL")
    viscosity: float = Field(..., ge=0)
    ph_level: float = Field(..., ge=0, le=14)


class PredictResponse(BaseModel):
    classification_result: str
