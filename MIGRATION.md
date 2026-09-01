# Server Migration Runbook

Tài liệu này dùng để dựng lại server mới có cấu hình tương tự server hiện tại.

Mục tiêu:

* Không phải nhớ lại các lệnh đã chạy trên server cũ.
* Có thể dựng lại nhanh trên Debian 13.
* Không cần khôi phục toàn bộ dữ liệu server cũ.
* Không lưu secret trong repository này.

---

## 1. Những gì repository này chứa

Repository `server-infrastructure` chứa các cấu hình và script cần thiết để dựng lại phần infrastructure:

* Docker
* SSH hardening
* Kernel hardening
* Firewall
* Tailscale package
* Cloudflare Tunnel package
* unattended security updates
* các script kiểm tra hệ thống

Repository **không chứa secret**.

---

## 2. Không lưu vào Git

Tuyệt đối không commit:

* Coolify `APP_KEY`
* SSH private keys
* Cloudflare Tunnel token/credentials
* Tailscale auth key
* Database passwords
* Application `.env`
* API keys
* Docker secrets

Các secret chỉ cần lưu riêng nếu thực sự cần dùng lại.

---

# 3. Khi có SERVER MỚI

## Bước 1 — Cài Debian

Cài mới:

```text
Debian 13 (Trixie)
```

Không cần clone nguyên ổ đĩa của server cũ.

---

## Bước 2 — Clone repository

Trên server mới:

```bash
git clone git@github.com:iloveflo/server-infrastructure.git
cd server-infrastructure
```

---

## Bước 3 — Dựng infrastructure

Chạy:

```bash
sudo ./bootstrap.sh
```

Script sẽ thiết lập:

* Docker
* SSH
* Kernel hardening
* Firewall
* Tailscale package
* cloudflared package
* unattended security updates
* Avahi disabled

Firewall sẽ tự phát hiện interface mạng mặc định.

---

## Bước 4 — Thiết lập Tailscale

Server mới phải được đăng ký như một node mới.

Chạy xác thực Tailscale thủ công:

```bash
sudo tailscale up
```

Không copy machine identity của server cũ sang server mới.

---

## Bước 5 — Thiết lập Cloudflare Tunnel

Cài đặt `cloudflared` đã được thực hiện bởi `bootstrap.sh`.

Tunnel/credential được cấu hình riêng.

Không lưu token hoặc credential vào Git repository.

---

# 4. Cài Coolify

Cài **fresh Coolify** trên server mới.

Với nhu cầu học tập/demo, không nhất thiết phải restore Coolify instance cũ.

Có thể:

```text
Server mới
   ↓
Fresh Coolify
   ↓
Deploy lại application
```

---

# 5. Khi KHÔNG cần giữ Coolify cũ

Nếu server chỉ chạy:

* app demo
* project học tập
* website thử nghiệm
* database tạm thời

thì có thể bỏ qua:

* Coolify instance restore
* Coolify project migration
* Coolify deployment history
* Coolify credentials cũ

Chỉ cần cài Coolify mới rồi deploy application từ Git.

Đây là phương án đơn giản nhất.

---

# 6. Khi CẦN giữ nguyên Coolify

Chỉ cần thực hiện backup/restore Coolify khi muốn giữ:

* Projects
* Applications
* Services
* Settings
* Credentials
* Deployment history

Khi đó cần chuẩn bị riêng:

* Coolify instance backup
* Coolify `APP_KEY`
* Coolify SSH keys

Các secret này không nằm trong repository.

---

# 7. Database và application data

Database và persistent data có thể migrate riêng, không cần thực hiện cùng lúc với infrastructure.

Ví dụ:

```text
Server mới
├── Debian
├── Docker
├── Tailscale
├── Cloudflare
├── Coolify
└── Application
```

Sau đó mới chuyển:

```text
Database
Volume
Uploads
Persistent files
```

từng app một.

Với app demo, có thể đơn giản tạo database mới và seed lại dữ liệu nếu dữ liệu cũ không quan trọng.

---

# 8. Kiểm tra sau khi dựng server

Chạy:

```bash
sudo ./verify.sh
```

Kiểm tra:

* SSH
* Kernel hardening
* Firewall
* Docker
* Tailscale
* cloudflared
* unattended-upgrades

Sau đó kiểm tra external exposure bằng `nmap` từ một mạng bên ngoài.

---

# 9. Chuyển traffic sang server mới

Chỉ chuyển DNS/Cloudflare traffic sau khi:

```text
✅ Server mới hoạt động
✅ Coolify hoạt động
✅ Application hoạt động
✅ Database hoạt động nếu cần
✅ Tailscale hoạt động
✅ Cloudflare Tunnel hoạt động
✅ External scan đạt yêu cầu
```

Giữ server cũ một thời gian ngắn cho tới khi xác nhận server mới hoạt động ổn định.

---

# 10. Sau khi migration hoàn tất

Khi chắc chắn server mới hoạt động:

* Xóa node Tailscale cũ nếu không còn sử dụng.
* Tắt server cũ.
* Giữ backup cần thiết.
* Không xóa repository infrastructure.

---

# Tóm tắt

Với server học tập/demo:

```text
SERVER CŨ
    │
    ├── Git source code
    └── server-infrastructure
             │
             ▼
        SERVER MỚI
             │
             ▼
      Debian 13
             │
             ▼
     git clone repository
             │
             ▼
      sudo ./bootstrap.sh
             │
       ┌─────┼─────┐
       ▼     ▼     ▼
    Docker Tailscale Cloudflare
             │
             ▼
       Fresh Coolify
             │
             ▼
       Deploy app từ Git
             │
             ▼
       Migrate DB/data
       nếu thực sự cần
```

## Nguyên tắc

**Infrastructure có thể dựng lại từ Git.**

**Application có thể deploy lại từ Git.**

**Data chỉ backup/migrate khi cần.**

**Secret không nằm trong Git.**

Đối với server học tập/demo, không cần xây một hệ thống disaster recovery phức tạp nếu dữ liệu không quan trọng.
