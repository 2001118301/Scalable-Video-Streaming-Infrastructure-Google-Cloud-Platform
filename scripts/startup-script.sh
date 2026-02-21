#!/bin/bash
# ============================================================================
# startup-script.sh — VM Startup Script
# ============================================================================
# This script runs automatically when each Compute Engine VM instance starts.
# It installs and configures:
#   - Nginx web server for video streaming
#   - gcsfuse to mount Cloud Storage bucket as a local filesystem
#   - Video directory structure and permissions
# ============================================================================

set -euo pipefail

# ─── Retrieve metadata ─────────────────────────────────────────────────────
BUCKET_NAME=$(curl -s "http://metadata.google.internal/computeMetadata/v1/instance/attributes/BUCKET_NAME" \
    -H "Metadata-Flavor: Google")
INSTANCE_NAME=$(curl -s "http://metadata.google.internal/computeMetadata/v1/instance/name" \
    -H "Metadata-Flavor: Google")

echo "[$(date)] Starting setup for ${INSTANCE_NAME}..."

# ─── Install dependencies ──────────────────────────────────────────────────
echo "[$(date)] Installing Nginx and gcsfuse..."

# Update package lists
apt-get update -y

# Install Nginx
apt-get install -y nginx

# Install gcsfuse
export GCSFUSE_REPO=gcsfuse-$(lsb_release -c -s)
echo "deb [signed-by=/usr/share/keyrings/cloud.google.asc] https://packages.cloud.google.com/apt ${GCSFUSE_REPO} main" \
    | tee /etc/apt/sources.list.d/gcsfuse.list
curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
    | tee /usr/share/keyrings/cloud.google.asc
apt-get update -y
apt-get install -y gcsfuse

echo "[$(date)] Dependencies installed successfully."

# ─── Create video directory and mount Cloud Storage ─────────────────────────
echo "[$(date)] Mounting Cloud Storage bucket: ${BUCKET_NAME}..."

VIDEO_DIR="/var/www/html/videos"
mkdir -p "${VIDEO_DIR}"

# Mount the bucket using gcsfuse
gcsfuse --implicit-dirs "${BUCKET_NAME}" "${VIDEO_DIR}"

# Add to fstab for persistence across reboots
echo "${BUCKET_NAME} ${VIDEO_DIR} gcsfuse implicit_dirs,allow_other,file_mode=644,dir_mode=755 0 0" \
    >> /etc/fstab

echo "[$(date)] Cloud Storage bucket mounted at ${VIDEO_DIR}."

# ─── Configure Nginx ───────────────────────────────────────────────────────
echo "[$(date)] Configuring Nginx for video streaming..."

cat > /etc/nginx/sites-available/video-streaming <<'NGINX_CONF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root /var/www/html;
    index index.html;

    server_name _;

    # Main page
    location / {
        try_files $uri $uri/ =404;
    }

    # Video streaming with byte-range support
    location /videos/ {
        alias /var/www/html/videos/;

        # Enable byte-range requests for video seeking
        add_header Accept-Ranges bytes;

        # CORS headers for cross-origin video playback
        add_header Access-Control-Allow-Origin *;
        add_header Access-Control-Allow-Methods "GET, HEAD, OPTIONS";

        # Cache control for performance
        add_header Cache-Control "public, max-age=3600";

        # Proper MIME types
        types {
            video/mp4  mp4;
            video/webm webm;
            video/ogg  ogv;
        }

        # Enable sendfile for efficient file serving
        sendfile on;
        tcp_nopush on;
        tcp_nodelay on;
    }

    # Health check endpoint for load balancer
    location /health {
        access_log off;
        return 200 'OK';
        add_header Content-Type text/plain;
    }
}
NGINX_CONF

# Enable the site
ln -sf /etc/nginx/sites-available/video-streaming /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# ─── Create landing page ───────────────────────────────────────────────────
echo "[$(date)] Creating video streaming landing page..."

HOSTNAME=$(hostname)

