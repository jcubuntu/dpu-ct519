# คู่มือวิธีการทำงาน (Step-by-Step)
## การสร้างและ Deploy Web Application 3 หน้า บน AWS EC2 ด้วย Docker พร้อม Backup ขึ้น AWS S3

> เอกสารนี้เป็นคู่มือปฏิบัติทีละขั้นตอน ตั้งแต่เขียนโค้ดจนถึงส่งงาน
> ผู้เรียนสามารถทำตามคำสั่งในเอกสารนี้ได้โดยตรง (คัดลอก–วางได้)

---

## สารบัญ

1. ภาพรวมงานและสถาปัตยกรรมระบบ
2. เตรียมเครื่องมือและบัญชีที่ต้องใช้
3. ขั้นที่ 1 — สร้าง Web Application 3 หน้า
4. ขั้นที่ 2 — สร้าง Dockerfile และทดสอบบนเครื่องตนเอง
5. ขั้นที่ 3 — สร้าง docker-compose.yml (App + Nginx)
6. ขั้นที่ 4 — ผลักโค้ดขึ้น GitHub และ Image ขึ้น Docker Hub
7. ขั้นที่ 5 — จดโดเมนจริง
8. ขั้นที่ 6 — สร้าง EC2 Instance บน AWS
9. ขั้นที่ 7 — ตั้งค่า DNS Record ให้ชี้มาที่ EC2
10. ขั้นที่ 8 — Deploy แอปขึ้น EC2 ด้วย Docker
11. ขั้นที่ 9 — ติดตั้ง HTTPS (Let's Encrypt)
12. ขั้นที่ 10 — สร้าง S3 Bucket และ IAM Role สำหรับ Backup
13. ขั้นที่ 11 — เขียนสคริปต์ Backup และตั้ง Cron วันละ 1 ครั้ง
14. ขั้นที่ 12 — เขียน README.md ให้ครบถ้วน
15. ขั้นที่ 13 — จัดทำไฟล์ PDF ที่ 1 และ PDF ที่ 2
16. Checklist ก่อนส่งงาน
17. ปัญหาที่พบบ่อยและวิธีแก้ (Troubleshooting)
18. ภาคผนวก — ตัวอย่างเนื้อหาหน้า /myresearch (500+ คำ)

---

## 1. ภาพรวมงานและสถาปัตยกรรมระบบ

### 1.1 สิ่งที่ต้องทำ

| ข้อกำหนด | รายละเอียด |
|---|---|
| Web App 3 หน้า | `/` แสดงชื่อ–รหัสนักศึกษา–ข้อมูลเบื้องต้น, `/about` ข้อมูลส่วนตัว/งานอดิเรก, `/myresearch` งานวิจัยที่สนใจ อย่างน้อย 500 คำ |
| Domain จริง | ต้องจดโดเมนและเข้าถึงเว็บด้วยชื่อโดเมนได้จริง |
| AWS EC2 + Docker | รันแอปในคอนเทนเนอร์บน EC2 |
| AWS S3 Backup | สำรองข้อมูลหน้าเว็บอย่างน้อยวันละ 1 ครั้ง |

### 1.2 ผังสถาปัตยกรรม (Architecture Diagram)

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

### 1.3 เทคโนโลยีที่เลือกใช้ในคู่มือนี้

- ภาษา/เฟรมเวิร์ก: **Python 3.11 + Flask** (เรียบง่าย เหมาะกับ 3 หน้า)
- WSGI Server: **Gunicorn**
- Reverse Proxy: **Nginx**
- Container: **Docker + Docker Compose**
- Cloud: **AWS EC2 (t3.micro / t2.micro)** และ **AWS S3**
- ระบบตั้งเวลา: **cron** บน EC2

> หมายเหตุ: หากถนัด Node.js/Express, PHP หรือ HTML ล้วน ก็สามารถใช้แทนได้ โดยแก้เฉพาะขั้นที่ 3–4 ส่วนขั้นตอน Docker/EC2/DNS/S3 เหมือนกันทั้งหมด

---

## 2. เตรียมเครื่องมือและบัญชีที่ต้องใช้

### 2.1 ซอฟต์แวร์บนเครื่องตนเอง

| รายการ | ใช้ทำอะไร | ตรวจสอบด้วยคำสั่ง |
|---|---|---|
| Git | จัดการซอร์สโค้ด | `git --version` |
| Docker Desktop / Docker Engine | สร้างและทดสอบ image | `docker --version` |
| Python 3.11+ | พัฒนาแอป (ถ้าอยากรันนอก Docker) | `python --version` |
| Text Editor (VS Code) | เขียนโค้ด | — |
| SSH Client | เข้า EC2 | `ssh -V` |

### 2.2 บัญชีที่ต้องสมัคร

1. **GitHub** — https://github.com
2. **Docker Hub** — https://hub.docker.com
3. **AWS Account** — https://aws.amazon.com (ถ้ามี AWS Academy / Learner Lab ให้ใช้ของสถาบัน)
4. **ผู้ให้บริการจดโดเมน** — เลือก 1 ราย เช่น Namecheap, Cloudflare Registrar, GoDaddy, หรือ .th ผ่าน THNIC

### 2.3 ข้อควรระวังเรื่องค่าใช้จ่าย

- ใช้ EC2 ชนิด **t3.micro/t2.micro** ที่อยู่ใน Free Tier
- ตั้ง **AWS Budget Alert** ที่ 1–5 USD เพื่อกันบิลบานปลาย
- **Elastic IP** ที่จองแล้วไม่ผูกกับ instance จะมีค่าใช้จ่าย ให้ผูกไว้เสมอ หรือ Release เมื่อเลิกใช้
- ปิด/ลบ instance เมื่อจบภาคการศึกษา

---

## 3. ขั้นที่ 1 — สร้าง Web Application 3 หน้า

### 3.1 สร้างโครงสร้างโปรเจกต์

```bash
mkdir student-webapp && cd student-webapp
mkdir -p templates static/css
```

โครงสร้างที่จะได้เมื่อทำเสร็จทั้งหมด:

```
student-webapp/
├── app.py
├── requirements.txt
├── Dockerfile
├── .dockerignore
├── docker-compose.yml
├── nginx/
│   └── default.conf
├── scripts/
│   └── backup_to_s3.sh
├── templates/
│   ├── base.html
│   ├── index.html
│   ├── about.html
│   └── myresearch.html
├── static/
│   └── css/style.css
└── README.md
```

### 3.2 ไฟล์ `requirements.txt`

```text
Flask==3.0.3
gunicorn==22.0.0
```

### 3.3 ไฟล์ `app.py`

```python
from flask import Flask, render_template

app = Flask(__name__)

STUDENT = {
    "name": "นายตัวอย่าง นามสมมติ",
    "name_en": "Mr. Example Surname",
    "student_id": "66000000",
    "program": "วิศวกรรมคอมพิวเตอร์",
    "faculty": "คณะวิศวกรรมศาสตร์",
    "email": "example@student.ac.th",
    "github": "https://github.com/yourusername",
}

@app.route("/")
def index():
    return render_template("index.html", s=STUDENT, page="home")

@app.route("/about")
def about():
    return render_template("about.html", s=STUDENT, page="about")

@app.route("/myresearch")
def myresearch():
    return render_template("myresearch.html", s=STUDENT, page="research")

@app.route("/healthz")
def healthz():
    return {"status": "ok"}, 200

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
```

> `/healthz` ไม่ใช่ข้อกำหนดของงาน แต่มีประโยชน์มากตอนตรวจสอบว่าคอนเทนเนอร์ทำงานอยู่หรือไม่

### 3.4 ไฟล์ `templates/base.html`

```html
<!DOCTYPE html>
<html lang="th">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>{% block title %}Student Web App{% endblock %}</title>
  <link rel="stylesheet" href="{{ url_for('static', filename='css/style.css') }}">
</head>
<body>
  <nav>
    <a href="/" class="{{ 'active' if page=='home' }}">หน้าแรก</a>
    <a href="/about" class="{{ 'active' if page=='about' }}">เกี่ยวกับฉัน</a>
    <a href="/myresearch" class="{{ 'active' if page=='research' }}">งานวิจัยที่สนใจ</a>
  </nav>
  <main>
    {% block content %}{% endblock %}
  </main>
  <footer>
    <p>&copy; 2026 {{ s.name }} ({{ s.student_id }})</p>
  </footer>
</body>
</html>
```

### 3.5 ไฟล์ `templates/index.html` (หน้า `/`)

```html
{% extends "base.html" %}
{% block title %}หน้าแรก | {{ s.name }}{% endblock %}
{% block content %}
<h1>{{ s.name }}</h1>
<p class="subtitle">{{ s.name_en }}</p>
<table>
  <tr><th>รหัสนักศึกษา</th><td>{{ s.student_id }}</td></tr>
  <tr><th>สาขาวิชา</th><td>{{ s.program }}</td></tr>
  <tr><th>คณะ</th><td>{{ s.faculty }}</td></tr>
  <tr><th>อีเมล</th><td>{{ s.email }}</td></tr>
  <tr><th>GitHub</th><td><a href="{{ s.github }}">{{ s.github }}</a></td></tr>
</table>
<p>ยินดีต้อนรับสู่เว็บไซต์ส่วนตัว จัดทำขึ้นเพื่อประกอบการเรียนรายวิชา Cloud Computing
โดย deploy ผ่าน Docker บน AWS EC2 และสำรองข้อมูลอัตโนมัติไปยัง AWS S3</p>
{% endblock %}
```

### 3.6 ไฟล์ `templates/about.html` (หน้า `/about`)

```html
{% extends "base.html" %}
{% block title %}เกี่ยวกับฉัน | {{ s.name }}{% endblock %}
{% block content %}
<h1>เกี่ยวกับฉัน</h1>

<h2>งานอดิเรก</h2>
<ul>
  <li>ประกอบและเขียนโปรแกรมหุ่นยนต์ / IoT ด้วย ESP32</li>
  <li>ถ่ายภาพแนวสถาปัตยกรรมและ Street Photography</li>
  <li>อ่านบทความวิชาการด้าน Computer Vision</li>
</ul>

<h2>กีฬาที่ชอบ</h2>
<ul>
  <li>แบดมินตัน — เล่นสัปดาห์ละ 2 ครั้ง</li>
  <li>ว่ายน้ำ — ท่าฟรีสไตล์และกบ</li>
  <li>ปั่นจักรยานทางไกลช่วงวันหยุด</li>
</ul>

<h2>ทักษะ</h2>
<ul>
  <li>ภาษาโปรแกรม: Python, C/C++, JavaScript</li>
  <li>เครื่องมือ: Docker, Git, Linux, AWS (EC2, S3)</li>
</ul>

<h2>เป้าหมาย</h2>
<p>ต้องการพัฒนาความสามารถด้าน Cloud-native application และนำเทคโนโลยี
Container มาประยุกต์กับงานวิจัยด้านหุ่นยนต์ในอนาคต</p>
{% endblock %}
```

> **ปรับเนื้อหาให้เป็นข้อมูลจริงของตนเอง** ห้ามส่งข้อมูลตัวอย่างนี้ตรง ๆ

### 3.7 ไฟล์ `templates/myresearch.html` (หน้า `/myresearch`)

ใช้โครงนี้ แล้วนำเนื้อหาจาก **ภาคผนวก (หัวข้อ 18)** มาใส่ หรือเขียนงานวิจัยที่ตนเองสนใจจริง ๆ ความยาว **ไม่น้อยกว่า 500 คำ**

```html
{% extends "base.html" %}
{% block title %}งานวิจัยที่สนใจ | {{ s.name }}{% endblock %}
{% block content %}
<h1>งานวิจัยที่สนใจ</h1>
<p class="subtitle">หัวข้อ: ...ใส่ชื่อหัวข้อวิจัย...</p>

<h2>1. ที่มาและความสำคัญ</h2>
<p>...</p>

<h2>2. ทฤษฎีและงานวิจัยที่เกี่ยวข้อง</h2>
<p>...</p>

<h2>3. วิธีดำเนินการวิจัย</h2>
<p>...</p>

<h2>4. ผลที่คาดว่าจะได้รับ</h2>
<p>...</p>

<h2>เอกสารอ้างอิง</h2>
<ol>
  <li>...</li>
</ol>
{% endblock %}
```

**วิธีนับจำนวนคำเพื่อยืนยันว่าเกิน 500 คำ**

```bash
# นับคำจากไฟล์ HTML (ตัด tag ออกก่อน)
sed -e 's/<[^>]*>//g' templates/myresearch.html | wc -w
```

> ภาษาไทยไม่มีเว้นวรรคระหว่างคำ `wc -w` จะนับได้น้อยกว่าความจริง
> แนะนำให้วางข้อความลง Google Docs แล้วดู **เครื่องมือ > จำนวนคำ**
> หรือเขียนหน้า `/myresearch` เป็นภาษาอังกฤษเพื่อให้ตรวจนับง่ายและชัดเจน

### 3.8 ไฟล์ `static/css/style.css`

```css
:root { --brand:#0b5fff; --bg:#f6f8fb; --ink:#16202c; }
* { box-sizing:border-box; }
body { margin:0; font-family:"Sarabun","Segoe UI",sans-serif;
       background:var(--bg); color:var(--ink); line-height:1.7; }
nav { background:var(--brand); padding:14px 24px; }
nav a { color:#fff; text-decoration:none; margin-right:22px; font-weight:600; }
nav a.active { text-decoration:underline; }
main { max-width:860px; margin:32px auto; background:#fff;
       padding:32px 40px; border-radius:12px;
       box-shadow:0 2px 12px rgba(0,0,0,.06); }
h1 { color:var(--brand); margin-top:0; }
h2 { border-left:4px solid var(--brand); padding-left:10px; }
.subtitle { color:#5a6b7d; }
table { border-collapse:collapse; width:100%; margin:16px 0; }
th, td { border:1px solid #dde3ea; padding:10px 12px; text-align:left; }
th { background:#eef3ff; width:180px; }
footer { text-align:center; color:#7a8794; padding:24px; font-size:.9rem; }
@media (max-width:640px){ main{padding:20px;margin:16px;} }
```

### 3.9 ทดสอบบนเครื่องตนเอง (ยังไม่ใช้ Docker)

```bash
python -m venv venv
source venv/bin/activate       # Windows: venv\Scripts\activate
pip install -r requirements.txt
python app.py
```

เปิดเบราว์เซอร์ที่ `http://127.0.0.1:5000/` , `/about` , `/myresearch`
ตรวจว่าครบ 3 หน้า และเมนูลิงก์ถูกต้อง

---

## 4. ขั้นที่ 2 — สร้าง Dockerfile และทดสอบบนเครื่องตนเอง

### 4.1 ไฟล์ `Dockerfile`

```dockerfile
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
```

**อธิบายทีละคำสั่ง (ใช้เขียนลง PDF ที่ 1):**

| คำสั่ง | ความหมาย |
|---|---|
| `FROM python:3.11-slim` | ใช้ base image Python เวอร์ชันเล็ก ลดขนาด image |
| `ENV PYTHONUNBUFFERED=1` | ให้ log แสดงผลทันที ไม่ค้างใน buffer |
| `WORKDIR /app` | กำหนดโฟลเดอร์ทำงานภายในคอนเทนเนอร์ |
| `COPY requirements.txt` ก่อน `COPY . .` | ใช้ Docker layer cache — ถ้าโค้ดเปลี่ยนแต่ dependency ไม่เปลี่ยน จะไม่ต้อง `pip install` ใหม่ |
| `USER appuser` | ไม่รันด้วยสิทธิ์ root ลดความเสี่ยงด้านความปลอดภัย |
| `EXPOSE 5000` | ประกาศพอร์ตที่แอปใช้ |
| `HEALTHCHECK` | ให้ Docker ตรวจสุขภาพคอนเทนเนอร์อัตโนมัติ |
| `CMD gunicorn ...` | ใช้ Gunicorn เป็น production server แทน Flask dev server |

### 4.2 ไฟล์ `.dockerignore`

```text
venv/
__pycache__/
*.pyc
.git/
.gitignore
.env
*.md
certbot/
```

### 4.3 Build และทดสอบ

```bash
# Build image
docker build -t student-webapp:1.0 .

# ดู image ที่ได้
docker images | grep student-webapp

# รันทดสอบ
docker run -d --name webapp-test -p 8080:5000 student-webapp:1.0

# ตรวจสอบ
curl -I http://localhost:8080/
curl http://localhost:8080/healthz
docker logs webapp-test

# เก็บกวาดหลังทดสอบ
docker stop webapp-test && docker rm webapp-test
```

เปิดเบราว์เซอร์ `http://localhost:8080/` ต้องเห็นหน้าเว็บครบ 3 หน้า
**ถ่ายภาพหน้าจอขั้นตอนนี้เก็บไว้ใส่ PDF ที่ 1**

---

## 5. ขั้นที่ 3 — สร้าง docker-compose.yml (App + Nginx)

### 5.1 ไฟล์ `nginx/default.conf`

```nginx
server {
    listen 80;
    server_name yourdomain.com www.yourdomain.com;

    # สำหรับ Let's Encrypt ตรวจสอบความเป็นเจ้าของโดเมน
    location /.well-known/acme-challenge/ {
        root /var/www/certbot;
    }

    location / {
        proxy_pass         http://webapp:5000;
        proxy_set_header   Host              $host;
        proxy_set_header   X-Real-IP         $remote_addr;
        proxy_set_header   X-Forwarded-For   $proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto $scheme;
    }
}
```

### 5.2 ไฟล์ `docker-compose.yml`

```yaml
services:
  webapp:
    build: .
    image: yourdockerhubuser/student-webapp:1.0
    container_name: student-webapp
    restart: unless-stopped
    expose:
      - "5000"
    networks:
      - appnet

  nginx:
    image: nginx:1.27-alpine
    container_name: student-nginx
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx:/etc/nginx/conf.d:ro
      - ./certbot/conf:/etc/letsencrypt:ro
      - ./certbot/www:/var/www/certbot
    depends_on:
      - webapp
    networks:
      - appnet

networks:
  appnet:
    driver: bridge
```

**อธิบายจุดสำคัญ:**

- `webapp` ใช้ `expose` ไม่ใช่ `ports` → เข้าถึงได้เฉพาะภายในเครือข่าย Docker เท่านั้น ปลอดภัยกว่า
- `nginx` เป็นตัวเดียวที่เปิดสู่ภายนอก (80/443) ทำหน้าที่ reverse proxy
- `restart: unless-stopped` → คอนเทนเนอร์กลับมาทำงานเองเมื่อ EC2 reboot
- `networks: appnet` → ให้ nginx เรียก `http://webapp:5000` ผ่านชื่อ service ได้

### 5.3 ทดสอบ compose บนเครื่องตนเอง

```bash
docker compose up -d --build
docker compose ps
curl -I http://localhost/
docker compose logs -f nginx
docker compose down
```

---

## 6. ขั้นที่ 4 — ผลักโค้ดขึ้น GitHub และ Image ขึ้น Docker Hub

### 6.1 สร้าง Repository บน GitHub

1. เข้า https://github.com/new
2. Repository name: `student-webapp` → **Public** → Create repository

### 6.2 ไฟล์ `.gitignore`

```text
venv/
__pycache__/
*.pyc
.env
certbot/
*.log
```

### 6.3 Push โค้ด

```bash
git init
git add .
git commit -m "feat: student web app with 3 pages, Docker and Nginx"
git branch -M main
git remote add origin https://github.com/yourusername/student-webapp.git
git push -u origin main
```

### 6.4 Push Image ขึ้น Docker Hub

```bash
# 1) ล็อกอิน (ใช้ Access Token แทนรหัสผ่านจะปลอดภัยกว่า)
docker login -u yourdockerhubuser

# 2) ติดแท็ก
docker tag student-webapp:1.0 yourdockerhubuser/student-webapp:1.0
docker tag student-webapp:1.0 yourdockerhubuser/student-webapp:latest

# 3) Push
docker push yourdockerhubuser/student-webapp:1.0
docker push yourdockerhubuser/student-webapp:latest
```

> **สร้าง Access Token:** Docker Hub → Account Settings → Security → New Access Token
> ลิงก์ที่ต้องส่ง: `https://hub.docker.com/r/yourdockerhubuser/student-webapp`

**ถ้าเครื่องเป็น Apple Silicon (M1/M2/M3)** ต้อง build ให้ตรงสถาปัตยกรรมของ EC2 (x86_64):

```bash
docker buildx build --platform linux/amd64 \
  -t yourdockerhubuser/student-webapp:1.0 --push .
```

---

## 7. ขั้นที่ 5 — จดโดเมนจริง

### 7.1 เลือกผู้ให้บริการ

| ผู้ให้บริการ | จุดเด่น | ราคาโดยประมาณ/ปี |
|---|---|---|
| Cloudflare Registrar | ราคาต้นทุน + DNS ฟรีเร็วมาก | ~10 USD (.com) |
| Namecheap | ปีแรกราคาถูก โดเมน `.xyz`/`.site` ถูกมาก | 1–12 USD |
| GoDaddy | ใช้งานง่าย มีโปรโมชัน | 1–15 USD |
| AWS Route 53 | รวมศูนย์กับ AWS จัดการง่าย | ~12 USD + 0.50 USD/hosted zone/เดือน |
| THNIC (.in.th / .ac.th) | โดเมนไทย | ~350–856 บาท |

> งบจำกัดให้เลือกนามสกุล `.xyz`, `.site`, `.online` ซึ่งบางช่วงราคาปีแรกไม่ถึง 50 บาท

### 7.2 ขั้นตอนการจด (ทั่วไป)

1. ค้นหาชื่อโดเมนที่ต้องการ เช่น `phuwasit-cloud.xyz`
2. เพิ่มลงตะกร้า → เลือกระยะเวลา 1 ปี
3. **เปิด WHOIS Privacy** (ส่วนใหญ่ฟรี) เพื่อซ่อนข้อมูลส่วนตัว
4. ชำระเงินด้วยบัตรเครดิต/เดบิตที่รองรับ
5. **ยืนยันอีเมล (ICANN Verification)** — สำคัญมาก ถ้าไม่ยืนยันภายใน 15 วัน โดเมนจะถูกระงับ
6. บันทึกภาพหน้าจอ: หน้าใบเสร็จ + หน้า Domain List ที่แสดงว่าโดเมนเป็นของเรา → **ใส่ใน PDF ที่ 1**

---

## 8. ขั้นที่ 6 — สร้าง EC2 Instance บน AWS

### 8.1 สร้าง Key Pair

1. AWS Console → **EC2** → เมนูซ้าย **Key Pairs** → *Create key pair*
2. Name: `student-key` , Type: **RSA** , Format: **.pem** (Windows ที่ใช้ PuTTY เลือก `.ppk`)
3. ไฟล์จะดาวน์โหลดอัตโนมัติ **เก็บให้ดี ดาวน์โหลดซ้ำไม่ได้**

```bash
# บน macOS/Linux ต้องตั้งสิทธิ์ไฟล์
chmod 400 ~/Downloads/student-key.pem
```

### 8.2 สร้าง Security Group

EC2 → **Security Groups** → *Create security group*

- Name: `student-web-sg`
- **Inbound rules:**

| Type | Protocol | Port | Source | เหตุผล |
|---|---|---|---|---|
| SSH | TCP | 22 | **My IP** | เข้าจัดการเซิร์ฟเวอร์ (อย่าเปิด 0.0.0.0/0) |
| HTTP | TCP | 80 | 0.0.0.0/0 | ให้ผู้ใช้เข้าเว็บ + ตรวจสอบ Let's Encrypt |
| HTTPS | TCP | 443 | 0.0.0.0/0 | เข้าเว็บผ่าน SSL |

- **Outbound:** All traffic → 0.0.0.0/0 (ค่าเริ่มต้น)

### 8.3 Launch Instance

EC2 → **Instances** → *Launch instances*

| ช่อง | ค่าที่เลือก |
|---|---|
| Name | `student-webapp-server` |
| AMI | **Ubuntu Server 22.04 LTS (64-bit x86)** |
| Instance type | **t3.micro** หรือ **t2.micro** (Free Tier) |
| Key pair | `student-key` |
| Network settings | เลือก existing security group → `student-web-sg` |
| Storage | 8–20 GiB gp3 |

กด **Launch instance** แล้วรอสถานะเป็น *Running* + Status check 2/2

### 8.4 จอง Elastic IP (สำคัญมาก)

Public IP ปกติจะ **เปลี่ยนทุกครั้งที่ stop/start** ทำให้ DNS ชี้ผิด ต้องใช้ Elastic IP

1. EC2 → **Elastic IPs** → *Allocate Elastic IP address* → Allocate
2. เลือก IP ที่ได้ → *Actions* → **Associate Elastic IP address**
3. Resource type: Instance → เลือก `student-webapp-server` → Associate
4. **จด IP นี้ไว้** เช่น `13.250.xxx.xxx` จะใช้ในขั้นที่ 7

### 8.5 SSH เข้า EC2

```bash
ssh -i ~/Downloads/student-key.pem ubuntu@13.250.xxx.xxx
```

ครั้งแรกจะถามยืนยัน fingerprint ให้พิมพ์ `yes`

### 8.6 ติดตั้ง Docker บน EC2

```bash
# อัปเดตระบบ
sudo apt update && sudo apt upgrade -y

# ติดตั้ง Docker Engine + Compose plugin (สคริปต์ทางการ)
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# ให้ผู้ใช้ ubuntu ใช้ docker ได้โดยไม่ต้อง sudo
sudo usermod -aG docker ubuntu
newgrp docker      # หรือออกแล้ว ssh เข้าใหม่

# ตรวจสอบ
docker --version
docker compose version
sudo systemctl enable docker      # ให้ Docker เริ่มเองเมื่อ reboot
```

---

## 9. ขั้นที่ 7 — ตั้งค่า DNS Record ให้ชี้มาที่ EC2

### 9.1 Record ที่ต้องสร้าง

| Type | Host / Name | Value | TTL |
|---|---|---|---|
| **A** | `@` | `13.250.xxx.xxx` (Elastic IP) | 300 |
| **A** | `www` | `13.250.xxx.xxx` | 300 |

> ทางเลือก: ใช้ `CNAME` `www` → `yourdomain.com` แทน A record ที่สอง ก็ได้เช่นกัน

### 9.2 วิธีทำในผู้ให้บริการยอดนิยม

**Namecheap:** Domain List → Manage → **Advanced DNS** → Add New Record → เลือก A Record → Host `@` → Value = Elastic IP → Save

**Cloudflare:** เลือกโดเมน → **DNS** → Add record → Type `A`, Name `@`, IPv4 = Elastic IP
- ช่วงติดตั้ง SSL ให้ตั้ง **Proxy status = DNS only (เมฆสีเทา)** ก่อน มิฉะนั้น Certbot จะยืนยันโดเมนไม่ผ่าน

**AWS Route 53:** Hosted zones → เลือกโดเมน → Create record → Record type `A` → Value = Elastic IP
- ถ้าจดโดเมนที่อื่น ต้องนำ **NS records 4 ตัว** ของ Route 53 ไปตั้งที่ผู้ให้บริการต้นทางด้วย

### 9.3 ตรวจสอบว่า DNS ทำงานแล้ว

```bash
# ตรวจจากเครื่องตนเอง
nslookup yourdomain.com
dig +short yourdomain.com

# ตรวจจาก DNS สาธารณะ
dig @8.8.8.8 +short yourdomain.com
```

ผลลัพธ์ต้องเป็น Elastic IP ของเรา
DNS Propagation ใช้เวลา **5 นาที – 24 ชั่วโมง** ระหว่างรอสามารถทำขั้นที่ 8 ไปก่อนได้

**บันทึกภาพหน้าจอ:** หน้าตั้งค่า DNS + ผลลัพธ์ `nslookup` → **ใส่ใน PDF ที่ 1**

---

## 10. ขั้นที่ 8 — Deploy แอปขึ้น EC2 ด้วย Docker

มี 2 วิธี เลือกวิธีใดวิธีหนึ่ง (แนะนำวิธี A เพราะแก้ไข config ได้ง่าย)

### 10.1 วิธี A — Clone จาก GitHub แล้ว build บน EC2

```bash
# บน EC2
sudo apt install -y git
git clone https://github.com/yourusername/student-webapp.git
cd student-webapp

# แก้ server_name ใน nginx ให้เป็นโดเมนจริง
nano nginx/default.conf

# สร้างและรัน
docker compose up -d --build

# ตรวจสอบ
docker compose ps
curl -I http://localhost/
```

### 10.2 วิธี B — Pull image สำเร็จรูปจาก Docker Hub

แก้ `docker-compose.yml` บน EC2 โดยลบ `build: .` ออก เหลือแค่ `image:`

```yaml
services:
  webapp:
    image: yourdockerhubuser/student-webapp:1.0
    container_name: student-webapp
    restart: unless-stopped
    expose:
      - "5000"
    networks:
      - appnet
```

```bash
docker compose pull
docker compose up -d
```

### 10.3 ทดสอบเข้าจากภายนอก

```bash
curl -I http://yourdomain.com
```

เปิดเบราว์เซอร์:
- `http://yourdomain.com/`
- `http://yourdomain.com/about`
- `http://yourdomain.com/myresearch`

**ถ้าเข้าไม่ได้ ให้ไล่ตรวจตามลำดับ:**

```bash
docker compose ps          # คอนเทนเนอร์ running ไหม
docker compose logs nginx  # nginx error อะไร
docker compose logs webapp # แอป error อะไร
sudo ss -tlnp | grep -E ':80|:443'   # พอร์ตเปิดจริงไหม
```
แล้วตรวจ Security Group ว่าเปิด 80/443 จาก 0.0.0.0/0 หรือยัง

### 10.4 คำสั่งที่ใช้บ่อยในการดูแลระบบ

```bash
docker compose restart          # รีสตาร์ททั้งหมด
docker compose down             # หยุดและลบคอนเทนเนอร์
docker compose up -d --build    # build ใหม่หลังแก้โค้ด
docker compose logs -f          # ดู log แบบ real-time
docker stats                    # ดูการใช้ CPU/RAM
docker system prune -af         # ลบ image/cache ที่ไม่ใช้ (คืนพื้นที่ดิสก์)
```

**อัปเดตเว็บหลังแก้โค้ด (workflow ประจำวัน):**

```bash
git pull origin main
docker compose up -d --build
```

---

## 11. ขั้นที่ 9 — ติดตั้ง HTTPS (Let's Encrypt)

> ไม่ได้บังคับในโจทย์ แต่ทำแล้วได้คะแนนความสมบูรณ์ และเบราว์เซอร์จะไม่ขึ้นคำเตือน "Not secure"

### 11.1 ขอใบรับรองครั้งแรก

```bash
cd ~/student-webapp
mkdir -p certbot/conf certbot/www

docker run --rm \
  -v "$PWD/certbot/conf:/etc/letsencrypt" \
  -v "$PWD/certbot/www:/var/www/certbot" \
  certbot/certbot certonly --webroot \
  -w /var/www/certbot \
  -d yourdomain.com -d www.yourdomain.com \
  --email your-email@example.com --agree-tos --no-eff-email
```

> เงื่อนไข: DNS ต้องชี้มาที่ EC2 เรียบร้อยแล้ว และ nginx ต้องรันอยู่ที่พอร์ต 80

### 11.2 แก้ `nginx/default.conf` ให้รองรับ HTTPS

```nginx
server {
    listen 80;
    server_name yourdomain.com www.yourdomain.com;

    location /.well-known/acme-challenge/ { root /var/www/certbot; }
    location / { return 301 https://$host$request_uri; }
}

server {
    listen 443 ssl;
    http2 on;
    server_name yourdomain.com www.yourdomain.com;

    ssl_certificate     /etc/letsencrypt/live/yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/yourdomain.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;

    location / {
        proxy_pass         http://webapp:5000;
        proxy_set_header   Host              $host;
        proxy_set_header   X-Real-IP         $remote_addr;
        proxy_set_header   X-Forwarded-For   $proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto $scheme;
    }
}
```

```bash
docker compose restart nginx
curl -I https://yourdomain.com
```

### 11.3 ต่ออายุอัตโนมัติ (ใบรับรองมีอายุ 90 วัน)

```bash
crontab -e
```

เพิ่มบรรทัด:

```cron
0 3 * * 1 cd /home/ubuntu/student-webapp && docker run --rm -v "$PWD/certbot/conf:/etc/letsencrypt" -v "$PWD/certbot/www:/var/www/certbot" certbot/certbot renew --quiet && docker compose restart nginx
```

---

## 12. ขั้นที่ 10 — สร้าง S3 Bucket และ IAM Role สำหรับ Backup

### 12.1 สร้าง S3 Bucket

AWS Console → **S3** → *Create bucket*

| ช่อง | ค่า |
|---|---|
| Bucket name | `student-webapp-backup-66000000` (ต้องไม่ซ้ำทั้งโลก) |
| Region | `ap-southeast-1` (Singapore) — ให้ตรงกับ EC2 |
| Block Public Access | **เปิดทั้งหมด (Block all)** — ข้อมูล backup ไม่ควรเปิดสาธารณะ |
| Bucket Versioning | **Enable** — กันไฟล์ถูกเขียนทับ |
| Encryption | SSE-S3 (ค่าเริ่มต้น) |

### 12.2 ตั้ง Lifecycle Rule (ลดค่าใช้จ่าย)

Bucket → **Management** → *Create lifecycle rule*

- Rule name: `backup-retention`
- Scope: prefix `backups/`
- Transition: ย้ายไป **Glacier Instant Retrieval** เมื่ออายุ 30 วัน
- Expiration: **ลบเมื่ออายุ 180 วัน**

### 12.3 สร้าง IAM Policy

IAM → **Policies** → *Create policy* → เลือกแท็บ **JSON**

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowListBucket",
      "Effect": "Allow",
      "Action": ["s3:ListBucket"],
      "Resource": "arn:aws:s3:::student-webapp-backup-66000000"
    },
    {
      "Sid": "AllowObjectWrite",
      "Effect": "Allow",
      "Action": ["s3:PutObject", "s3:GetObject"],
      "Resource": "arn:aws:s3:::student-webapp-backup-66000000/*"
    }
  ]
}
```

ตั้งชื่อ Policy: `StudentWebappBackupPolicy`

> หลัก **Least Privilege** — ให้สิทธิ์เท่าที่จำเป็นเท่านั้น ไม่ใช้ `AmazonS3FullAccess`

### 12.4 สร้าง IAM Role และผูกกับ EC2 (วิธีที่ปลอดภัยที่สุด)

1. IAM → **Roles** → *Create role*
2. Trusted entity: **AWS service** → Use case: **EC2** → Next
3. เลือก policy `StudentWebappBackupPolicy` → Next
4. Role name: `EC2-S3-Backup-Role` → Create role
5. กลับไป EC2 → เลือก instance → *Actions* → **Security** → **Modify IAM role** → เลือก `EC2-S3-Backup-Role` → Update

> **ห้ามใส่ Access Key / Secret Key ลงในโค้ดหรือ push ขึ้น GitHub เด็ดขาด**
> การใช้ IAM Role ทำให้ EC2 ได้ credential ชั่วคราวอัตโนมัติ ไม่ต้องเก็บคีย์ใด ๆ

### 12.5 ติดตั้ง AWS CLI บน EC2 และทดสอบสิทธิ์

```bash
sudo apt install -y unzip
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip -q awscliv2.zip
sudo ./aws/install
aws --version

