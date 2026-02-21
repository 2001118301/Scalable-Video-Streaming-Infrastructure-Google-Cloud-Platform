#!/bin/bash
# ============================================================================
# deploy.sh — GCP Video Streaming Infrastructure Deployment
# ============================================================================
# This script provisions a complete video streaming infrastructure on GCP:
#   - 3 Compute Engine VMs with Nginx
#   - Cloud Storage bucket for video files
#   - Global HTTP Load Balancer
#   - Health checks and firewall rules
#
# Prerequisites:
#   - Google Cloud SDK (gcloud) installed and authenticated
#   - A GCP project with billing enabled
#   - Compute Engine API enabled
#
# Usage:
#   chmod +x deploy.sh
#   ./deploy.sh
# ============================================================================

set -euo pipefail

# ─── Configuration ──────────────────────────────────────────────────────────
PROJECT_ID="${GCP_PROJECT_ID:-$(gcloud config get-value project)}"
REGION="us-central1"
ZONE="us-central1-a"
BUCKET_NAME="${PROJECT_ID}-video-bucket"
INSTANCE_PREFIX="video-server"
INSTANCE_COUNT=3
MACHINE_TYPE="e2-medium"
IMAGE_FAMILY="debian-11"
IMAGE_PROJECT="debian-cloud"
INSTANCE_GROUP_NAME="video-instance-group"
HEALTH_CHECK_NAME="video-health-check"
BACKEND_SERVICE_NAME="video-backend-service"
URL_MAP_NAME="video-url-map"
HTTP_PROXY_NAME="video-http-proxy"
FORWARDING_RULE_NAME="video-forwarding-rule"
STATIC_IP_NAME="video-streaming-ip"
FIREWALL_RULE_NAME="allow-http-video"
SERVICE_ACCOUNT_NAME="video-streaming-sa"
TAG="video-server"

# ─── Colors for output ─────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info()    { echo -e "${BLUE}[INFO]${NC}    $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC}    $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $1"; }

# ─── Banner ─────────────────────────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║     GCP Video Streaming Infrastructure — Deployment         ║"
echo "║     Project: ${PROJECT_ID}                                  ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# ─── Step 1: Create Service Account ────────────────────────────────────────
log_info "Step 1/9: Creating service account..."

if gcloud iam service-accounts describe "${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" &>/dev/null; then
    log_warn "Service account already exists. Skipping."
else
    gcloud iam service-accounts create "${SERVICE_ACCOUNT_NAME}" \
        --display-name="Video Streaming Service Account" \
        --project="${PROJECT_ID}"

    # Grant Storage Object Viewer role (least privilege)
    gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
        --member="serviceAccount:${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
        --role="roles/storage.objectViewer" \
        --quiet
    log_success "Service account created with Storage Object Viewer role."
fi

# ─── Step 2: Create Cloud Storage Bucket ───────────────────────────────────
log_info "Step 2/9: Creating Cloud Storage bucket..."

if gsutil ls -b "gs://${BUCKET_NAME}" &>/dev/null; then
    log_warn "Bucket gs://${BUCKET_NAME} already exists. Skipping."
else
    gsutil mb -p "${PROJECT_ID}" -l "${REGION}" -c STANDARD "gs://${BUCKET_NAME}"
    gsutil uniformbucketlevelaccess set on "gs://${BUCKET_NAME}"
    log_success "Bucket gs://${BUCKET_NAME} created."
fi

# ─── Step 3: Create Firewall Rule ──────────────────────────────────────────
log_info "Step 3/9: Creating firewall rule for HTTP traffic (port 80)..."

if gcloud compute firewall-rules describe "${FIREWALL_RULE_NAME}" --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "Firewall rule already exists. Skipping."
else
    gcloud compute firewall-rules create "${FIREWALL_RULE_NAME}" \
        --project="${PROJECT_ID}" \
        --direction=INGRESS \
        --priority=1000 \
        --network=default \
        --action=ALLOW \
        --rules=tcp:80 \
        --source-ranges=0.0.0.0/0 \
        --target-tags="${TAG}" \
        --description="Allow HTTP traffic for video streaming servers"
    log_success "Firewall rule created."
fi

# ─── Step 4: Create Compute Engine VM Instances ────────────────────────────
log_info "Step 4/9: Provisioning ${INSTANCE_COUNT} Compute Engine VMs..."

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for i in $(seq 1 ${INSTANCE_COUNT}); do
    INSTANCE_NAME="${INSTANCE_PREFIX}-${i}"
    
    if gcloud compute instances describe "${INSTANCE_NAME}" --zone="${ZONE}" --project="${PROJECT_ID}" &>/dev/null; then
        log_warn "Instance ${INSTANCE_NAME} already exists. Skipping."
    else
        gcloud compute instances create "${INSTANCE_NAME}" \
            --project="${PROJECT_ID}" \
            --zone="${ZONE}" \
            --machine-type="${MACHINE_TYPE}" \
            --image-family="${IMAGE_FAMILY}" \
            --image-project="${IMAGE_PROJECT}" \
            --tags="${TAG}" \
            --service-account="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
            --scopes="storage-ro" \
            --metadata-from-file=startup-script="${SCRIPT_DIR}/startup-script.sh" \
            --metadata=BUCKET_NAME="${BUCKET_NAME}"
        log_success "Instance ${INSTANCE_NAME} created."
    fi
done

# Wait for instances to initialize
log_info "Waiting 30 seconds for instances to initialize..."
sleep 30

# ─── Step 5: Create Unmanaged Instance Group ───────────────────────────────
log_info "Step 5/9: Creating unmanaged instance group..."

