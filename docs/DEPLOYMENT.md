# Deployment Guide

## Prerequisites

Before deploying, ensure you have the following:

1. **Google Cloud SDK** installed and authenticated
   ```bash
   # Install: https://cloud.google.com/sdk/docs/install
   gcloud auth login
   ```

2. **A GCP Project** with billing enabled
   ```bash
   gcloud config set project YOUR_PROJECT_ID
   ```

3. **Required APIs** enabled
   ```bash
   gcloud services enable compute.googleapis.com
   gcloud services enable storage-api.googleapis.com
   ```

## Quick Start

### Step 1: Clone the Repository

```bash
git clone https://github.com/YOUR_USERNAME/gcp-video-streaming.git
cd gcp-video-streaming
```

### Step 2: Configure Your Project

Set the GCP project ID:

```bash
export GCP_PROJECT_ID="your-gcp-project-id"
```

Or the script will auto-detect from `gcloud config`.

### Step 3: Deploy the Infrastructure

```bash
chmod +x scripts/*.sh
./scripts/deploy.sh
```

This will create:
| Resource | Name | Description |
|----------|------|-------------|
| Service Account | `video-streaming-sa` | Least-privilege access |
| Cloud Storage | `{project}-video-bucket` | Video file storage |
| Firewall Rule | `allow-http-video` | Allow HTTP on port 80 |
| Compute Engine | `video-server-1/2/3` | Nginx streaming servers |
| Instance Group | `video-instance-group` | Unmanaged instance group |
| Static IP | `video-streaming-ip` | Global static IPv4 |
| Health Check | `video-health-check` | HTTP health monitoring |
| Backend Service | `video-backend-service` | Backend with health check |
| URL Map | `video-url-map` | Request routing |
| HTTP Proxy | `video-http-proxy` | HTTP target proxy |
| Forwarding Rule | `video-forwarding-rule` | IP → proxy mapping |

### Step 4: Upload Videos

```bash
./scripts/upload-videos.sh path/to/your/video.mp4
# or upload an entire directory:
./scripts/upload-videos.sh ./my-videos/
```

### Step 5: Access the Service

After deployment, the script outputs the load balancer IP:

```
http://<STATIC_IP>
```

> **Note**: The load balancer takes 3-5 minutes to become fully operational.

## Verifying the Deployment

### Check VM Status
```bash
gcloud compute instances list --filter="name:video-server"
```

### Check Load Balancer
```bash
gcloud compute forwarding-rules describe video-forwarding-rule --global
```

### Test Health Check
```bash
curl http://<VM_EXTERNAL_IP>/health
# Expected output: OK
```

### Test Video Streaming
```bash
curl -I http://<STATIC_IP>/videos/sample.mp4
# Should return 200 OK with video/mp4 content type
```

## Cleanup

To avoid charges, remove all resources when done:

```bash
./scripts/cleanup.sh
```

## Configuration Reference

All configuration variables are at the top of `scripts/deploy.sh`:

| Variable | Default | Description |
|----------|---------|-------------|
| `REGION` | `us-central1` | GCP region |
| `ZONE` | `us-central1-a` | GCP zone |
| `MACHINE_TYPE` | `e2-medium` | VM machine type |
| `INSTANCE_COUNT` | `3` | Number of VMs |
| `IMAGE_FAMILY` | `debian-11` | VM OS image |

## Troubleshooting

### VMs not responding
```bash
# Check if startup script completed
gcloud compute instances get-serial-port-output video-server-1 --zone=us-central1-a
```

### gcsfuse mount failed
```bash
# SSH into the VM and check
gcloud compute ssh video-server-1 --zone=us-central1-a
mount | grep gcsfuse
```

### Load balancer returning 502
- Wait 3-5 minutes for health checks to pass
- Verify Nginx is running on VMs: `sudo systemctl status nginx`
- Check firewall rule allows port 80
