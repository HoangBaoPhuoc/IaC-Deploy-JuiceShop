# 📋 BÁO CÁO TRIỂN KHAI JUICESHOP TRÊN OPENSTACK

## Thông tin chung

| Thông tin | Giá trị |
|-----------|---------|
| **Người thực hiện** | HoangBaoPhuoc |
| **Project OpenStack** | Deploy Juiceshop by IaC |
| **Thời gian hoàn thành** | 1 hour |

---

## 1. Giới thiệu

### 1.1. Mục tiêu
Triển khai ứng dụng OWASP JuiceShop trên nền tảng OpenStack sử dụng Infrastructure as Code (IaC) với Terraform và Ansible.

### 1.2. Công nghệ sử dụng

| Công nghệ | Phiên bản | Mục đích |
|-----------|-----------|----------|
| Terraform | v1.14.3 | Quản lý infrastructure |
| Ansible | 2.10.8 | Configuration management |
| Docker | 29.1.2 | Container runtime |
| OpenStack | 5.8.0 (Kolla) | Cloud platform |

### 1.3. Infrastructure as Code (IaC) là gì?

**Infrastructure as Code (IaC)** là phương pháp quản lý và cung cấp infrastructure thông qua code thay vì các quy trình thủ công. Thay vì click chuột trên giao diện web để tạo VM, network, security group... ta viết code để mô tả infrastructure mong muốn.

**Lợi ích của IaC:**
- ✅ **Reproducible**: Có thể tái tạo môi trường giống hệt nhau
- ✅ **Version Control**: Lưu trữ và theo dõi thay đổi qua Git
- ✅ **Automation**: Tự động hóa quy trình deploy
- ✅ **Documentation**: Code chính là tài liệu
- ✅ **Consistency**: Đảm bảo tính nhất quán giữa các môi trường

### 1.4. Terraform vs Ansible - Phân biệt vai trò

| Khía cạnh | Terraform | Ansible |
|-----------|-----------|---------|
| **Mục đích** | Provisioning (tạo infrastructure) | Configuration (cấu hình software) |
| **Đối tượng** | Cloud resources (VM, Network, Storage) | Hệ điều hành, Applications |
| **Trạng thái** | Stateful (lưu state file) | Stateless |
| **Ngôn ngữ** | HCL (HashiCorp Configuration Language) | YAML |
| **Cách hoạt động** | Declarative (khai báo trạng thái mong muốn) | Procedural (thực thi từng bước) |

### 1.5. Luồng hoạt động tổng quan

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           ALL-IN-ONE.SH                                      │
│                        (Orchestration Script)                                │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  PHASE 1: Interactive Configuration                                         │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │ • Chọn OpenRC file (credentials)                                     │   │
│  │ • Nhập tên instance, chọn image, flavor, network                     │   │
│  │ • Tạo file terraform.tfvars với các giá trị đã chọn                 │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  PHASE 2: Terraform - Infrastructure Provisioning                           │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │ terraform init    → Download OpenStack provider                      │   │
│  │ terraform plan    → Xem trước những gì sẽ tạo                        │   │
│  │ terraform apply   → Tạo resources trên OpenStack                     │   │
│  │                                                                       │   │
│  │ Resources: Network → Subnet → Router → Security Group → Port → VM   │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  PHASE 3: Generate Ansible Inventory                                        │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │ • Lấy Floating IP từ Terraform output                                │   │
│  │ • Tạo file inventory/hosts.ini với IP của VM                        │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  PHASE 4: Wait for Instance                                                  │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │ • Đợi VM boot hoàn tất                                               │   │
│  │ • Kiểm tra SSH connection (retry 30 lần, mỗi lần 10 giây)           │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  PHASE 5: Ansible - Configuration Management                                │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │ ansible-playbook deploy-juiceshop.yml                                │   │
│  │                                                                       │   │
│  │ Tasks:                                                               │   │
│  │ 1. Update apt cache                                                  │   │
│  │ 2. Install Docker prerequisites                                      │   │
│  │ 3. Add Docker GPG key & repository                                   │   │
│  │ 4. Install Docker CE                                                 │   │
│  │ 5. Start Docker service                                              │   │
│  │ 6. Pull JuiceShop image                                              │   │
│  │ 7. Run JuiceShop container (port 3000)                               │   │
│  │ 8. Verify JuiceShop is running                                       │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  PHASE 6: Display Summary                                                    │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │ • Hiển thị Floating IP                                               │   │
│  │ • Hiển thị JuiceShop URL                                             │   │
│  │ • Hiển thị SSH command                                               │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Kiến trúc hệ thống

