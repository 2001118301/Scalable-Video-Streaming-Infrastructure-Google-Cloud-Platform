#!/bin/bash
# ============================================================================
# cleanup.sh — Tear Down All GCP Resources
# ============================================================================
# Removes all resources created by deploy.sh in reverse order.
# Use this to avoid incurring unnecessary charges.
#
# Usage:
#   chmod +x cleanup.sh
#   ./cleanup.sh
# ============================================================================

set -euo pipefail

# ─── Configuration (must match deploy.sh) ───────────────────────────────────
PROJECT_ID="${GCP_PROJECT_ID:-$(gcloud config get-value project)}"
ZONE="us-central1-a"
BUCKET_NAME="${PROJECT_ID}-video-bucket"
INSTANCE_PREFIX="video-server"
INSTANCE_COUNT=3
INSTANCE_GROUP_NAME="video-instance-group"
HEALTH_CHECK_NAME="video-health-check"
BACKEND_SERVICE_NAME="video-backend-service"
URL_MAP_NAME="video-url-map"
HTTP_PROXY_NAME="video-http-proxy"
FORWARDING_RULE_NAME="video-forwarding-rule"
STATIC_IP_NAME="video-streaming-ip"
FIREWALL_RULE_NAME="allow-http-video"
SERVICE_ACCOUNT_NAME="video-streaming-sa"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║     ⚠️  GCP Video Streaming — Resource Cleanup              ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

read -p "Are you sure you want to delete ALL resources? (yes/no): " CONFIRM
if [[ "${CONFIRM}" != "yes" ]]; then
    echo -e "${YELLOW}Cleanup cancelled.${NC}"
    exit 0
fi

echo ""

# Delete in reverse order of creation
echo -e "${YELLOW}[1/8]${NC} Deleting forwarding rule..."
gcloud compute forwarding-rules delete "${FORWARDING_RULE_NAME}" \
    --global --project="${PROJECT_ID}" --quiet 2>/dev/null || true

echo -e "${YELLOW}[2/8]${NC} Deleting HTTP proxy..."
gcloud compute target-http-proxies delete "${HTTP_PROXY_NAME}" \
    --project="${PROJECT_ID}" --quiet 2>/dev/null || true

echo -e "${YELLOW}[3/8]${NC} Deleting URL map..."
gcloud compute url-maps delete "${URL_MAP_NAME}" \
    --project="${PROJECT_ID}" --quiet 2>/dev/null || true

echo -e "${YELLOW}[4/8]${NC} Deleting backend service..."
gcloud compute backend-services delete "${BACKEND_SERVICE_NAME}" \
    --global --project="${PROJECT_ID}" --quiet 2>/dev/null || true

echo -e "${YELLOW}[5/8]${NC} Deleting health check..."
gcloud compute health-checks delete "${HEALTH_CHECK_NAME}" \
    --project="${PROJECT_ID}" --quiet 2>/dev/null || true

echo -e "${YELLOW}[6/8]${NC} Deleting instance group and VMs..."
gcloud compute instance-groups unmanaged delete "${INSTANCE_GROUP_NAME}" \
    --zone="${ZONE}" --project="${PROJECT_ID}" --quiet 2>/dev/null || true

for i in $(seq 1 ${INSTANCE_COUNT}); do
    INSTANCE_NAME="${INSTANCE_PREFIX}-${i}"
    echo "  Deleting ${INSTANCE_NAME}..."
    gcloud compute instances delete "${INSTANCE_NAME}" \
        --zone="${ZONE}" --project="${PROJECT_ID}" --quiet 2>/dev/null || true
done

echo -e "${YELLOW}[7/8]${NC} Releasing static IP and deleting firewall rule..."
gcloud compute addresses delete "${STATIC_IP_NAME}" \
    --global --project="${PROJECT_ID}" --quiet 2>/dev/null || true
gcloud compute firewall-rules delete "${FIREWALL_RULE_NAME}" \
    --project="${PROJECT_ID}" --quiet 2>/dev/null || true

echo -e "${YELLOW}[8/8]${NC} Deleting Cloud Storage bucket..."
gsutil -m rm -r "gs://${BUCKET_NAME}" 2>/dev/null || true

echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅  ALL RESOURCES DELETED                       ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""