# ทดสอบว่า Role ทำงาน (ต้องไม่ error)
aws sts get-caller-identity
aws s3 ls s3://student-webapp-backup-66000000/
```

---

## 13. ขั้นที่ 11 — เขียนสคริปต์ Backup และตั้ง Cron วันละ 1 ครั้ง

### 13.1 ไฟล์ `scripts/backup_to_s3.sh`

```bash
#!/usr/bin/env bash
# ============================================================
#  backup_to_s3.sh
#  สำรองข้อมูลหน้าเว็บ (source code + templates + static)
#  ขึ้น AWS S3 วันละ 1 ครั้ง
# ============================================================
set -euo pipefail

# สำคัญ: cron มี PATH สั้นมาก (/usr/bin:/bin) ต้องเติม /usr/local/bin เอง
# มิฉะนั้นจะเจอ error "aws: command not found"
export PATH="/usr/local/bin:/usr/bin:/bin"

# ---------- ตั้งค่า ----------
APP_DIR="/home/ubuntu/student-webapp"
BUCKET="student-webapp-backup-66000000"
REGION="ap-southeast-1"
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

# ---------- 2) สำรองรายชื่อ Docker image ----------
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
```

### 13.2 ติดตั้งและทดสอบสคริปต์

```bash
cd ~/student-webapp
chmod +x scripts/backup_to_s3.sh
sudo touch /var/log/webapp-backup.log
sudo chown ubuntu:ubuntu /var/log/webapp-backup.log

