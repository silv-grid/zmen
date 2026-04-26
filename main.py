from fastapi import FastAPI, File, UploadFile, HTTPException

from pHLevel import Litmus_Paper

import shutil

from os import getenv
from pathlib import Path 
from contextlib import asynccontextmanager

import numpy as np

import ngrok
import uvicorn
from loguru import logger
from dotenv import load_dotenv

from detector import Detector

import onnxruntime as ort

from pydantic import BaseModel

import subprocess
import time

load_dotenv()


NGROK_AUTH_TOKEN = getenv("NGROK_AUTH_TOKEN", "NGROK_AUTH_TOKEN")
APPLICATION_PORT = 8000  # Changed from 80 to avoid permission issues
# ngrok_process = subprocess.Popen([r"C:\Users\Aaron\OneDrive\Documents\ngrok-v3-stable-windows-amd64\ngrok.exe", "http", str(APPLICATION_PORT), "--bind-tls=true"])
# time.sleep(3)
NGROK_DOMAIN = "cute-weasel-locally.ngrok-free.app"



UPLOAD_DIR = Path("uploads")
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)  # Ensure directory exists

@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info("Setting up Ngrok Tunnel")
    ngrok.set_auth_token(NGROK_AUTH_TOKEN)

    # Use ngrok.connect instead of forward
    public_url = ngrok.connect(
        addr=APPLICATION_PORT,
        domain=NGROK_DOMAIN,  # Specify the custom ngrok domain
        proto="http"
    )
    
    logger.info(f"Ngrok tunnel started at {public_url}")
    yield

    logger.info("Tearing Down Ngrok Tunnel")
    ngrok.disconnect()

app = FastAPI(lifespan=lifespan) #fuction ung argument neto

@app.post("/detect-ph/")
async def detect_ph(file: UploadFile = File(...)):
    file_path = UPLOAD_DIR / file.filename
    with file_path.open("wb") as buffer:
        shutil.copyfileobj(file.file, buffer)
    litmus_paper = Litmus_Paper(str(file_path))
    return {"filename": file.filename, "Bands": litmus_paper.bands.tolist(), "pH_level": litmus_paper.ph_level}


@app.post("/sperm-count/")
async def sperm_count(file: UploadFile = File(...)):
    temp_filename = f"temp_{file.filename}"
    
    # Save the uploaded file temporarily
    with open(temp_filename, "wb") as buffer:
        buffer.write(await file.read())

    # Run detection
    detector = Detector(temp_filename)

    # Clean up temporary file
    import os
    os.remove(temp_filename)

    return {"concentration": str(detector.sperm_concentration)}

class Item(BaseModel):
    sperm_concentration: str
    viscosity: str
    ph_level: str


model_path = "random_forest_huawei.onnx" 
session = ort.InferenceSession(model_path)


input_name = session.get_inputs()[0].name
output_name = session.get_outputs()[0].name


@app.post("/predict/")
async def predict(item: Item):
    try:
        sperm_concentration = float(item.sperm_concentration)
        viscosity = float(item.viscosity)
        ph_level = float(item.ph_level)
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid input: All values must be numeric strings.")


    input_data = np.array([[sperm_concentration, viscosity, ph_level]], dtype=np.float32)


    result = session.run([output_name], {input_name: input_data})


    return {"classification_result": "Normal" if int(result[0][0]) == 0 else "BPH"}


if __name__ == "__main__":
    uvicorn.run("main:app", host="127.0.0.1", port=APPLICATION_PORT, reload=True)
