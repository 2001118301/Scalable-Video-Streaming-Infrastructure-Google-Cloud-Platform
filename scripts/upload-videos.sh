#!/bin/bash
# ============================================================================
# upload-videos.sh — Upload Video Files to Cloud Storage
# ============================================================================
# Uploads video files to the GCP Cloud Storage bucket for streaming.
#
# Usage:
#   ./upload-videos.sh [path-to-video-directory]
#   ./upload-videos.sh ./my-videos/
#   ./upload-videos.sh video.mp4
# ============================================================================

set -euo pipefail

PROJECT_ID="${GCP_PROJECT_ID:-$(gcloud config get-value project)}"
BUCKET_NAME="${PROJECT_ID}-video-bucket"

GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

if [ $# -eq 0 ]; then
    echo -e "${RED}Usage: ./upload-videos.sh <video-file-or-directory>${NC}"
    echo ""
    echo "Examples:"
    echo "  ./upload-videos.sh sample.mp4"
    echo "  ./upload-videos.sh ./videos/"
    exit 1
fi

SOURCE="$1"

echo -e "${BLUE}Uploading to gs://${BUCKET_NAME}...${NC}"
echo ""

if [ -d "${SOURCE}" ]; then
    # Upload all video files from directory
    gsutil -m cp -r "${SOURCE}"/*.mp4 "gs://${BUCKET_NAME}/" 2>/dev/null || true
    gsutil -m cp -r "${SOURCE}"/*.webm "gs://${BUCKET_NAME}/" 2>/dev/null || true
    gsutil -m cp -r "${SOURCE}"/*.ogv "gs://${BUCKET_NAME}/" 2>/dev/null || true
elif [ -f "${SOURCE}" ]; then
    # Upload single file
    gsutil cp "${SOURCE}" "gs://${BUCKET_NAME}/"
else
    echo -e "${RED}Error: ${SOURCE} not found.${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}✅ Upload complete!${NC}"
echo ""
echo "Files in bucket:"
gsutil ls "gs://${BUCKET_NAME}/"
