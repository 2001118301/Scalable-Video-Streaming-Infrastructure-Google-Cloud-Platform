# Architecture Documentation

## System Overview

The GCP Video Streaming Service is a cloud-native video delivery platform built on Google Cloud Platform. It uses a multi-layered architecture to achieve scalability, reliability, and security.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                          USERS / CLIENTS                            │
│                     (Browsers, Mobile Devices)                      │
└─────────────────────────────┬───────────────────────────────────────┘
                              │ HTTP Requests
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     SECURITY LAYER                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌───────────────────────────┐ │
│  │  IAM Roles   │  │ Firewall     │  │ Encryption (at rest)      │ │
│  │  (Least      │  │ Rules        │  │ Google-managed keys       │ │
│  │  Privilege)  │  │ (Port 80)    │  │                           │ │
│  └──────────────┘  └──────────────┘  └───────────────────────────┘ │
└─────────────────────────────┬───────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│              ⚡ GLOBAL HTTP LOAD BALANCER                           │
│                                                                     │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────────┐  │
│  │ Forwarding   │→ │ HTTP Proxy   │→ │ URL Map                  │  │
│  │ Rule         │  │              │  │ (Routes to backend)      │  │
│  │ (Static IP)  │  │              │  │                          │  │
│  └──────────────┘  └──────────────┘  └──────────────────────────┘  │
└─────────────────────────────┬───────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    BACKEND SERVICE                                  │
│           ┌───────────────────────────────┐                         │
│           │ Health Check (HTTP, port 80)  │                         │
│           │ Interval: 10s, Timeout: 5s   │                         │
│           └───────────────────────────────┘                         │
└─────────────────────────────┬───────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│              COMPUTE ENGINE INSTANCE GROUP                          │
│                                                                     │
│  ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐      │
│  │  video-server-1  │ │  video-server-2  │ │  video-server-3  │    │
│  │  ┌─────────────┐│ │  ┌─────────────┐│ │  ┌─────────────┐│      │
│  │  │   Nginx     ││ │  │   Nginx     ││ │  │   Nginx     ││      │
│  │  │   Server    ││ │  │   Server    ││ │  │   Server    ││      │
│  │  └──────┬──────┘│ │  └──────┬──────┘│ │  └──────┬──────┘│      │
│  │         │       │ │         │       │ │         │       │      │
│  │  ┌──────┴──────┐│ │  ┌──────┴──────┐│ │  ┌──────┴──────┐│      │
│  │  │  gcsfuse    ││ │  │  gcsfuse    ││ │  │  gcsfuse    ││      │
│  │  │  mount      ││ │  │  mount      ││ │  │  mount      ││      │
│  │  └─────────────┘│ │  └─────────────┘│ │  └─────────────┘│      │
│  │  e2-medium      │ │  e2-medium      │ │  e2-medium      │      │
│  └─────────────────┘ └─────────────────┘ └─────────────────┘      │
└─────────────────────────────┬───────────────────────────────────────┘
                              │ gcsfuse mount
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    CLOUD STORAGE                                    │
│           ┌───────────────────────────────┐                         │
│           │  gs://project-video-bucket    │                         │
│           │                               │                         │
│           │  📁 sample.mp4               │                         │
│           │  📁 demo.mp4                 │                         │
│           │  📁 test.mp4                 │                         │
│           │                               │                         │
│           │  🔐 Encrypted at rest         │                         │
│           │  🔒 Uniform bucket-level ACL  │                         │
│           └───────────────────────────────┘                         │
└─────────────────────────────────────────────────────────────────────┘
```

## Component Details

### 1. Global HTTP Load Balancer
- **Type**: Global external HTTP(S) load balancer
- **Purpose**: Distributes incoming user traffic across all backend VMs
- **Components**:
  - **Forwarding Rule**: Maps the static IP to the HTTP proxy
  - **HTTP Target Proxy**: Routes requests through the URL map
  - **URL Map**: Defines routing rules (default → backend service)
  - **Static IP**: Reserved global IPv4 address for consistent access

### 2. Backend Service
- **Protocol**: HTTP
- **Balancing Mode**: Utilization-based (max 80%)
- **Health Check**: HTTP on port 80, path `/health`
  - Check interval: 10 seconds
  - Timeout: 5 seconds
  - Healthy threshold: 2 consecutive successes
  - Unhealthy threshold: 3 consecutive failures

### 3. Compute Engine VMs
- **Count**: 3 instances (video-server-1, video-server-2, video-server-3)
- **Machine Type**: e2-medium (2 vCPUs, 4 GB RAM)
- **OS**: Debian 11
- **Software**: Nginx web server
- **Storage Mount**: gcsfuse for Cloud Storage integration
- **Network Tag**: `video-server` (for firewall targeting)

### 4. Cloud Storage
- **Bucket Class**: Standard
- **Location**: us-central1
- **Access**: Uniform bucket-level ACL
- **Encryption**: Google-managed encryption keys (at rest)
- **Mount**: Via gcsfuse on each VM at `/var/www/html/videos/`

### 5. Security
- **IAM**: Service account with `roles/storage.objectViewer` only
- **Firewall**: Allow TCP:80 from `0.0.0.0/0` to tagged instances
- **VPC**: Default network with restricted port access
- **Encryption**: At-rest encryption in Cloud Storage

## Data Flow

1. User sends HTTP request to the static IP address
2. Forwarding rule directs request to the HTTP target proxy
3. HTTP proxy uses the URL map to select the backend service
4. Backend service checks health status of instances
5. Load balancer routes request to a healthy VM instance
6. Nginx on the VM processes the request
7. Video file is read from Cloud Storage via gcsfuse mount
8. Nginx streams the video back to the user with byte-range support

## Service-Oriented Architecture

| Service | GCP Resource | Responsibility |
|---------|-------------|----------------|
| Video Storage | Cloud Storage | Durable, encrypted video file storage |
| Video Streaming | Compute Engine + Nginx | HTTP video serving with byte-range |
| Traffic Distribution | Global HTTP LB | Even load distribution across VMs |
| Health Monitoring | Health Checks | Ensure traffic reaches healthy VMs |
| Access Control | IAM + Firewall | Restrict unauthorized access |
