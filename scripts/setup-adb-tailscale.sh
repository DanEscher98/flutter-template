#!/usr/bin/env bash
# Setup ADB over Tailscale for Waydroid
# Run this on the LOCAL machine (fedora-e7470)

set -euo pipefail

ADB_PORT="${ADB_PORT:-5555}"

echo "=== ADB over Tailscale Setup ==="
echo ""

# Check Tailscale
echo "Checking Tailscale..."
if ! command -v tailscale &>/dev/null; then
    echo "ERROR: Tailscale is not installed"
    echo "Install: https://tailscale.com/download/linux"
    exit 1
fi

if ! tailscale status &>/dev/null; then
    echo "ERROR: Tailscale is not running or not logged in"
    echo "Run: sudo tailscale up"
    exit 1
fi

LOCAL_IP=$(tailscale ip -4 2>/dev/null || echo "unknown")
LOCAL_HOST=$(tailscale status --self --json 2>/dev/null | grep -oP '"DNSName":"[^"]*' | head -1 | sed 's/"DNSName":"//' | sed 's/\.$//' || hostname)
echo "  Tailscale IP: $LOCAL_IP"
echo "  Hostname: $LOCAL_HOST"
echo ""

# Check/Start Waydroid
echo "Checking Waydroid..."
if ! command -v waydroid &>/dev/null; then
    echo "ERROR: Waydroid is not installed"
    echo "Install: https://docs.waydro.id/usage/install-on-desktops"
    exit 1
fi

if waydroid status 2>/dev/null | grep -q "RUNNING"; then
    echo "  Waydroid is already running"
else
    echo "  Starting Waydroid session..."
    waydroid session start &
    sleep 8
    if waydroid status 2>/dev/null | grep -q "RUNNING"; then
        echo "  Waydroid started"
    else
        echo "  WARNING: Waydroid may still be starting. Check with: waydroid status"
    fi
fi
echo ""

# Get Waydroid IP and connect ADB
echo "Connecting ADB..."
WAYDROID_IP=$(waydroid status 2>/dev/null | grep -oP 'IP address:\s*\K[\d.]+' || echo "192.168.240.112")
adb connect "$WAYDROID_IP:5555" 2>/dev/null || true
echo "  ADB connected to $WAYDROID_IP:5555"
echo ""

# Expose ADB over Tailscale
echo "Exposing ADB on port $ADB_PORT for Tailscale..."
adb tcpip "$ADB_PORT"
echo "  ADB exposed on :$ADB_PORT"
echo ""

# Summary
echo "=== Setup Complete ==="
echo ""
echo "From the GCP instance, connect with:"
echo "  adb connect ${LOCAL_HOST}:${ADB_PORT}"
echo ""
echo "Or use Justfile:"
echo "  just adb-connect-remote"
echo ""