# ทดสอบรันด้วยมือ 1 ครั้ง
./scripts/backup_to_s3.sh

# ตรวจว่าไฟล์ขึ้น S3 จริง
aws s3 ls s3://student-webapp-backup-66000000/backups/ --recursive --human-readable
```

**ถ่ายภาพหน้าจอผลลัพธ์นี้ + หน้า S3 Console ที่มีไฟล์ → ใส่ใน PDF ที่ 1**

### 13.3 ตั้ง Cron ให้ทำงานวันละ 1 ครั้ง

```bash
crontab -e
```

เพิ่มบรรทัดนี้ (รันทุกวันเวลา 02:00 น. ตามเวลาเซิร์ฟเวอร์):

```cron
# Backup หน้าเว็บขึ้น S3 ทุกวัน เวลา 02:00 น.
0 2 * * * /home/ubuntu/student-webapp/scripts/backup_to_s3.sh >> /var/log/webapp-backup.log 2>&1
```

**อธิบายรูปแบบ cron:** `นาที ชั่วโมง วันที่ เดือน วันในสัปดาห์`
`0 2 * * *` = นาทีที่ 0 ของชั่วโมงที่ 2 ทุกวัน ทุกเดือน ทุกวันในสัปดาห์

**ตั้งเขตเวลาเซิร์ฟเวอร์เป็นเวลาไทย** (ค่าเริ่มต้น EC2 เป็น UTC):

```bash
sudo timedatectl set-timezone Asia/Bangkok
timedatectl            # ตรวจสอบ
sudo systemctl restart cron
```

### 13.4 ตรวจสอบว่า cron ทำงานจริง

```bash
crontab -l                          # ดูรายการ cron ทั้งหมด
grep CRON /var/log/syslog | tail -20   # ดู log ว่า cron ถูกเรียก
tail -f /var/log/webapp-backup.log     # ดู log ของสคริปต์เรา
```

> **เคล็ดลับตอนทำเอกสาร:** ตั้ง cron เป็น `*/5 * * * *` (ทุก 5 นาที) ชั่วคราวเพื่อพิสูจน์ว่าทำงาน
> ถ่ายภาพหน้าจอเก็บไว้ แล้วค่อยเปลี่ยนกลับเป็น `0 2 * * *` ตามโจทย์

### 13.5 วิธีกู้คืนข้อมูล (Restore) — ควรอธิบายใน PDF ด้วย

```bash
# 1) ดูรายการ backup ทั้งหมด
aws s3 ls s3://student-webapp-backup-66000000/backups/2026/08/

