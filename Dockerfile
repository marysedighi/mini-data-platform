FROM python:3.12-slim
LABEL org.opencontainers.image.source="https://github.com/marysedighi/mini-data-platform"

WORKDIR /app

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

COPY . .

EXPOSE 8000

CMD ["uvicorn", "src.api:app", "--host", "0.0.0.0", "--port", "8000","--reload"]