cat > /var/www/html/index.html <<HTML
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>GCP Video Streaming Service</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: linear-gradient(135deg, #0f0c29, #302b63, #24243e);
            color: #fff;
            min-height: 100vh;
        }
        .container { max-width: 1200px; margin: 0 auto; padding: 2rem; }
        header {
            text-align: center;
            padding: 3rem 0;
            border-bottom: 1px solid rgba(255,255,255,0.1);
        }
        header h1 {
            font-size: 2.5rem;
            background: linear-gradient(90deg, #4facfe, #00f2fe);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
        }
        header p { color: #aaa; margin-top: 0.5rem; }
        .server-badge {
            display: inline-block;
            margin-top: 1rem;
            padding: 0.5rem 1rem;
            background: rgba(79, 172, 254, 0.2);
            border: 1px solid rgba(79, 172, 254, 0.3);
            border-radius: 20px;
            font-size: 0.85rem;
            color: #4facfe;
        }
        .video-grid {
            display: grid;
            grid-template-columns: repeat(auto-fill, minmax(350px, 1fr));
            gap: 2rem;
            margin-top: 2rem;
        }
        .video-card {
            background: rgba(255,255,255,0.05);
            border-radius: 12px;
            overflow: hidden;
            border: 1px solid rgba(255,255,255,0.1);
            transition: transform 0.3s, box-shadow 0.3s;
        }
        .video-card:hover {
            transform: translateY(-4px);
            box-shadow: 0 12px 40px rgba(79, 172, 254, 0.15);
        }
        video { width: 100%; display: block; }
        .video-info { padding: 1rem; }
        .video-info h3 { font-size: 1.1rem; margin-bottom: 0.3rem; }
        .video-info p { color: #888; font-size: 0.85rem; }
        .status {
            text-align: center;
            margin-top: 3rem;
            padding: 2rem;
            background: rgba(255,255,255,0.03);
            border-radius: 12px;
        }
        .status h2 { color: #4facfe; margin-bottom: 1rem; }
        .status-grid { display: flex; justify-content: center; gap: 3rem; flex-wrap: wrap; }
        .status-item { text-align: center; }
        .status-item .value { font-size: 2rem; font-weight: bold; color: #00f2fe; }
        .status-item .label { font-size: 0.8rem; color: #888; margin-top: 0.3rem; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>🎬 GCP Video Streaming Service</h1>
            <p>Scalable video streaming powered by Google Cloud Platform</p>
            <div class="server-badge">Served by: ${HOSTNAME}</div>
        </header>

        <div class="video-grid" id="videoGrid">
            <div class="video-card">
                <video controls preload="metadata">
                    <source src="/videos/sample.mp4" type="video/mp4">
                    Your browser does not support video.
                </video>
                <div class="video-info">
                    <h3>Sample Video</h3>
                    <p>Streaming from Cloud Storage via ${HOSTNAME}</p>
                </div>
            </div>
        </div>

        <div class="status">
            <h2>⚡ System Status</h2>
            <div class="status-grid">
                <div class="status-item">
                    <div class="value">✓</div>
                    <div class="label">Nginx Active</div>
                </div>
                <div class="status-item">
                    <div class="value">✓</div>
                    <div class="label">Storage Mounted</div>
                </div>
                <div class="status-item">
                    <div class="value">✓</div>
                    <div class="label">Load Balanced</div>
                </div>
            </div>
        </div>
    </div>
</body>
</html>
HTML

# ─── Start Nginx ────────────────────────────────────────────────────────────
echo "[$(date)] Starting Nginx..."
nginx -t
systemctl enable nginx
systemctl restart nginx

echo "[$(date)] ✅ Setup complete for ${INSTANCE_NAME}!"
echo "[$(date)] Video streaming server is ready at http://$(curl -s http://metadata.google.internal/computeMetadata/v1/instance/network-interfaces/0/access-configs/0/external-ip -H 'Metadata-Flavor: Google')"