# 2) ดาวน์โหลดไฟล์ที่ต้องการ
aws s3 cp s3://student-webapp-backup-66000000/backups/2026/08/webapp-backup-2026-08-02_020000.tar.gz .

# 3) ตรวจสอบความสมบูรณ์
aws s3 cp s3://student-webapp-backup-66000000/backups/2026/08/webapp-backup-2026-08-02_020000.tar.gz.sha256 .
sha256sum -c webapp-backup-2026-08-02_020000.tar.gz.sha256

# 4) แตกไฟล์และ deploy ใหม่
tar -xzf webapp-backup-2026-08-02_020000.tar.gz
cd student-webapp && docker compose up -d --build
```

---

## 14. ขั้นที่ 12 — เขียน README.md ให้ครบถ้วน

ไฟล์ `README.md` คือหนึ่งในสิ่งที่ต้องส่ง และมักถูกให้คะแนนสูง ใช้โครงนี้:

````markdown
# Student Web Application — Cloud Deployment Project

เว็บแอปพลิเคชันส่วนบุคคล 3 หน้า Deploy ด้วย Docker บน AWS EC2
พร้อมระบบสำรองข้อมูลอัตโนมัติขึ้น AWS S3 ทุกวัน

**เว็บไซต์จริง:** https://yourdomain.com
**Docker Hub:** https://hub.docker.com/r/yourdockerhubuser/student-webapp

| ผู้จัดทำ | รหัสนักศึกษา | รายวิชา |
|---|---|---|
| ชื่อ–สกุล | 66000000 | XXXXXX Cloud Computing |

---

## 1. สถาปัตยกรรมระบบ
(ใส่ผังสถาปัตยกรรม + คำอธิบายองค์ประกอบ)

## 2. โครงสร้างโปรเจกต์
(แสดง tree ของไฟล์)

## 3. เส้นทาง (Routes)
| Path | คำอธิบาย |
|---|---|
| `/` | ชื่อ รหัสนักศึกษา และข้อมูลเบื้องต้น |
| `/about` | ข้อมูลส่วนตัว งานอดิเรก กีฬาที่ชอบ |
| `/myresearch` | รายละเอียดงานวิจัยที่สนใจ (500+ คำ) |

## 4. การรันบนเครื่องตนเอง (Local Development)
```bash
git clone https://github.com/yourusername/student-webapp.git
cd student-webapp
docker compose up -d --build
# เปิด http://localhost
```

## 5. การสร้างและ Push Docker Image
(คำสั่ง build / tag / push)

## 6. การจดโดเมนและตั้งค่า DNS
(ผู้ให้บริการ, ตาราง DNS record, ภาพหน้าจอ)

## 7. การ Deploy ขึ้น AWS EC2
(สเปก instance, security group, ขั้นตอน SSH, ติดตั้ง Docker, docker compose up)

## 8. การติดตั้ง HTTPS
(คำสั่ง certbot และการต่ออายุอัตโนมัติ)

## 9. ระบบสำรองข้อมูลขึ้น S3
- Bucket: `student-webapp-backup-66000000` (ap-southeast-1)
- ความถี่: ทุกวัน 02:00 น. (Asia/Bangkok) ผ่าน cron
- สิทธิ์: IAM Role `EC2-S3-Backup-Role` (least privilege, ไม่มี access key ในโค้ด)
- Lifecycle: ย้าย Glacier IR ที่ 30 วัน, ลบที่ 180 วัน
- สคริปต์: `scripts/backup_to_s3.sh`
- วิธีกู้คืน: (ใส่คำสั่ง restore)

## 10. การดูแลระบบ (Operations)
(คำสั่งดู log, restart, อัปเดตเวอร์ชัน)

## 11. ปัญหาที่พบและวิธีแก้
(สรุปสิ่งที่เจอจริงระหว่างทำงาน)

## 12. อ้างอิง
(เอกสาร Docker / AWS / Flask ที่ใช้)
````

**เกณฑ์ตรวจสอบ README ที่ดี**

- [ ] มีลิงก์เว็บจริงและกดเข้าได้
- [ ] มีลิงก์ Docker Hub
- [ ] คนอื่นทำตามแล้ว deploy ซ้ำได้จริงโดยไม่ต้องถามเพิ่ม
- [ ] มีภาพผังสถาปัตยกรรม
- [ ] ไม่มี secret / access key อยู่ในไฟล์ใด ๆ ของ repo

---

## 15. ขั้นที่ 13 — จัดทำไฟล์ PDF ที่ 1 และ PDF ที่ 2

### 15.1 PDF ที่ 1 — เอกสารการออกแบบและการติดตั้ง

โครงเรื่องที่แนะนำ (ประมาณ 15–25 หน้า):

| บท | เนื้อหา | หลักฐานที่ต้องแนบ |
|---|---|---|
| ปก | ชื่อ–สกุล รหัสนักศึกษา รายวิชา อาจารย์ผู้สอน วันที่ | — |
| 1 | บทนำ / ขอบเขตงาน / เครื่องมือที่ใช้ | — |
| 2 | การออกแบบ Web App: ผัง sitemap 3 หน้า, wireframe, โครงสร้างไฟล์ | ภาพ wireframe |
| 3 | การพัฒนา: อธิบาย `app.py`, routes, template inheritance | โค้ดสำคัญ |
| 4 | Dockerfile: อธิบายทีละบรรทัด + ผล `docker build` | Terminal screenshot |
| 5 | Docker Compose: อธิบาย service, network, reverse proxy | ผล `docker compose ps` |
| 6 | Docker Hub: ขั้นตอน push + ลิงก์ repository | หน้า Docker Hub |
| 7 | การจดโดเมน: ผู้ให้บริการ ราคา ขั้นตอน | ใบเสร็จ + หน้า domain list |
| 8 | DNS Record: ตาราง record + ผล `nslookup`/`dig` | หน้าตั้งค่า DNS |
| 9 | AWS EC2: สเปก, Security Group, Elastic IP, ติดตั้ง Docker | หน้า Console + terminal |
| 10 | Deploy: ขั้นตอน clone/pull + `docker compose up` + ผลทดสอบ | terminal + curl |
| 11 | HTTPS: ขั้นตอน certbot + ผลลัพธ์กุญแจล็อกในเบราว์เซอร์ | screenshot |
| 12 | Backup S3: bucket, IAM role, policy JSON, สคริปต์, cron, ผลลัพธ์ไฟล์ใน S3 | หน้า S3 + `crontab -l` + log |
| 13 | การกู้คืนข้อมูล (Restore) | terminal |
| 14 | ปัญหาที่พบและวิธีแก้ไข | — |
| 15 | สรุปผลและข้อเสนอแนะ | — |
| ภาคผนวก | ซอร์สโค้ดทั้งหมด, ลิงก์ GitHub / Docker Hub / เว็บไซต์ | — |

### 15.2 PDF ที่ 2 — เอกสารแสดงหน้าเว็บที่ใช้งานจริง

ต้องเป็นภาพหน้าจอที่ **เห็น URL bar แสดงชื่อโดเมนจริง** ชัดเจน

1. หน้า `/` — เต็มหน้าจอ (desktop)
2. หน้า `/about` — เต็มหน้าจอ
3. หน้า `/myresearch` — เต็มหน้าจอ (ถ้ายาวให้แบ่ง 2–3 ภาพต่อเนื่อง)
4. ภาพแสดง **กุญแจล็อก HTTPS** และรายละเอียดใบรับรอง
5. ภาพมุมมองมือถือ (Responsive) — ใช้ DevTools โหมด Device Toolbar
6. ภาพผลตรวจสอบ เช่น `curl -I https://yourdomain.com` แสดง `HTTP/2 200`

