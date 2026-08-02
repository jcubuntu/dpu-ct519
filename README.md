# dpu-ct519 — Student Web Application (Cloud Deployment Project)

เว็บแอปพลิเคชันส่วนบุคคล 3 หน้า Deploy ด้วย Docker บน AWS EC2
พร้อมระบบสำรองข้อมูลอัตโนมัติขึ้น AWS S3 ทุกวัน

**เว็บไซต์จริง:** https://yourdomain.com <!-- TODO -->
**Docker Hub:** https://hub.docker.com/r/yourdockerhubuser/student-webapp <!-- TODO -->
**GitHub:** https://github.com/yourusername/dpu-ct519 <!-- TODO -->

| ผู้จัดทำ | รหัสนักศึกษา | รายวิชา |
|---|---|---|
| นายภูวสิษฏ์ เอี่ยมสร้อยงาม (Phuwasit Eiamsouyngam) | 66000000 <!-- TODO --> | CT519 Cloud Computing |

---

## 1. สถาปัตยกรรมระบบ

```
                    ผู้ใช้ (Browser)
                          |
                  https://yourdomain.com
                          |
                   [ DNS Provider ]
                A Record -> Elastic IP
                          |
        =============== AWS Cloud ===============
        |                                        |
        |   [ EC2 Instance : Ubuntu 22.04 ]      |
        |   Security Group : 22 / 80 / 443       |
        |                                        |
        |   +--------- Docker Engine ---------+  |
        |   |  nginx container  (80, 443)     |  |
        |   |          |  reverse proxy       |  |
        |   |  webapp container (5000)        |  |
        |   +---------------------------------+  |
        |             |  cron 02:00 น.           |
        |             v                          |
        |   backup_to_s3.sh  --(IAM Role)-->  [ S3 Bucket ]
        |                                     versioning + lifecycle
        =========================================
```

| องค์ประกอบ | เทคโนโลยี | หน้าที่ |
|---|---|---|
| Application | Python 3.11 + Flask | ให้บริการหน้าเว็บ 3 หน้า |
| WSGI Server | Gunicorn (2 workers) | รันแอปแบบ production |
| Reverse Proxy | Nginx 1.27 alpine | รับ 80/443 ส่งต่อไป `webapp:5000` |
| Container | Docker + Docker Compose | แพ็กเกจและจัดการบริการ |
| Compute | AWS EC2 t3.micro (Ubuntu 22.04) | เซิร์ฟเวอร์ + Elastic IP |
| Storage/Backup | AWS S3 (ap-southeast-1) | เก็บไฟล์สำรองรายวัน |
| Scheduler | cron บน EC2 | เรียกสคริปต์ backup 02:00 น. |

## 2. โครงสร้างโปรเจกต์

```
dpu-ct519/
├── app.py                       # Flask application + ข้อมูลนักศึกษา
├── requirements.txt
├── Dockerfile
├── .dockerignore
├── .gitignore
├── docker-compose.yml           # webapp + nginx
├── nginx/
│   ├── default.conf             # ใช้ตอนยังไม่มี SSL (HTTP 80)
│   └── default-ssl.conf.example # ใช้แทน default.conf หลังได้ใบรับรอง
├── scripts/
│   └── backup_to_s3.sh          # สคริปต์สำรองข้อมูลขึ้น S3
├── templates/
│   ├── base.html                # layout หลัก + เมนู
│   ├── index.html               # หน้า /
│   ├── about.html               # หน้า /about
│   └── myresearch.html          # หน้า /myresearch (1,100+ คำ)
├── static/css/style.css
├── Docker-S3.md                 # คู่มือปฏิบัติงานฉบับเต็ม
└── README.md
```

## 3. เส้นทาง (Routes)

| Path | คำอธิบาย |
|---|---|
| `/` | ชื่อ–สกุล รหัสนักศึกษา และข้อมูลเบื้องต้น |
| `/about` | ข้อมูลส่วนตัว งานอดิเรก กีฬาที่ชอบ ทักษะ |
| `/myresearch` | รายละเอียดงานวิจัยที่สนใจ (มากกว่า 500 คำ) |
| `/healthz` | Health check สำหรับ Docker `HEALTHCHECK` — คืน `{"status":"ok"}` |

## 4. การรันบนเครื่องตนเอง (Local Development)

**แบบ Python ตรง ๆ**

```bash
python3 -m venv venv
source venv/bin/activate          # Windows: venv\Scripts\activate
pip install -r requirements.txt
python app.py
# เปิด http://127.0.0.1:5000/
```