### 2.1. Sơ đồ kiến trúc

![Sơ đồ kiến trúc](images/network-topology.png)


```
┌─────────────────────────────────────────────────────────────┐
│                     OpenStack Cloud                          │
│  ┌────────────────────────────────────────────────────────┐ │
│  │              External Network: public1                  │ │
│  │                        │                                │ │
│  │                   Floating IP                           │ │
│  │                        │                                │ │
│  │  ┌─────────────────────┴──────────────────────────────┐│ │
│  │  │                    Router                           ││ │
│  │  └─────────────────────┬──────────────────────────────┘│ │
│  │                        │                                │ │
│  │  ┌─────────────────────┴──────────────────────────────┐│ │
│  │  │              Internal Network + Subnet              ││ │
│  │  │  ┌──────────────────────────────────────────────┐  ││ │
│  │  │  │              VM: JuiceShop Server             │  ││ │
│  │  │  │  ┌────────────────────────────────────────┐  │  ││ │
│  │  │  │  │     Docker + JuiceShop Container       │  │  ││ │
│  │  │  │  │              Port: 3000                │  │  ││ │
│  │  │  │  └────────────────────────────────────────┘  │  ││ │
│  │  │  └──────────────────────────────────────────────┘  ││ │
│  │  └────────────────────────────────────────────────────┘│ │
│  └────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

### 2.2. Giải thích các thành phần

| Thành phần | Mô tả | Vai trò |
|------------|-------|---------|
| **External Network (public1)** | Mạng external có thể truy cập từ internet | Cung cấp Floating IP |
| **Floating IP** | IP public gắn vào VM | Cho phép truy cập từ bên ngoài |
| **Router** | Virtual router kết nối internal và external network | NAT, routing |
| **Internal Network** | Mạng private cho VM | Cô lập và bảo mật |
| **Subnet** | Dải IP trong internal network (vd: 192.168.100.0/24) | Cấp IP cho VM |
| **Security Group** | Firewall rules | Cho phép SSH (22), HTTP (80), JuiceShop (3000) |
| **Port** | Network interface với security group | Gắn VM vào network |
| **VM Instance** | Máy ảo Ubuntu 22.04 | Chạy Docker |
| **Docker** | Container runtime | Chạy JuiceShop |
| **JuiceShop Container** | Ứng dụng web vulnerable | Mục tiêu học tập bảo mật |

### 2.3. Luồng network traffic

```
User (Browser)
      │
      │ HTTP Request đến http://<Floating_IP>:3000
      ▼
┌─────────────────┐
│  Floating IP    │ (Public IP)
│  203.0.113.x    │
└────────┬────────┘
         │
         │ DNAT (Destination NAT)
         ▼
┌─────────────────┐
│    Router       │ (NAT translation)
└────────┬────────┘
         │
         │ Forward to Internal IP
         ▼
┌─────────────────┐
│  Internal IP    │ (Private IP)
│  192.168.100.x  │
└────────┬────────┘
         │
         │ Security Group check (Port 3000 allowed)
         ▼
