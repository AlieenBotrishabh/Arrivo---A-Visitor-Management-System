# Arrivo: one container with the FastAPI backend, which also serves the React website.
# Build:  docker build -t arrivo .
# Run:    docker run -p 8000:8000 --env-file backend/.env arrivo

# 1) Build the React website
FROM node:20-alpine AS website
WORKDIR /frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

# 2) Python backend (serves /api and the website from frontend/dist)
FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
# Time zone data, so TZ (e.g. TZ=Asia/Kolkata) sets the office's local time
RUN apt-get update && apt-get install -y --no-install-recommends tzdata && rm -rf /var/lib/apt/lists/*
WORKDIR /app/backend
COPY backend/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY backend/ .
COPY --from=website /frontend/dist /app/frontend/dist

EXPOSE 8000
# Create tables (and the first admin) if needed, then start one worker so only one escalation job runs.
CMD ["sh", "-c", "python -m app.seed && uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --proxy-headers --forwarded-allow-ips='*'"]