> macOS: พอร์ต 5000 มักถูก AirPlay Receiver ยึดไว้ ถ้าเจอ `Address already in use`
> ให้ปิด System Settings → General → AirDrop & Handoff → AirPlay Receiver หรือรันพอร์ตอื่น

**แบบ Docker**

```bash
docker build -t student-webapp:1.0 .
docker run -d --name webapp-test -p 8080:5000 student-webapp:1.0
curl -I http://localhost:8080/
curl http://localhost:8080/healthz
docker stop webapp-test && docker rm webapp-test
```

**แบบ Docker Compose (app + nginx)**

```bash
docker compose up -d --build
docker compose ps
curl -I http://localhost/
docker compose down
```

## 5. การสร้างและ Push Docker Image

```bash
docker login -u yourdockerhubuser
docker tag student-webapp:1.0 yourdockerhubuser/student-webapp:1.0
docker tag student-webapp:1.0 yourdockerhubuser/student-webapp:latest
docker push yourdockerhubuser/student-webapp:1.0
docker push yourdockerhubuser/student-webapp:latest
```

เครื่อง Apple Silicon (M1/M2/M3) ต้อง build ให้ตรงสถาปัตยกรรมของ EC2 (x86_64):

```bash
docker buildx build --platform linux/amd64 \
  -t yourdockerhubuser/student-webapp:1.0 --push .
```

## 6. การจดโดเมนและตั้งค่า DNS

| Type | Host | Value | TTL |
|---|---|---|---|
| A | `@` | Elastic IP ของ EC2 | 300 |
| A | `www` | Elastic IP ของ EC2 | 300 |

ตรวจสอบ: `dig @8.8.8.8 +short yourdomain.com` ต้องได้ Elastic IP
(ถ้าใช้ Cloudflare ให้ตั้ง Proxy status = **DNS only** ระหว่างขอใบรับรอง SSL)

## 7. การ Deploy ขึ้น AWS EC2

```bash
# 1) SSH เข้าเครื่อง
ssh -i ~/Downloads/student-key.pem ubuntu@<ELASTIC_IP>

# 2) ติดตั้ง Docker
curl -fsSL https://get.docker.com -o get-docker.sh && sudo sh get-docker.sh
sudo usermod -aG docker ubuntu && newgrp docker
sudo systemctl enable docker

# 3) ดึงโค้ดและรัน
sudo apt install -y git
git clone https://github.com/yourusername/dpu-ct519.git
cd dpu-ct519
nano nginx/default.conf          # แก้ server_name เป็นโดเมนจริง
docker compose up -d --build

# 4) ตรวจสอบ
docker compose ps
curl -I http://localhost/
```

**Security Group:** 22 (My IP), 80 (0.0.0.0/0), 443 (0.0.0.0/0)
**Instance:** t3.micro, Ubuntu Server 22.04 LTS, 8–20 GiB gp3, ผูก Elastic IP

## 8. การติดตั้ง HTTPS (Let's Encrypt)

```bash
mkdir -p certbot/conf certbot/www
docker run --rm \
  -v "$PWD/certbot/conf:/etc/letsencrypt" \
  -v "$PWD/certbot/www:/var/www/certbot" \
  certbot/certbot certonly --webroot -w /var/www/certbot \
  -d yourdomain.com -d www.yourdomain.com \
  --email your-email@example.com --agree-tos --no-eff-email

cp nginx/default-ssl.conf.example nginx/default.conf   # แก้โดเมนให้ถูกต้องก่อน
docker compose restart nginx
curl -I https://yourdomain.com
```

ต่ออายุอัตโนมัติ (ใบรับรองอายุ 90 วัน) — เพิ่มใน `crontab -e`:

```cron
0 3 * * 1 cd /home/ubuntu/dpu-ct519 && docker run --rm -v "$PWD/certbot/conf:/etc/letsencrypt" -v "$PWD/certbot/www:/var/www/certbot" certbot/certbot renew --quiet && docker compose restart nginx
```

## 9. ระบบสำรองข้อมูลขึ้น S3

- **Bucket:** `student-webapp-backup-66000000` (ap-southeast-1), Block Public Access เปิดครบ, Versioning = Enable
- **ความถี่:** ทุกวัน 02:00 น. (Asia/Bangkok) ผ่าน cron
- **สิทธิ์:** IAM Role `EC2-S3-Backup-Role` ผูกกับ instance — **ไม่มี access key อยู่ในโค้ด**
- **Lifecycle:** ย้ายไป Glacier Instant Retrieval ที่ 30 วัน, ลบที่ 180 วัน
- **สคริปต์:** `scripts/backup_to_s3.sh`