**วิธีถ่ายภาพหน้าเว็บเต็มหน้า (Full-page screenshot) ใน Chrome**
กด `F12` → กด `Ctrl+Shift+P` (Mac: `Cmd+Shift+P`) → พิมพ์ `Capture full size screenshot` → Enter

**วิธีรวมภาพเป็น PDF**
- Windows: เลือกภาพทั้งหมด → คลิกขวา → Print → เลือกเครื่องพิมพ์ *Microsoft Print to PDF*
- macOS: เลือกภาพใน Preview → File → Print → PDF → Save as PDF
- หรือใส่ใน Word/Google Docs พร้อมคำบรรยายใต้ภาพ แล้ว Export เป็น PDF

**ตั้งชื่อไฟล์ให้ชัดเจน** เช่น
`66000000_ชื่อสกุล_PDF1_Design-and-Deployment.pdf`
`66000000_ชื่อสกุล_PDF2_Website-Screenshots.pdf`

---

## 16. Checklist ก่อนส่งงาน

### ด้านเว็บแอปพลิเคชัน
- [ ] หน้า `/` แสดงชื่อ รหัสนักศึกษา และข้อมูลเบื้องต้นครบ
- [ ] หน้า `/about` มีข้อมูลส่วนตัว/งานอดิเรก/กีฬา
- [ ] หน้า `/myresearch` มีเนื้อหา **ไม่น้อยกว่า 500 คำ** (นับยืนยันแล้ว)
- [ ] ทั้ง 3 หน้าเปิดได้จริง ไม่มี 404/500
- [ ] แสดงผลได้ดีบนมือถือ

