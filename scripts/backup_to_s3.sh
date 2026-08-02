#!/usr/bin/env bash
# ============================================================
#  backup_to_s3.sh
#  สำรองข้อมูลหน้าเว็บ (source code + templates + static)
#  ขึ้น AWS S3 วันละ 1 ครั้ง
#
#  ใช้สิทธิ์จาก IAM Role ที่ผูกกับ EC2 (ไม่มี access key ในไฟล์นี้)
# ============================================================
set -euo pipefail

# สำคัญ: cron มี PATH สั้นมาก (/usr/bin:/bin) ต้องเติม /usr/local/bin เอง
# มิฉะนั้นจะเจอ error "aws: command not found"
export PATH="/usr/local/bin:/usr/bin:/bin"

# ---------- ตั้งค่า ----------
# APP_DIR อ้างอิงจากตำแหน่งของสคริปต์เอง (scripts/ -> โฟลเดอร์โปรเจกต์)
APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUCKET="${BACKUP_BUCKET:-student-webapp-backup-66000000}"   # TODO: ใส่ชื่อ bucket จริง
REGION="${AWS_REGION:-ap-southeast-1}"
TMP_DIR="/tmp/webapp-backup"
LOG_FILE="/var/log/webapp-backup.log"
RETAIN_LOCAL_DAYS=3

TS=$(date +'%Y-%m-%d_%H%M%S')
DATE_PREFIX=$(date +'%Y/%m')
ARCHIVE="webapp-backup-${TS}.tar.gz"

log() { echo "[$(date +'%F %T')] $*" | tee -a "$LOG_FILE"; }

log "===== เริ่มกระบวนการ backup ====="
mkdir -p "$TMP_DIR"

# ---------- 1) บีบอัดไฟล์เว็บ ----------
tar -czf "${TMP_DIR}/${ARCHIVE}" \
    -C "$(dirname "$APP_DIR")" \
    --exclude='.git' \
    --exclude='certbot' \
    --exclude='__pycache__' \
    --exclude='venv' \
    "$(basename "$APP_DIR")"
log "สร้างไฟล์บีบอัดสำเร็จ: ${ARCHIVE} ($(du -h "${TMP_DIR}/${ARCHIVE}" | cut -f1))"

# ---------- 2) สำรองค่า config ของ docker compose ----------
docker compose -f "${APP_DIR}/docker-compose.yml" config > "${TMP_DIR}/compose-${TS}.yml" 2>/dev/null || true

# ---------- 3) คำนวณ checksum เพื่อตรวจความสมบูรณ์ ----------
sha256sum "${TMP_DIR}/${ARCHIVE}" > "${TMP_DIR}/${ARCHIVE}.sha256"

# ---------- 4) อัปโหลดขึ้น S3 ----------
aws s3 cp "${TMP_DIR}/${ARCHIVE}" \
      "s3://${BUCKET}/backups/${DATE_PREFIX}/${ARCHIVE}" --region "$REGION"
aws s3 cp "${TMP_DIR}/${ARCHIVE}.sha256" \
      "s3://${BUCKET}/backups/${DATE_PREFIX}/${ARCHIVE}.sha256" --region "$REGION"
log "อัปโหลดขึ้น s3://${BUCKET}/backups/${DATE_PREFIX}/${ARCHIVE} สำเร็จ"

# ---------- 5) sync ไฟล์เว็บแบบ mirror (เผื่อกู้ทีละไฟล์) ----------
aws s3 sync "${APP_DIR}/templates" "s3://${BUCKET}/latest/templates/" --delete --region "$REGION"
aws s3 sync "${APP_DIR}/static"    "s3://${BUCKET}/latest/static/"    --delete --region "$REGION"
log "sync โฟลเดอร์ templates และ static สำเร็จ"

# ---------- 6) ลบไฟล์ชั่วคราวเก่าในเครื่อง ----------
find "$TMP_DIR" -type f -mtime +${RETAIN_LOCAL_DAYS} -delete
log "===== backup เสร็จสมบูรณ์ ====="