สิ่งที่สคริปต์ทำ: บีบอัดโปรเจกต์ทั้งก้อนเป็น `.tar.gz` → สร้าง SHA-256 checksum →
อัปโหลดขึ้น `s3://<bucket>/backups/YYYY/MM/` → `aws s3 sync` โฟลเดอร์ `templates/` และ `static/`
ไปที่ `s3://<bucket>/latest/` → ลบไฟล์ชั่วคราวที่เก่ากว่า 3 วัน

**ติดตั้งบน EC2**

```bash
chmod +x scripts/backup_to_s3.sh
sudo touch /var/log/webapp-backup.log
sudo chown ubuntu:ubuntu /var/log/webapp-backup.log
sudo timedatectl set-timezone Asia/Bangkok
sudo systemctl restart cron

./scripts/backup_to_s3.sh          # ทดสอบด้วยมือ 1 ครั้ง
aws s3 ls s3://student-webapp-backup-66000000/backups/ --recursive --human-readable
```

**ตั้ง cron** (`crontab -e`)

```cron
# Backup หน้าเว็บขึ้น S3 ทุกวัน เวลา 02:00 น.
0 2 * * * /home/ubuntu/dpu-ct519/scripts/backup_to_s3.sh >> /var/log/webapp-backup.log 2>&1
```

**วิธีกู้คืน (Restore)**

```bash
aws s3 ls s3://student-webapp-backup-66000000/backups/2026/08/
aws s3 cp s3://.../webapp-backup-2026-08-02_020000.tar.gz .
aws s3 cp s3://.../webapp-backup-2026-08-02_020000.tar.gz.sha256 .
sha256sum -c webapp-backup-2026-08-02_020000.tar.gz.sha256
tar -xzf webapp-backup-2026-08-02_020000.tar.gz
cd dpu-ct519 && docker compose up -d --build
```

## 10. การดูแลระบบ (Operations)

```bash
docker compose ps                # สถานะคอนเทนเนอร์
docker compose logs -f           # ดู log แบบ real-time
docker compose restart           # รีสตาร์ททั้งหมด
docker compose up -d --build     # build ใหม่หลังแก้โค้ด
docker stats                     # ดูการใช้ CPU/RAM
docker system prune -af          # คืนพื้นที่ดิสก์
tail -f /var/log/webapp-backup.log   # ดู log การ backup
crontab -l                       # ตรวจรายการ cron
```

อัปเดตเว็บหลังแก้โค้ด: `git pull origin main && docker compose up -d --build`

## 11. ปัญหาที่พบและวิธีแก้

| อาการ | สาเหตุ | วิธีแก้ |
|---|---|---|
| `Address already in use` พอร์ต 5000 บน macOS | AirPlay Receiver ยึดพอร์ตไว้ | ปิด AirPlay Receiver หรือรันพอร์ตอื่น |
| `502 Bad Gateway` | nginx ต่อ webapp ไม่ได้ | ตรวจ `proxy_pass http://webapp:5000;` และให้ทั้งสอง service อยู่ network `appnet` |
| `Connection timed out` | Security Group ไม่ได้เปิด 80 | เพิ่ม Inbound rule HTTP 80 จาก 0.0.0.0/0 |
| Certbot `challenge failed` | DNS ยังไม่ชี้มา / Cloudflare proxy เปิด | ตั้ง Proxy = DNS only, ตรวจ DNS, เปิดพอร์ต 80 |
| `aws: command not found` ใน cron | cron มี PATH สั้น | สคริปต์ตั้ง `export PATH="/usr/local/bin:/usr/bin:/bin"` ไว้แล้ว |
| Backup `AccessDenied` | IAM Role ยังไม่ผูก / ARN ผิด | `aws sts get-caller-identity` แล้วตรวจ policy |
| Cron ไม่ทำงานตามเวลา | EC2 ใช้เวลา UTC | `sudo timedatectl set-timezone Asia/Bangkok` |
| เว็บหายหลัง reboot | ไม่มี restart policy | ตั้ง `restart: unless-stopped` + `sudo systemctl enable docker` |

## 12. อ้างอิง

- Flask Documentation — https://flask.palletsprojects.com/
- Gunicorn Documentation — https://docs.gunicorn.org/
- Docker Docs: Dockerfile reference — https://docs.docker.com/reference/dockerfile/
- Docker Compose specification — https://docs.docker.com/compose/compose-file/
- Nginx reverse proxy guide — https://docs.nginx.com/nginx/admin-guide/web-server/reverse-proxy/
- AWS EC2 User Guide — https://docs.aws.amazon.com/ec2/
- AWS S3 User Guide — https://docs.aws.amazon.com/s3/
- AWS IAM roles for EC2 — https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_use_switch-role-ec2.html
- Let's Encrypt / Certbot — https://certbot.eff.org/