### ด้าน Domain และ DNS
- [ ] จดโดเมนจริงเรียบร้อย ยืนยันอีเมล ICANN แล้ว
- [ ] A Record ชี้มาที่ Elastic IP ของ EC2
- [ ] เข้าเว็บด้วยชื่อโดเมนได้ (ทั้ง `yourdomain.com` และ `www.yourdomain.com`)
- [ ] มี HTTPS (ถ้าทำ)

### ด้าน EC2 และ Docker
- [ ] EC2 instance สถานะ Running และผูก Elastic IP แล้ว
- [ ] Security Group เปิด 22 (My IP), 80, 443
- [ ] คอนเทนเนอร์ทั้งหมด status = Up
- [ ] ตั้ง `restart: unless-stopped` แล้ว (ทดสอบด้วยการ reboot EC2 หนึ่งครั้ง)
- [ ] Docker Hub มี image และตั้งเป็น Public

### ด้าน Backup S3
- [ ] S3 Bucket สร้างแล้ว Block Public Access เปิดครบ
- [ ] IAM Role ผูกกับ EC2 แล้ว (ไม่มี access key ในโค้ด)
- [ ] สคริปต์ backup รันด้วยมือแล้วสำเร็จ มีไฟล์อยู่ใน S3
- [ ] Cron ตั้งไว้ `0 2 * * *` และ timezone ถูกต้อง
- [ ] มีหลักฐาน log การ backup อย่างน้อย 2 วันติดกัน
- [ ] ทดสอบ restore แล้วใช้งานได้จริง