┌─────────────────┐
│   VM Instance   │
│  ┌───────────┐  │
│  │  Docker   │  │
│  │  ┌─────┐  │  │
│  │  │Juice│  │  │ ← JuiceShop xử lý request
│  │  │Shop │  │  │
│  │  └─────┘  │  │
│  └───────────┘  │
└─────────────────┘
```

---

## 3. Quy trình triển khai

### 3.1. STEP 0: Chọn OpenStack Credentials

Chọn file OpenRC để xác thực với OpenStack.

**Screenshot:**

![Step 0 - Chọn OpenRC](images/step0-openrc.png)

| Thông tin | Giá trị |
|-----------|---------|
| OpenRC file | /etc/kolla/admin-openrc.sh |
| Project | admin |

---

### 3.2. STEP 1: Đặt tên Instance

Nhập tên cho VM instance.

**Screenshot:**

![Step 1 - Instance Name](images/step1-instance-name.png)


| Thông tin | Giá trị |
|-----------|---------|
| Instance Name | juiceshop-server |

---

### 3.3. STEP 2: Chọn Image

Chọn image hệ điều hành cho VM.

**Screenshot:**

![Step 2 - Select Image](images/step2-image.png)


| Thông tin | Giá trị |
|-----------|---------|
| Image Name | ubuntu-22.04 |

---

### 3.4. STEP 3: Chọn Flavor (VM Size)

Chọn cấu hình phần cứng cho VM.

**Screenshot:**

![Step 3 - Select Flavor](images/step3-flavor.png)


| Thông tin | Giá trị |
|-----------|---------|
| Flavor Name | m1.small |
| RAM | 2048 MB |
| vCPUs | 1 |
| Disk | 20 GB |

---

### 3.5. STEP 4: Chọn External Network

Chọn external network để cấp Floating IP.

**Screenshot:**

![Step 4 - External Network](images/step4-external-network.png)


| Thông tin | Giá trị |
|-----------|---------|
| External Network | public1 |

---

### 3.6. STEP 5: Cấu hình Network

Tạo mới hoặc sử dụng network có sẵn.

**Screenshot:**

![Step 5 - Network Configuration](images/step5-network.png)


| Thông tin | Giá trị |
|-----------|---------|
| Tạo mới/Có sẵn | Tạo mới |
| Network Name | juiceshop-network |
| Subnet Name | juiceshop-subnet |
| Subnet CIDR | 192.168.100.0/24 |
| Router Name | juiceshop-router |

---

### 3.7. STEP 6: SSH Keypair

Đặt tên cho SSH keypair.

**Screenshot:**

![Step 6 - Keypair](images/step6-keypair.png)


| Thông tin | Giá trị |
|-----------|---------|
| Keypair Name | juiceshop-keypair |

---

### 3.8. STEP 7: Security Group

Đặt tên cho Security Group.

**Screenshot:**

![Step 7 - Security Group](images/step7-security-group.png)


| Thông tin | Giá trị |
|-----------|---------|
| Security Group Name | juiceshop-secgroup |
| Ports mở | 22 (SSH), 80 (HTTP), 3000 (JuiceShop), ICMP |

---

### 3.9. Xác nhận cấu hình

Tổng hợp cấu hình trước khi deploy.

**Screenshot:**

![Configuration Summary](images/config-summary.png)


---

## 4. Quá trình Deploy

### 4.1. Terraform - Tạo Infrastructure

Terraform sử dụng **Declarative approach** - ta khai báo trạng thái mong muốn, Terraform sẽ tự tính toán cách đạt được.

**Cách Terraform hoạt động:**

```
┌─────────────────┐     ┌─────────────────┐     ┌─────────────────┐
│   main.tf       │     │   Terraform     │     │   OpenStack     │
│   variables.tf  │────▶│    Engine       │────▶│   API           │
│   outputs.tf    │     │                 │     │                 │
└─────────────────┘     └─────────────────┘     └─────────────────┘
     (Code)               (Plan & Apply)          (Resources)
                               │
                               ▼
                    ┌─────────────────┐
                    │ terraform.tfstate│
                    │   (State File)   │
                    └─────────────────┘
```

**Thứ tự tạo resources (dependency graph):**

```
1. openstack_networking_network_v2.network
   └── 2. openstack_networking_subnet_v2.subnet
       
3. openstack_networking_router_v2.router (depends on external network)
   └── 4. openstack_networking_router_interface_v2.router_interface
           (connects router ↔ subnet)

5. openstack_networking_secgroup_v2.secgroup
   └── 6. openstack_networking_secgroup_rule_v2 (SSH, HTTP, 3000, ICMP)

7. openstack_compute_keypair_v2.keypair

8. openstack_networking_port_v2.port
   (depends on: network, subnet, security group)
   
