# ---- Base image ----
FROM python:3.11-slim

# ตั้งค่า environment ให้ log ออกทันที ไม่สร้างไฟล์ .pyc
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# ---- Working directory ----
WORKDIR /app

# ---- ติดตั้ง dependencies (แยก layer เพื่อใช้ cache) ----
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# ---- คัดลอกซอร์สโค้ด ----
COPY . .

# ---- ใช้ผู้ใช้ที่ไม่ใช่ root เพื่อความปลอดภัย ----
RUN useradd -m appuser && chown -R appuser:appuser /app
USER appuser

# ---- เปิดพอร์ต ----
EXPOSE 5000

# ---- Healthcheck ----
HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD python -c "import urllib.request;urllib.request.urlopen('http://127.0.0.1:5000/healthz')" || exit 1

# ---- คำสั่งเริ่มทำงาน ----
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "app:app"]