### ด้านเอกสารที่ต้องส่ง
- [ ] ลิงก์ GitHub repository (Public) + README.md ครบถ้วน
- [ ] ลิงก์ Docker Hub repository
- [ ] PDF ที่ 1 — การออกแบบและการติดตั้ง
- [ ] PDF ที่ 2 — ภาพหน้าเว็บที่ใช้งานจริง
- [ ] ตรวจแล้วว่าไม่มี password / access key / .pem หลุดใน repo

---

## 17. ปัญหาที่พบบ่อยและวิธีแก้ (Troubleshooting)

| อาการ | สาเหตุที่พบบ่อย | วิธีแก้ |
|---|---|---|
| เข้าเว็บด้วย IP ได้ แต่ด้วยโดเมนไม่ได้ | DNS ยังไม่ propagate หรือใส่ A record ผิด | `dig @8.8.8.8 yourdomain.com` แล้วรอ / แก้ record ให้ Host เป็น `@` |
| `Connection timed out` | Security Group ไม่ได้เปิดพอร์ต 80 | เพิ่ม Inbound rule HTTP 80 จาก 0.0.0.0/0 |
| `502 Bad Gateway` | nginx ต่อ webapp ไม่ได้ | ตรวจ `proxy_pass http://webapp:5000;` ให้ตรงชื่อ service และอยู่ network เดียวกัน |
| `Permission denied (publickey)` ตอน SSH | สิทธิ์ไฟล์ .pem ไม่ถูก หรือใช้ user ผิด | `chmod 400 key.pem` และใช้ `ubuntu@` สำหรับ Ubuntu AMI |
| `docker: permission denied` | ผู้ใช้ยังไม่อยู่ในกลุ่ม docker | `sudo usermod -aG docker ubuntu` แล้ว logout/login ใหม่ |
| Certbot ล้มเหลว `challenge failed` | DNS ยังไม่ชี้มา / Cloudflare proxy เปิดอยู่ / พอร์ต 80 ปิด | ปิด proxy เป็น DNS only, ตรวจ DNS, เปิดพอร์ต 80 |
| `aws: command not found` ใน cron | cron ไม่มี PATH เหมือน shell ปกติ | ใส่ path เต็ม `/usr/local/bin/aws` ในสคริปต์ หรือเพิ่ม `PATH=` ที่หัว crontab |
| Backup ล้มเหลว `AccessDenied` | IAM Role ยังไม่ผูก หรือ policy ผิด bucket | `aws sts get-caller-identity` ตรวจ role, ตรวจ ARN ใน policy |
| Cron ไม่ทำงานตามเวลาที่ตั้ง | เซิร์ฟเวอร์เป็นเวลา UTC | `sudo timedatectl set-timezone Asia/Bangkok` |
| EC2 ดิสก์เต็ม | image/log สะสม | `docker system prune -af` และ `sudo journalctl --vacuum-size=100M` |
| หน้าเว็บไม่อัปเดตหลังแก้โค้ด | ใช้ image เดิม / เบราว์เซอร์ cache | `docker compose up -d --build` และกด `Ctrl+F5` |
| เว็บหายหลัง reboot EC2 | ไม่ได้ตั้ง restart policy | ใส่ `restart: unless-stopped` และ `sudo systemctl enable docker` |
| IP เปลี่ยนหลัง stop/start | ไม่ได้ใช้ Elastic IP | จอง Elastic IP แล้ว Associate กับ instance |

