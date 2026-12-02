FROM datadog/serverless-init:1 AS datadog
FROM python:3.13-slim

WORKDIR /app
COPY --from=datadog /datadog-init /app/datadog-init
RUN pip install --no-cache-dir Flask==3.1.2 gunicorn==23.0.0
COPY app.py .

ENV PYTHONUNBUFFERED=1
EXPOSE 8000
ENTRYPOINT ["/app/datadog-init"]
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--access-logfile", "-", "--error-logfile", "-", "app:app"]
