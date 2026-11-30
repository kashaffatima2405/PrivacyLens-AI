# PrivacyLens AI backend — production image (Phase 7).
# Python 3.12 slim. No compiler needed: every dependency has a
# prebuilt wheel for Python 3.12 (google-genai is pure Python).
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Install dependencies first (better layer caching).
COPY backend/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt

# Then the application code only (no tests, no .env, no venv).
COPY backend/app ./app

# The service listens on $PORT (Render/Railway/Fly set it) or 8000.
ENV PRIVACYLENS_PORT=8000
EXPOSE 8000

# Health check: /health must return {"status": "ok"}.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD python -c "import os, urllib.request; urllib.request.urlopen(f'http://127.0.0.1:{os.environ.get(\"PRIVACYLENS_PORT\", \"8000\")}/health', timeout=4)"

CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PRIVACYLENS_PORT:-8000}"]