---

## 18. ภาคผนวก — ตัวอย่างโครงเนื้อหาหน้า `/myresearch` (มากกว่า 500 คำ)

> ตัวอย่างหัวข้อ: **"การประยุกต์ใช้ Edge Computing ร่วมกับ Deep Learning สำหรับการตรวจจับข้อบกพร่องในสายการผลิตแบบเวลาจริง"**
> ใช้เป็นโครงเท่านั้น นักศึกษาควรเขียนหัวข้อที่ตนสนใจจริงด้วยสำนวนของตนเอง

**1. ที่มาและความสำคัญของปัญหา (ประมาณ 150 คำ)**
อธิบายบริบทของอุตสาหกรรมการผลิตในยุค Industry 4.0 ที่ต้องการการตรวจสอบคุณภาพชิ้นงานด้วยความเร็วสูง ระบุปัญหาของการตรวจสอบด้วยสายตามนุษย์ซึ่งมีอัตราความผิดพลาดสูงเมื่อทำงานต่อเนื่องเป็นเวลานาน และปัญหาของการส่งข้อมูลภาพทั้งหมดขึ้นประมวลผลบนคลาวด์ซึ่งเกิดความหน่วง (latency) และมีค่าใช้จ่ายด้านแบนด์วิดท์สูง จึงนำไปสู่แนวคิดการประมวลผลที่ขอบเครือข่าย (Edge Computing)

**2. วัตถุประสงค์ของการวิจัย (ประมาณ 60 คำ)**
เขียนเป็นข้อ 3–4 ข้อ เช่น (1) เพื่อพัฒนาแบบจำลองโครงข่ายประสาทเทียมขนาดเล็กที่ทำงานบนอุปกรณ์ Edge ได้ (2) เพื่อเปรียบเทียบสมรรถนะระหว่างการประมวลผลบน Edge กับ Cloud (3) เพื่อประเมินความแม่นยำและเวลาตอบสนองของระบบที่พัฒนาขึ้น

**3. ทฤษฎีและงานวิจัยที่เกี่ยวข้อง (ประมาณ 150 คำ)**
กล่าวถึง Convolutional Neural Network และสถาปัตยกรรมน้ำหนักเบา เช่น MobileNetV3, EfficientNet-Lite, YOLO รุ่นเล็ก อธิบายเทคนิคการลดขนาดแบบจำลอง ได้แก่ Quantization, Pruning และ Knowledge Distillation รวมถึงกล่าวถึงแพลตฟอร์มฮาร์ดแวร์ที่ใช้ เช่น NVIDIA Jetson Nano, Raspberry Pi 5 ร่วมกับ Coral TPU สรุปงานวิจัยก่อนหน้า 3–5 เรื่องพร้อมชี้ให้เห็นช่องว่างของงานวิจัย (research gap) ที่ผู้วิจัยจะเข้าไปเติมเต็ม

**4. วิธีดำเนินการวิจัย (ประมาณ 150 คำ)**
อธิบายเป็นขั้นตอน: การเก็บรวบรวมชุดข้อมูลภาพชิ้นงานทั้งแบบปกติและแบบมีข้อบกพร่อง การกำกับข้อมูล (labeling) การเพิ่มข้อมูล (data augmentation) การฝึกแบบจำลองบนเครื่องเซิร์ฟเวอร์ที่มี GPU การแปลงแบบจำลองเป็นรูปแบบ TensorRT หรือ TensorFlow Lite การติดตั้งลงอุปกรณ์ Edge และการออกแบบระบบสื่อสารด้วย MQTT เพื่อส่งเฉพาะผลสรุปขึ้นคลาวด์ ระบุตัวชี้วัดที่ใช้ประเมิน เช่น Accuracy, Precision, Recall, F1-Score, Inference Time (ms) และ Frames Per Second

**5. ผลที่คาดว่าจะได้รับ (ประมาณ 80 คำ)**
ระบุประโยชน์เชิงวิชาการและเชิงอุตสาหกรรม เช่น ได้ต้นแบบระบบตรวจจับข้อบกพร่องที่มีความแม่นยำไม่น้อยกว่าร้อยละ 95 มีเวลาตอบสนองต่ำกว่า 50 มิลลิวินาที ลดปริมาณข้อมูลที่ต้องส่งขึ้นคลาวด์ได้มากกว่าร้อยละ 90 และสามารถขยายผลไปใช้กับสายการผลิตประเภทอื่นได้

**6. เอกสารอ้างอิง**
ใส่รายการอ้างอิงอย่างน้อย 5 รายการ ในรูปแบบ IEEE หรือ APA พร้อมปีที่พิมพ์และ DOI/URL

> **หมายเหตุสำคัญเรื่องจำนวนคำ:** ถ้าเขียนตามโครงข้างต้นครบทุกหัวข้อจะได้ประมาณ 600–700 คำ
> เมื่อเขียนเสร็จให้นำข้อความไปวางใน Google Docs แล้วตรวจที่เมนู **เครื่องมือ > จำนวนคำ**
> เพื่อยืนยันว่าเกิน 500 คำ และควรถ่ายภาพหน้าจอผลการนับคำแนบไว้ใน PDF ที่ 1 เป็นหลักฐาน

---

## สรุปลำดับการทำงานทั้งหมดโดยย่อ

```
1. เขียนโค้ดเว็บ 3 หน้า        ->  ทดสอบ localhost:5000
2. เขียน Dockerfile            ->  docker build / docker run
3. เขียน docker-compose.yml    ->  docker compose up -d
4. Push GitHub + Docker Hub
5. จดโดเมนจริง                 ->  ยืนยันอีเมล ICANN
6. สร้าง EC2 + Elastic IP      ->  ติดตั้ง Docker
7. ตั้ง DNS A Record           ->  nslookup ตรวจสอบ
8. Deploy บน EC2               ->  เข้าเว็บด้วยโดเมนได้
9. ติดตั้ง HTTPS (Certbot)
10. สร้าง S3 + IAM Role
11. เขียนสคริปต์ backup        ->  ตั้ง cron 0 2 * * *
12. เขียน README.md ให้ครบ
13. ทำ PDF ที่ 1 และ PDF ที่ 2
14. ตรวจ Checklist -> ส่งงาน
```

---

*จัดทำเป็นคู่มือประกอบการทำงาน — ปรับชื่อโดเมน ชื่อผู้ใช้ และรหัสนักศึกษาให้เป็นของตนเองก่อนใช้งานจริง*