if gcloud compute instance-groups unmanaged describe "${INSTANCE_GROUP_NAME}" --zone="${ZONE}" --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "Instance group already exists. Skipping."
else
    gcloud compute instance-groups unmanaged create "${INSTANCE_GROUP_NAME}" \
        --project="${PROJECT_ID}" \
        --zone="${ZONE}" \
        --description="Video streaming server instance group"

    # Add instances to the group
    INSTANCES=""
    for i in $(seq 1 ${INSTANCE_COUNT}); do
        INSTANCES="${INSTANCES}${INSTANCE_PREFIX}-${i},"
    done
    INSTANCES="${INSTANCES%,}"  # Remove trailing comma

    gcloud compute instance-groups unmanaged add-instances "${INSTANCE_GROUP_NAME}" \
        --project="${PROJECT_ID}" \
        --zone="${ZONE}" \
        --instances="${INSTANCES}"

    # Set named port
    gcloud compute instance-groups set-named-ports "${INSTANCE_GROUP_NAME}" \
        --project="${PROJECT_ID}" \
        --zone="${ZONE}" \
        --named-ports=http:80
    log_success "Instance group created with ${INSTANCE_COUNT} instances."
fi

# ─── Step 6: Reserve Global Static IP ──────────────────────────────────────
log_info "Step 6/9: Reserving global static IP address..."

if gcloud compute addresses describe "${STATIC_IP_NAME}" --global --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "Static IP already reserved. Skipping."
else
    gcloud compute addresses create "${STATIC_IP_NAME}" \
        --project="${PROJECT_ID}" \
        --global \
        --ip-version=IPV4
    log_success "Static IP reserved."
fi

STATIC_IP=$(gcloud compute addresses describe "${STATIC_IP_NAME}" \
    --global --project="${PROJECT_ID}" --format="get(address)")
log_info "Static IP: ${STATIC_IP}"

# ─── Step 7: Create Health Check ───────────────────────────────────────────
log_info "Step 7/9: Creating HTTP health check..."

if gcloud compute health-checks describe "${HEALTH_CHECK_NAME}" --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "Health check already exists. Skipping."
else
    gcloud compute health-checks create http "${HEALTH_CHECK_NAME}" \
        --project="${PROJECT_ID}" \
        --port=80 \
        --request-path="/" \
        --check-interval=10s \
        --timeout=5s \
        --healthy-threshold=2 \
        --unhealthy-threshold=3
    log_success "Health check created."
fi

# ─── Step 8: Create Backend Service ────────────────────────────────────────
log_info "Step 8/9: Creating backend service and linking instance group..."

if gcloud compute backend-services describe "${BACKEND_SERVICE_NAME}" --global --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "Backend service already exists. Skipping."
else
    gcloud compute backend-services create "${BACKEND_SERVICE_NAME}" \
        --project="${PROJECT_ID}" \
        --global \
        --protocol=HTTP \
        --port-name=http \
        --health-checks="${HEALTH_CHECK_NAME}" \
        --timeout=30s

    gcloud compute backend-services add-backend "${BACKEND_SERVICE_NAME}" \
        --project="${PROJECT_ID}" \
        --global \
        --instance-group="${INSTANCE_GROUP_NAME}" \
        --instance-group-zone="${ZONE}" \
        --balancing-mode=UTILIZATION \
        --max-utilization=0.8
    log_success "Backend service created."
fi

# ─── Step 9: Create Load Balancer (URL Map + HTTP Proxy + Forwarding Rule) ─
log_info "Step 9/9: Setting up Global HTTP Load Balancer..."

# URL Map
if gcloud compute url-maps describe "${URL_MAP_NAME}" --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "URL map already exists. Skipping."
else
    gcloud compute url-maps create "${URL_MAP_NAME}" \
        --project="${PROJECT_ID}" \
        --default-service="${BACKEND_SERVICE_NAME}"
    log_success "URL map created."
fi

# HTTP Proxy
if gcloud compute target-http-proxies describe "${HTTP_PROXY_NAME}" --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "HTTP proxy already exists. Skipping."
else
    gcloud compute target-http-proxies create "${HTTP_PROXY_NAME}" \
        --project="${PROJECT_ID}" \
        --url-map="${URL_MAP_NAME}"
    log_success "HTTP proxy created."
fi

# Forwarding Rule
if gcloud compute forwarding-rules describe "${FORWARDING_RULE_NAME}" --global --project="${PROJECT_ID}" &>/dev/null; then
    log_warn "Forwarding rule already exists. Skipping."
else
    gcloud compute forwarding-rules create "${FORWARDING_RULE_NAME}" \
        --project="${PROJECT_ID}" \
        --global \
        --target-http-proxy="${HTTP_PROXY_NAME}" \
        --address="${STATIC_IP_NAME}" \
        --ports=80
    log_success "Forwarding rule created."
fi

# ─── Summary ───────────────────────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║              ✅  DEPLOYMENT COMPLETE                        ║"
echo "╠══════════════════════════════════════════════════════════════╣"
echo "║                                                            ║"
echo "║  Load Balancer IP:  ${STATIC_IP}                           ║"
echo "║  Access URL:        http://${STATIC_IP}                    ║"
echo "║                                                            ║"
echo "║  VMs Created:       ${INSTANCE_COUNT}                      ║"
echo "║  Region:            ${REGION}                              ║"
echo "║  Zone:              ${ZONE}                                ║"
echo "║  Bucket:            gs://${BUCKET_NAME}                    ║"
echo "║                                                            ║"
echo "║  Note: It may take 3-5 minutes for the load balancer       ║"
echo "║        to become fully operational.                         ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
