# 🚀 IaC Project: OWASP JuiceShop on OpenStack

Đây là project Infrastructure as Code (IaC) để deploy ứng dụng **OWASP JuiceShop** trên OpenStack sử dụng **Terraform** và **Ansible**.

---

## 📋 Mục lục

- [Giới thiệu](#-giới-thiệu)
- [Kiến trúc](#-kiến-trúc)
- [Yêu cầu hệ thống](#-yêu-cầu-hệ-thống)
- [Cấu trúc Project](#-cấu-trúc-project)
- [Hướng dẫn sử dụng](#-hướng-dẫn-sử-dụng)
- [Cấu hình chi tiết](#-cấu-hình-chi-tiết)
- [Clean Up](#-clean-up)
- [Xử lý sự cố](#-xử-lý-sự-cố)
- [FAQ](#-faq)

---

## 📖 Giới thiệu

### OWASP JuiceShop là gì?

**OWASP JuiceShop** là ứng dụng web vulnerable được thiết kế cho mục đích:
- 🎯 Học tập và thực hành bảo mật web
- 🔍 Thử nghiệm các kỹ thuật penetration testing
- 📚 Hiểu các lỗ hổng OWASP Top 10

### Công nghệ sử dụng

| Công nghệ | Mục đích |
|-----------|----------|
| **Terraform** | Quản lý infrastructure (VM, Security Group, Keypair) |
| **Ansible** | Cấu hình VM và deploy Docker + JuiceShop |
| **Docker** | Container runtime cho JuiceShop |
| **OpenStack** | Cloud platform (Kolla deployment) |

### Quy trình hoạt động

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│   Terraform  │───▶│   Ansible    │───▶│  JuiceShop   │
│  (Tạo VM)    │    │(Cài Docker)  │    │  (Running)   │
└──────────────┘    └──────────────┘    └──────────────┘
```

---

## 🏗️ Kiến trúc

```
┌─────────────────────────────────────────────────────────────┐
│                     OpenStack Cloud                          │
│  ┌────────────────────────────────────────────────────────┐ │
│  │                   Network: public1                      │ │
│  │  ┌──────────────────────────────────────────────────┐  │ │
│  │  │         Security Group: juiceshop-sg              │  │ │
│  │  │         ┌─ Port 22 (SSH)                          │  │ │
│  │  │         ├─ Port 80 (HTTP)                         │  │ │
│  │  │         ├─ Port 3000 (JuiceShop)                  │  │ │
│  │  │         └─ ICMP (Ping)                            │  │ │
│  │  │  ┌────────────────────────────────────────────┐  │  │ │
│  │  │  │         VM: juiceshop-server                │  │  │ │
│  │  │  │         Image: ubuntu-22.04                 │  │  │ │
│  │  │  │         Flavor: m1.small (2GB RAM)          │  │  │ │
│  │  │  │  ┌──────────────────────────────────────┐  │  │  │ │
│  │  │  │  │              Docker                   │  │  │  │ │
│  │  │  │  │  ┌────────────────────────────────┐  │  │  │  │ │
│  │  │  │  │  │   bkimminich/juice-shop:latest │  │  │  │  │ │
│  │  │  │  │  │          Port: 3000            │  │  │  │  │ │
│  │  │  │  │  └────────────────────────────────┘  │  │  │  │ │
│  │  │  │  └──────────────────────────────────────┘  │  │  │ │
│  │  │  └────────────────────────────────────────────┘  │  │ │
│  │  └──────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

---

## ⚙️ Yêu cầu hệ thống

### 1. Công cụ cần cài đặt

| Tool | Version | Kiểm tra | Cài đặt |
|------|---------|----------|---------|
| Terraform | >= 1.0.0 | `terraform version` | Xem bên dưới |
| Ansible | >= 2.9 | `ansible --version` | `pip install ansible` |
| OpenStack CLI | Latest | `openstack --version` | `pip install python-openstackclient` |

### 2. Yêu cầu OpenStack

File credentials phải tồn tại tại: `/etc/kolla/zerotrust-openrc.sh`

**Resources có sẵn trên hệ thống:**

| Resource | Giá trị | Mô tả |
|----------|---------|-------|
| **Image** | `ubuntu-22.04` | Ubuntu 22.04 LTS |
| **Flavor** | `m1.small` | 2GB RAM, 10GB Disk, 1 vCPU |
| **Network** | `public1` | Provider network |

### 3. SSH Key

Script sẽ **tự động tạo SSH key** nếu chưa có. Hoặc tạo thủ công:

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""
```

### 4. Cài đặt công cụ (nếu chưa có)

<details>
<summary>📦 Click để xem hướng dẫn cài đặt</summary>

#### Cài Terraform (Ubuntu/Debian):

```bash
# Thêm HashiCorp GPG key
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

# Thêm repository
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list

# Cài đặt
sudo apt update && sudo apt install terraform -y
```

#### Cài Ansible và OpenStack CLI:

```bash
pip install ansible python-openstackclient
```

</details>

---

## 📁 Cấu trúc Project

```
IaC/
├── 📄 all-in-one.sh                  # ⭐ Script chính - chạy 1 lần để deploy
├── 📄 README.md                      # Tài liệu hướng dẫn
├── 📄 .gitignore                     # Git ignore rules
│
├── 📁 terraform/                     # Infrastructure as Code
│   ├── versions.tf                   # Provider & version constraints
│   ├── variables.tf                  # Input variables với default values
│   ├── main.tf                       # Resources (VM, SG, Keypair)
│   ├── outputs.tf                    # Output values (IP, URL, SSH command)
│   └── terraform.tfvars.example      # Ví dụ file config
│
├── 📁 ansible/                       # Configuration Management
│   ├── ansible.cfg                   # Ansible settings
│   ├── 📁 inventory/
│   │   └── hosts.ini.tpl             # Inventory template
│   └── 📁 playbooks/
│       ├── deploy-juiceshop.yml      # ⭐ Deploy Docker + JuiceShop
│       └── destroy-juiceshop.yml     # Cleanup container
│
└── 📁 scripts/
    └── generate-inventory.sh         # Helper script
```

---

## 🚀 Hướng dẫn sử dụng

### ⭐ Quick Start (Khuyến nghị)

```bash
# 1. Di chuyển vào thư mục project
cd /home/deployer/IaC

# 2. Chạy deploy
./all-in-one.sh
```

### 🧙 Interactive Wizard

Script sử dụng **Interactive Wizard** - sẽ dừng lại ở mỗi bước để bạn chọn hoặc nhập giá trị:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🚀 INTERACTIVE SETUP
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📝 STEP 1: Instance Name
   Enter a name for your VM instance.
   Instance name [juiceshop-server]: my-juice-server
   ✓ Instance name: my-juice-server

🖼️  STEP 2: Select Image
   Available images:
     [1] cirros-0.6.3
     [2] ubuntu-22.04        ← mặc định
     [3] Fedora-CoreOS-35
   Select image number [2]: ↵ (Enter để chọn mặc định)
   ✓ Selected image: ubuntu-22.04

⚙️  STEP 3: Select Flavor (VM Size)
   Available flavors:
     [1] nano            │ RAM: 1GB   │ vCPUs: 1 │ Disk: 5GB
     [2] m1.small        │ RAM: 2GB   │ vCPUs: 1 │ Disk: 10GB  ← mặc định
     [3] m1.medium       │ RAM: 4GB   │ vCPUs: 2 │ Disk: 30GB
     [4] m1.large        │ RAM: 8GB   │ vCPUs: 4 │ Disk: 50GB
   Select flavor number [2]: 3
   ✓ Selected flavor: m1.medium

🌐 STEP 4: Select Network
   Available networks:
     [1] public1          ← mặc định
     [2] net-dmz
     [3] my-net
   Select network number [1]: ↵
   ✓ Selected network: public1

🔑 STEP 5: SSH Keypair Name
   Enter a name for the SSH keypair.
   Keypair name [juiceshop-key]: ↵
   ✓ Keypair name: juiceshop-key

🛡️  STEP 6: Security Group Name
   Enter a name for the security group.
   Security group name [juiceshop-sg]: ↵
   ✓ Security group name: juiceshop-sg

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📋 CONFIGURATION SUMMARY
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Instance Name:     my-juice-server
  Image:             ubuntu-22.04
  Flavor:            m1.medium
  Network:           public1
  Keypair Name:      juiceshop-key
  Security Group:    juiceshop-sg

Proceed with deployment? (yes/no): yes
```

**Tính năng:**
- ✅ Nhấn **Enter** để sử dụng giá trị mặc định (hiển thị trong `[brackets]`)
- ✅ Tự động lấy danh sách **images**, **flavors**, **networks** từ OpenStack
- ✅ Hiển thị chi tiết RAM, vCPU, Disk cho mỗi flavor
- ✅ Xác nhận cấu hình trước khi deploy
- ✅ Tự động tạo file `terraform.tfvars`

### Các lệnh của all-in-one.sh

| Lệnh | Mô tả |
|------|-------|
| `./all-in-one.sh` | Deploy với Interactive Wizard (mặc định) |
| `./all-in-one.sh deploy` | Deploy với Interactive Wizard |
| `./all-in-one.sh status` | Xem trạng thái deployment |
| `./all-in-one.sh destroy` | ⚠️ Xóa toàn bộ resources |
| `./all-in-one.sh help` | Hiển thị trợ giúp |

### Ví dụ Output khi Deploy thành công

```
╔══════════════════════════════════════════════════════════════════╗
║                   🎉 DEPLOYMENT COMPLETE! 🎉                     ║
╚══════════════════════════════════════════════════════════════════╝

  Instance Name:  my-juice-server
  Instance IP:    192.168.1.100

  JuiceShop URL:  http://192.168.1.100:3000

  SSH Command:    ssh ubuntu@192.168.1.100

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Note: JuiceShop may take 1-2 minutes to fully start after deployment.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

---

### Cách 2: Chạy từng bước thủ công

<details>
<summary>📋 Click để xem hướng dẫn chi tiết</summary>

#### Bước 1: Source OpenStack credentials

```bash
source /etc/kolla/zerotrust-openrc.sh

# Kiểm tra kết nối
openstack token issue
```

#### Bước 2: Deploy infrastructure với Terraform

```bash
cd /home/deployer/IaC/terraform

# Khởi tạo Terraform
terraform init

# Xem trước changes
terraform plan

# Apply changes
terraform apply -auto-approve

# Lấy IP của instance
terraform output
```

#### Bước 3: Tạo Ansible inventory

```bash
cd /home/deployer/IaC

# Lấy IP từ Terraform
INSTANCE_IP=$(cd terraform && terraform output -raw instance_ip)

# Tạo inventory file
cat > ansible/inventory/hosts.ini << EOF
[juiceshop]
${INSTANCE_IP} ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/id_rsa

[juiceshop:vars]
ansible_python_interpreter=/usr/bin/python3
EOF

echo "Instance IP: ${INSTANCE_IP}"
```

#### Bước 4: Đợi VM sẵn sàng

```bash
# Đợi khoảng 1-2 phút để VM boot xong
# Hoặc test SSH connection
ssh -o StrictHostKeyChecking=no ubuntu@${INSTANCE_IP} "echo 'VM Ready!'"
```

#### Bước 5: Deploy JuiceShop với Ansible

```bash
cd /home/deployer/IaC/ansible

# Chạy playbook
ansible-playbook playbooks/deploy-juiceshop.yml -v
```

#### Bước 6: Truy cập JuiceShop

```bash
echo "🎉 Access JuiceShop at: http://${INSTANCE_IP}:3000"
```

</details>

---

## ⚙️ Cấu hình chi tiết

### Interactive Wizard vs Manual Config

| Phương pháp | Mô tả |
|-------------|-------|
| **Interactive Wizard** (mặc định) | Script hỏi từng bước, tự động tạo `terraform.tfvars` |
| **Manual Config** | Tạo file `terraform.tfvars` trước, script sẽ sử dụng nếu có |

### Giá trị mặc định (Có thể thay đổi trong wizard)

| Variable | Default Value | Mô tả |
|----------|---------------|-------|
| `instance_name` | `juiceshop-server` | Tên VM |
| `flavor_name` | `m1.small` | 2GB RAM, 10GB Disk |
| `image_name` | `ubuntu-22.04` | Ubuntu 22.04 LTS |
| `network_name` | `public1` | Provider network |
| `keypair_name` | `juiceshop-key` | Tên SSH keypair |
| `security_group_name` | `juiceshop-sg` | Tên security group |
| `use_floating_ip` | `false` | Sử dụng floating IP |

### Tùy chỉnh cấu hình (Nếu cần)

```bash
# Copy file example
cp terraform/terraform.tfvars.example terraform/terraform.tfvars

# Chỉnh sửa
nano terraform/terraform.tfvars
```

Nội dung file `terraform/terraform.tfvars`:

```hcl
# Tên VM
instance_name = "juiceshop-server"

# Flavor - chọn 1 trong các giá trị:
# - "nano"      : 1GB RAM, 5GB Disk
# - "m1.small"  : 2GB RAM, 10GB Disk (khuyến nghị)
# - "m1.medium" : 4GB RAM, 30GB Disk
# - "m1.large"  : 8GB RAM, 50GB Disk
flavor_name = "m1.small"

# Image Ubuntu
image_name = "ubuntu-22.04"

# Network - chọn 1 trong các giá trị có sẵn:
# - "public1"
# - "net-dmz"
# - "my-net"
network_name = "public1"

# SSH keypair
keypair_name = "juiceshop-key"
public_key_path = "~/.ssh/id_rsa.pub"

# Security group
security_group_name = "juiceshop-sg"

# Floating IP (bật nếu cần IP public riêng)
use_floating_ip = false
floating_ip_pool = "public"
```

### Xem resources có sẵn trên OpenStack

```bash
# Source credentials
source /etc/kolla/zerotrust-openrc.sh

# Liệt kê images
openstack image list

# Liệt kê flavors
openstack flavor list

# Liệt kê networks
openstack network list
```

---

## 🔧 Xử lý sự cố

### ❌ Lỗi 1: "OpenStack credentials not found"

**Nguyên nhân:** File credentials không tồn tại hoặc sai đường dẫn

**Giải pháp:**
```bash
# Kiểm tra file tồn tại
ls -la /etc/kolla/zerotrust-openrc.sh

# Nếu file ở vị trí khác, chỉnh sửa all-in-one.sh
nano all-in-one.sh
# Tìm dòng: OPENSTACK_RC="/etc/kolla/zerotrust-openrc.sh"
# Sửa thành đường dẫn đúng
```

### ❌ Lỗi 2: "Failed to authenticate with OpenStack"

**Nguyên nhân:** Credentials hết hạn hoặc sai

**Giải pháp:**
```bash
# Test thủ công
source /etc/kolla/zerotrust-openrc.sh
openstack token issue

# Nếu lỗi, liên hệ admin để cập nhật credentials
```

### ❌ Lỗi 3: "Image/Flavor/Network not found"

**Nguyên nhân:** Tên resource không đúng

**Giải pháp:**
```bash
# Kiểm tra resources có sẵn
source /etc/kolla/zerotrust-openrc.sh
openstack image list
openstack flavor list
openstack network list

# Cập nhật file terraform.tfvars với giá trị đúng
```

### ❌ Lỗi 4: "SSH connection refused"

**Nguyên nhân:** VM chưa boot xong hoặc security group chặn

**Giải pháp:**
```bash
# Kiểm tra VM status
source /etc/kolla/zerotrust-openrc.sh
openstack server show juiceshop-server

# Kiểm tra security group rules
openstack security group rule list juiceshop-sg

# Đợi thêm 1-2 phút và thử lại
```

### ❌ Lỗi 5: "JuiceShop không truy cập được"

**Nguyên nhân:** Container chưa start hoặc port bị chặn

**Giải pháp:**
```bash
# SSH vào VM
ssh ubuntu@<INSTANCE_IP>

# Kiểm tra Docker
docker ps

# Xem logs
docker logs juiceshop

# Restart container nếu cần
docker restart juiceshop
```

### ❌ Lỗi 6: Muốn deploy lại từ đầu

**Giải pháp:**
```bash
# Destroy tất cả
./all-in-one.sh destroy

# Deploy lại
./all-in-one.sh deploy
```

---

## ❓ FAQ

### Q: Mất bao lâu để deploy xong?

**A:** Khoảng 5-10 phút, bao gồm:
- Terraform: 1-2 phút
- VM boot: 1-2 phút
- Ansible (cài Docker + pull image): 3-5 phút

### Q: Làm sao để SSH vào VM?

**A:**
```bash
# Lấy IP
cd terraform && terraform output ssh_command

# Hoặc SSH trực tiếp
ssh ubuntu@<INSTANCE_IP>
```

### Q: JuiceShop chạy trên port nào?

**A:** Port **3000**. URL: `http://<INSTANCE_IP>:3000`

### Q: Làm sao để xem logs của JuiceShop?

**A:**
```bash
ssh ubuntu@<INSTANCE_IP>
docker logs -f juiceshop
```

### Q: Làm sao để restart JuiceShop?

**A:**
```bash
ssh ubuntu@<INSTANCE_IP>
docker restart juiceshop
```

### Q: Có tốn phí không?

**A:** Tùy thuộc vào chính sách billing của OpenStack cluster. VM sử dụng flavor `m1.small` (2GB RAM).

### Q: Có thể deploy nhiều instance không?

**A:** Có, nhưng cần thay đổi `instance_name`, `keypair_name`, `security_group_name` để tránh conflict.

---

## 🧹 Clean Up

### Xóa toàn bộ resources

Khi không còn sử dụng, bạn có thể xóa tất cả resources đã tạo:

```bash
cd /home/deployer/IaC
./all-in-one.sh destroy
```

Script sẽ:
1. Hỏi chọn OpenRC file (chọn đúng project đã deploy)
2. Hiển thị danh sách resources sẽ bị xóa
3. Yêu cầu xác nhận (nhập `yes`)
4. Xóa tất cả resources

### Resources được xóa

| Resource | Mô tả |
|----------|-------|
| **VM Instance** | JuiceShop server |
| **Floating IP** | Public IP đã cấp phát |
| **Port** | Network port của VM |
| **Security Group** | Firewall rules |
| **SSH Keypair** | SSH key đã upload |
| **Router Interface** | Kết nối router-subnet |
| **Router** | Virtual router |
| **Subnet** | Subnet đã tạo |
| **Network** | Private network |

### Ví dụ output khi destroy

```
╔══════════════════════════════════════════════════════════════════╗
║       OWASP JuiceShop - IaC Deployment on OpenStack              ║
╚══════════════════════════════════════════════════════════════════╝

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🔐 STEP 0: Select OpenStack Credentials
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Available OpenRC files:
  [ 1] admin
  [ 2] Cloud-Project
  [ 3] tenantA
  ...
Select OpenRC file [1]: 1
✓ Selected: admin

[WARNING] This will destroy all deployed resources!

  Resources to be destroyed:
  - VM instance
  - Floating IP
  - Security group
  - SSH keypair
  - Router interface
  - Router
  - Subnet
  - Network

Are you sure? (yes/no): yes

[INFO] Destroying infrastructure...
openstack_compute_floatingip_associate_v2.fip_assoc: Destroying...
openstack_compute_instance_v2.juiceshop: Destroying...
...

Destroy complete! Resources: 11 destroyed.
[SUCCESS] All resources destroyed
```

### Clean up thủ công (nếu cần)

Nếu script không hoạt động, có thể xóa thủ công:

```bash
# Source credentials
source /etc/kolla/admin-openrc.sh

# Xóa VM
openstack server delete juiceshop-server

# Xóa Floating IP
openstack floating ip delete <FLOATING_IP>

# Xóa Router interface
openstack router remove subnet juiceshop-router juiceshop-subnet

# Xóa Router
openstack router delete juiceshop-router

# Xóa Subnet
openstack subnet delete juiceshop-subnet

# Xóa Network
openstack network delete juiceshop-net

# Xóa Security Group
openstack security group delete juiceshop-sg

# Xóa Keypair
openstack keypair delete juiceshop-key
```

### Xóa Terraform state

Nếu cần reset hoàn toàn Terraform:

```bash
cd /home/deployer/IaC/terraform
rm -rf .terraform terraform.tfstate terraform.tfstate.backup .terraform.lock.hcl terraform.tfvars
rm -f ../ansible/inventory/hosts.ini
```

---

## 🔒 Lưu ý bảo mật

⚠️ **CẢNH BÁO QUAN TRỌNG:**

1. **JuiceShop là ứng dụng VULNERABLE BY DESIGN**
   - Chỉ sử dụng cho mục đích học tập và testing
   - **KHÔNG BAO GIỜ** deploy trên môi trường production

2. **Security Group mở rộng**
   - Mặc định cho phép truy cập từ mọi nơi (0.0.0.0/0)
   - Trong môi trường thực tế, hãy giới hạn IP range

3. **SSH Key**
   - Bảo vệ private key (`~/.ssh/id_rsa`)
   - Không chia sẻ key với người khác

---

## 📞 Hỗ trợ

Nếu gặp vấn đề:

1. Kiểm tra phần [Xử lý sự cố](#-xử-lý-sự-cố)
2. Xem logs: `./all-in-one.sh status`
3. Liên hệ team Infrastructure

---

## 📝 Changelog

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-01-17 | Initial release |

---

**Happy Hacking! 🎯🔓**
