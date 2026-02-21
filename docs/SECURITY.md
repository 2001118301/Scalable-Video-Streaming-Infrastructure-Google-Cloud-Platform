# Security Documentation

## Overview

This document outlines the security measures implemented in the GCP Video Streaming Infrastructure. Security follows the **principle of least privilege** and **defense in depth**.

## Security Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    SECURITY LAYERS                       │
│                                                         │
│  Layer 1: Network Security                              │
│  ├─ VPC Network (default)                               │
│  ├─ Firewall Rules (allow only port 80)                 │
│  └─ No SSH access from public internet                  │
│                                                         │
│  Layer 2: Identity & Access Management                  │
│  ├─ Dedicated Service Account                           │
│  ├─ Least Privilege (Storage Object Viewer only)        │
│  └─ No project-wide admin access                        │
│                                                         │
│  Layer 3: Data Protection                               │
│  ├─ Encryption at rest (Google-managed keys)            │
│  ├─ Uniform bucket-level access control                 │
│  └─ No public bucket access                             │
│                                                         │
│  Layer 4: Availability & Monitoring                     │
│  ├─ Health checks (10s interval)                        │
│  ├─ Auto-removal of unhealthy instances                 │
│  └─ Load balancer DDoS protection                       │
└─────────────────────────────────────────────────────────┘
```

## IAM Configuration

### Service Account
- **Name**: `video-streaming-sa`
- **Role**: `roles/storage.objectViewer`
- **Scope**: Storage read-only (`storage-ro`)

This ensures VMs can only **read** video files from Cloud Storage. They cannot:
- Delete or modify files
- Access other buckets
- Perform any administrative operations

### Best Practices Applied
- ✅ Dedicated service account (not default compute SA)
- ✅ Minimal required role assignment
- ✅ OAuth2 scopes restricted to storage read-only

## Network Security

### Firewall Rules
| Rule | Direction | Priority | Action | Ports | Source | Target |
|------|-----------|----------|--------|-------|--------|--------|
| `allow-http-video` | Ingress | 1000 | Allow | TCP:80 | `0.0.0.0/0` | `video-server` tag |

### VPC Configuration
- **Network**: Default VPC
- **Restricted Ports**: Only port 80 is exposed
- **Network Tags**: Used for granular firewall targeting

## Data Encryption

### At Rest
- All files in Cloud Storage are encrypted using **Google-managed encryption keys**
- Encryption is automatic and transparent
- No additional configuration required

### In Transit (Future Enhancement)
- SSL/TLS certificates can be added to the load balancer
- Upgrade forwarding rule to HTTPS (port 443)
- Use Google-managed SSL certificates for automatic renewal

## Health Checks & Availability

### Configuration
- **Protocol**: HTTP
- **Port**: 80
- **Path**: `/health`
- **Check Interval**: 10 seconds
- **Timeout**: 5 seconds
- **Healthy Threshold**: 2 consecutive successes
- **Unhealthy Threshold**: 3 consecutive failures

### Protection Benefits
- Unhealthy instances are automatically removed from the backend pool
- Traffic is only sent to responsive servers
- Provides basic protection against compromised instances

## Future Security Enhancements

| Enhancement | Priority | Status |
|-------------|----------|--------|
| SSL/TLS certificates (HTTPS) | High | Planned |
| Cloud Armor WAF | Medium | Planned |
| VPC Service Controls | Medium | Planned |
| Signed URLs for video access | Low | Planned |
| Cloud Audit Logging | Low | Planned |
