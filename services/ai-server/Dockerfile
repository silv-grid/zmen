# Hugging Face Spaces (SDK: docker, hardware: CPU basic — free, no card).
#
# Python 3.11 is not a preference: TensorFlow 2.18 publishes no wheels for
# 3.12+, so a newer base image cannot install the sperm detector at all.
FROM python:3.11-slim

# opencv-python-headless still needs libGL and libglib at runtime.
RUN apt-get update \
    && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Dependencies first so a code-only change does not reinstall TensorFlow.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app
COPY models ./models
COPY main.py .

# Spaces routes traffic to 7860.
ENV PORT=7860 \
    APPLICATION_HOST=0.0.0.0 \
    RELOAD=false \
    PYTHONUNBUFFERED=1
EXPOSE 7860

# Set API_KEY as a repository *secret*, never a plain variable — a plain
# variable is visible to anyone who can view the Space.
HEALTHCHECK --interval=60s --timeout=10s --start-period=180s --retries=3 \
    CMD python -c "import urllib.request,os;urllib.request.urlopen(f'http://127.0.0.1:{os.environ[\"PORT\"]}/health').read()"

CMD ["python", "main.py"]