9. openstack_compute_instance_v2.juiceshop
   (depends on: port, keypair, image, flavor)

10. openstack_networking_floatingip_v2.fip
    └── 11. openstack_compute_floatingip_associate_v2.fip_assoc
            (associates floating IP → instance)
```

**Screenshot:**

![Terraform Apply](images/terraform-apply.png)


**Resources được tạo:**

| Resource | Tên | Status |
|----------|-----|--------|
| Network | juiceshop-network | ☑ Created |
| Subnet | juiceshop-subnet | ☑ Created |
| Router | juiceshop-router | ☑ Created |
| Router Interface | juiceshop-router-interface | ☑ Created |
| Security Group | juiceshop-secgroup | ☑ Created |
| Keypair | juiceshop-keypair | ☑ Created |
| Port | juiceshop-port | ☑ Created |
| Instance | juiceshop-server | ☑ Created |
| Floating IP | (auto-assigned) | ☑ Created |

---

### 4.2. Ansible - Cài đặt Docker & JuiceShop

Ansible sử dụng **Procedural approach** - thực thi từng task theo thứ tự được định nghĩa.

**Cách Ansible hoạt động:**

```
┌─────────────────────┐     SSH      ┌─────────────────────┐
│   Control Node      │─────────────▶│   Managed Node      │
│   (Local machine)   │              │   (VM on OpenStack) │
│                     │              │                     │
│ ┌─────────────────┐ │              │                     │
│ │ inventory/      │ │   Execute    │  ┌───────────────┐  │
│ │   hosts.ini     │ │   Tasks      │  │    Docker     │  │
│ │                 │ │─────────────▶│  │  + JuiceShop  │  │
│ │ playbooks/      │ │              │  └───────────────┘  │
│ │   deploy.yml    │ │              │                     │
│ └─────────────────┘ │              │                     │
└─────────────────────┘              └─────────────────────┘
```

**Chi tiết từng task trong playbook:**

```yaml
┌─────────────────────────────────────────────────────────────┐
│ 1. wait_for_connection                                       │
│    └── Đợi VM sẵn sàng nhận SSH connection                  │
├─────────────────────────────────────────────────────────────┤
│ 2. apt: update_cache                                         │
│    └── Cập nhật danh sách packages (apt update)              │
├─────────────────────────────────────────────────────────────┤
│ 3. apt: install prerequisites                                │
│    └── Cài apt-transport-https, ca-certificates, curl, etc. │
├─────────────────────────────────────────────────────────────┤
│ 4. apt_key: add Docker GPG key                               │
│    └── Thêm GPG key để verify Docker packages               │
├─────────────────────────────────────────────────────────────┤
│ 5. apt_repository: add Docker repo                           │
│    └── Thêm Docker repository vào sources.list              │
├─────────────────────────────────────────────────────────────┤
│ 6. apt: install docker-ce                                    │
│    └── Cài đặt Docker CE, CLI, containerd                   │
├─────────────────────────────────────────────────────────────┤
│ 7. systemd: start docker                                     │
│    └── Khởi động Docker service, enable on boot             │
├─────────────────────────────────────────────────────────────┤
│ 8. docker_image: pull juice-shop                             │
│    └── Tải image bkimminich/juice-shop:latest               │
├─────────────────────────────────────────────────────────────┤
│ 9. docker_container: run juice-shop                          │
│    └── Chạy container với port mapping 3000:3000            │
├─────────────────────────────────────────────────────────────┤
│ 10. uri: verify application                                  │
│     └── Kiểm tra http://localhost:3000 trả về 200           │
└─────────────────────────────────────────────────────────────┘
```

**Screenshot:**

![Ansible Playbook](images/ansible-deploy.png)


**Tasks thực hiện:**

| Task | Status |
|------|--------|
| Update apt cache | ☑ |
| Install Docker dependencies | ☑ |
| Add Docker GPG key | ☑ |
| Add Docker repository | ☑ |
| Install Docker | ☑ |
| Start Docker service | ☑ |
| Pull JuiceShop image | ☑ |
| Run JuiceShop container | ☑ |
| Verify JuiceShop | ☑ |

---

## 5. Kết quả

### 5.1. Deployment Complete

**Screenshot:**

![Deployment Complete](images/deployment-complete.png)


### 5.2. Thông tin truy cập

| Thông tin | Giá trị |
|-----------|---------|
| **Instance Name** | juiceshop-server |
| **Private IP** | 192.168.100.x |
| **Floating IP** | (xem output sau khi deploy) |
| **Network** | juiceshop-network |
| **Router** | juiceshop-router |
| **JuiceShop URL** | http://<FLOATING_IP>:3000 |
| **SSH Command** | ssh ubuntu@<FLOATING_IP> |

---

## 6. Kiểm tra kết quả

### 6.1. OpenStack Dashboard - Instances

**Screenshot:**

![OpenStack Instances](images/openstack-instances.png)


---

### 6.2. OpenStack Dashboard - Network Topology

**Screenshot:**

![Network Topology](images/network-topology.png)


---

### 6.3. Truy cập JuiceShop

**Screenshot:**

![JuiceShop Homepage](images/juiceshop-homepage.png)


---

### 6.4. SSH vào VM

**Screenshot:**

![SSH Connection](images/ssh-connection.png)


---

### 6.5. Docker Container Status

```bash
$ docker ps
```

**Screenshot:**

![Docker PS](images/docker-ps.png)


---

## 7. Clean Up (Nếu cần)

### 7.1. Xóa tất cả resources

```bash
./all-in-one.sh destroy
```

**Screenshot:**

![Terraform Destroy](images/terraform-destroy.png)
![Terraform Destroy Success](images/terraform-destroy-success.png)


---

## 8. Kết luận

### 8.1. Kết quả đạt được

- ☑ Tạo thành công infrastructure trên OpenStack (Network, Subnet, Router, VM)
- ☑ Cấp phát và gắn Floating IP thành công
- ☑ Cài đặt Docker thành công
- ☑ Deploy JuiceShop container thành công
- ☑ Truy cập JuiceShop qua Floating IP thành công

### 8.2. Thời gian thực hiện

| Giai đoạn | Thời gian |
|-----------|-----------|
| Terraform (Infrastructure) | ~2 phút |
| Đợi VM boot | ~1-2 phút |
| Ansible (Docker + JuiceShop) | ~3-5 phút |
| **Tổng cộng** | **~6-9 phút** |

### 8.3. Vấn đề gặp phải (nếu có)

| Vấn đề | Nguyên nhân | Cách giải quyết |
|--------|-------------|-----------------|
| Không có | Sử dụng cấu hình default | N/A |
| - | - | - |

### 8.4. Nhận xét

Quá trình triển khai JuiceShop bằng IaC (Terraform + Ansible) hoàn thành thành công. Việc sử dụng script all-in-one.sh giúp tự động hóa toàn bộ quy trình từ tạo infrastructure đến deploy ứng dụng. Các giá trị default đã được cấu hình hợp lý cho môi trường lab/testing.

Phương pháp IaC giúp dễ dàng tái tạo môi trường, dễ dàng dọn dẹp và quản lý phhiên bản infrastructure qua Git.

Ứng dụng JuiceShop đã sẵn sàng để sử dụng cho mục đích học tập về bảo mật ứng dụng web (OWASP).

---

## 9. Phụ lục

### 9.1. Cấu trúc thư mục Project

```
IaC/
├── all-in-one.sh
├── README.md
├── report.md
├── terraform/
│   ├── versions.tf
│   ├── variables.tf
│   ├── main.tf
│   ├── outputs.tf
│   └── terraform.tfvars
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   │   └── hosts.ini
│   └── playbooks/
│       ├── deploy-juiceshop.yml
│       └── destroy-juiceshop.yml
└── scripts/
    └── generate-inventory.sh
```

### 9.2. Lệnh hữu ích

```bash
# Deploy
./all-in-one.sh deploy

# Xem trạng thái
./all-in-one.sh status

# Xóa resources
./all-in-one.sh destroy

# SSH vào VM
ssh ubuntu@<FLOATING_IP>

# Xem logs JuiceShop
docker logs -f juiceshop

# Restart JuiceShop
docker restart juiceshop