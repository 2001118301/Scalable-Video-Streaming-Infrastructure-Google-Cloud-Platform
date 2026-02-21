# ☁️ Scalable Video Streaming Infrastructure — Google Cloud Platform

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![GCP](https://img.shields.io/badge/Google%20Cloud-Platform-4285F4?logo=google-cloud&logoColor=white)](https://cloud.google.com/)
[![Nginx](https://img.shields.io/badge/Nginx-Web%20Server-009639?logo=nginx&logoColor=white)](https://nginx.org/)

A scalable, load-balanced **video streaming infrastructure** deployed on **Google Cloud Platform (GCP)**. This project provisions multiple Compute Engine VMs running Nginx, stores video content on Cloud Storage (mounted via gcsfuse), and distributes traffic using a Global HTTP Load Balancer — mirroring the architecture of platforms like YouTube and Netflix at a smaller scale.

> **Course**: CDE2333 — Cloud Computing  
> **Institution**: School of Computing & Informatics  
> **Semester**: 3, Session 2024/2025

---

## 📐 Architecture

![Architecture Diagram](screenshots/architecture-diagram.png)

The system consists of multiple layers:

| Layer | GCP Service | Purpose |
|-------|-------------|---------|
| **Traffic Distribution** | Global HTTP Load Balancer | Distributes user requests across VMs |
| **Compute** | Compute Engine (3× e2-medium) | Nginx servers streaming video content |
| **Storage** | Cloud Storage + gcsfuse | Centralized, encrypted video file storage |
| **Security** | IAM + Firewall + VPC | Least-privilege access, port restrictions |
| **Monitoring** | Health Checks | Ensures only healthy instances receive traffic |

---

## 🖥️ GCP Console — Deployment Screenshots

### Compute Engine — VM Instances
Three `e2-medium` VMs running Nginx in `us-central1-a`, all showing **Running** status:

![VM Instances](screenshots/vm-instances.png)

### Load Balancing
Global HTTP Load Balancer with 3/3 healthy backends:

![Load Balancer](screenshots/load-balancer.png)

### Cloud Storage
Video bucket with uploaded media files:

![Cloud Storage](screenshots/cloud-storage.png)

### VPC Firewall Rules
Custom firewall rule allowing HTTP (port 80) traffic to video servers:

![Firewall Rules](screenshots/firewall-rules.png)

---

## 🛠️ Tech Stack

| Component | Technology |
|-----------|-----------|
| **Cloud Provider** | Google Cloud Platform (GCP) |
| **Compute** | Compute Engine (e2-medium, Debian 11) |
| **Web Server** | Nginx |
| **Storage** | Cloud Storage (Standard class) |
| **Storage Mount** | gcsfuse |
| **Load Balancer** | Global HTTP Load Balancer |
| **Networking** | VPC, Firewall Rules, Static IP |
| **Security** | IAM Service Accounts, Encryption at Rest |
| **Automation** | Bash shell scripts |

---

## 📁 Project Structure

```
GCP_Project/
├── README.md                          # Project documentation
├── LICENSE                            # MIT License
├── .gitignore                         # Git ignore rules
│
├── scripts/
│   ├── deploy.sh                      # Main infrastructure deployment script
│   ├── startup-script.sh             # VM startup script (Nginx + gcsfuse)
│   ├── cleanup.sh                     # Resource tear-down script
│   └── upload-videos.sh             # Upload videos to Cloud Storage
│
├── nginx/
│   ├── nginx.conf                     # Main Nginx configuration
│   └── default.conf                   # Server block for video streaming
│
├── docs/
│   ├── ARCHITECTURE.md               # Detailed architecture documentation
│   ├── DEPLOYMENT.md                 # Step-by-step deployment guide
│   └── SECURITY.md                   # Security measures documentation
│
└── screenshots/
    ├── architecture-diagram.png       # System architecture diagram
    ├── vm-instances.png              # GCP Console — Compute Engine VMs
    ├── load-balancer.png             # GCP Console — Load Balancer
    ├── cloud-storage.png             # GCP Console — Storage Bucket
    └── firewall-rules.png           # GCP Console — Firewall Rules
```

---

## 🚀 Deployment

### Prerequisites

- [Google Cloud SDK](https://cloud.google.com/sdk/docs/install) installed and authenticated
- A GCP project with billing enabled
- Compute Engine API enabled

### Quick Deploy

```bash
# 1. Clone the repository
git clone https://github.com/YOUR_USERNAME/gcp-video-streaming.git
cd gcp-video-streaming

# 2. Set your project ID
export GCP_PROJECT_ID="your-project-id"

# 3. Make scripts executable
chmod +x scripts/*.sh

# 4. Deploy all infrastructure
./scripts/deploy.sh

# 5. Upload video files
./scripts/upload-videos.sh /path/to/your/videos/
```

The deployment script automatically creates:
- ✅ Service account with least-privilege IAM role
- ✅ Cloud Storage bucket for video files
- ✅ Firewall rule (allow HTTP port 80)
- ✅ 3 Compute Engine VMs with Nginx + gcsfuse
- ✅ Unmanaged instance group
- ✅ Global static IP address
- ✅ HTTP health check
- ✅ Backend service with health monitoring
- ✅ URL map, HTTP proxy, and forwarding rule

### Access

After deployment, access the streaming service at:
```
http://<LOAD_BALANCER_IP>
```
> **Note**: The load balancer takes 3–5 minutes to become fully operational.

### Cleanup

```bash
./scripts/cleanup.sh
```

---

## 🔒 Security Measures

| Measure | Implementation |
|---------|---------------|
| **IAM** | Dedicated service account with `Storage Object Viewer` role only |
| **Firewall** | Only port 80 open, targeted to `video-server` tagged instances |
| **VPC** | Default VPC with restricted port access |
| **Encryption** | Google-managed encryption keys for data at rest |
| **Health Checks** | Auto-removal of unhealthy instances from backend pool |

See [docs/SECURITY.md](docs/SECURITY.md) for detailed security documentation.

---

## 📚 Documentation

| Document | Description |
|----------|-------------|
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | System design, data flow, and component details |
| [DEPLOYMENT.md](docs/DEPLOYMENT.md) | Step-by-step deployment and troubleshooting guide |
| [SECURITY.md](docs/SECURITY.md) | Security architecture and IAM configuration |

---

## 🏅 Google Cloud Skill Badges

This project applies knowledge from the following completed skill badges:

1. **Implement Load Balancing on Compute Engine** — Applied in configuring the Global HTTP Load Balancer for traffic distribution
2. **Set Up App Dev Environment on Google Cloud** — Applied in configuring IAM roles, VPCs, and firewall rules

---

## 🔮 Future Enhancements

- [ ] SSL/TLS certificates for HTTPS streaming
- [ ] Autoscaling managed instance groups
- [ ] Cloud CDN integration for global low-latency delivery
- [ ] Cloud Armor WAF for DDoS protection
- [ ] Signed URLs for content access control
- [ ] Monitoring dashboards with Cloud Monitoring

---

## � Author

**Mohammed Hamood Abkar Al-Ahdal**  
Bachelor of Computer Science (Cybersecurity)  
Albukhary International University

---

## 📄 License

This project is licensed under the [MIT License](LICENSE).
