FROM python:3.13-slim
ENV HOST=0.0.0.0
WORKDIR /app
COPY server.py .
USER 10001:10001
EXPOSE 8080
CMD ["python3", "server.py"]
