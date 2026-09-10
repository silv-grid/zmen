from pydantic import BaseModel, Field


class PredictRequest(BaseModel):
    sperm_concentration: float = Field(..., ge=0, description="Millions per mL")
    viscosity: float = Field(..., ge=0)
    ph_level: float = Field(..., ge=0, le=14)


class PredictResponse(BaseModel):
    classification_result: str


class ChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=2000)
    history: list[dict] = Field(default_factory=list, max_length=20)


class ChatResponse(BaseModel):
    reply: str
