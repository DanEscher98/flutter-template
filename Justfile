# Flutter Template - Development Commands (Split Workflow: Instance + Waydroid)
# Usage: just <recipe>

# Load .env if present
set dotenv-load

# App package name
APP_PKG := env_var_or_default("APP_PKG", "com.example.flutter_template")

# Remote/local host names (Tailscale hostnames)
REMOTE_HOST := env_var_or_default("REMOTE_HOST", "dev-workstation")
LOCAL_HOST := env_var_or_default("LOCAL_HOST", "fedora-e7470")
ADB_PORT := env_var_or_default("ADB_PORT", "5555")

# Project directory on remote host
PROJECT_DIR := env_var_or_default("PROJECT_DIR", justfile_directory())

# APK output path
APK_DEBUG := "build/app/outputs/flutter-apk/app-debug.apk"
APK_RELEASE := "build/app/outputs/flutter-apk/app-release.apk"

# Default - show available commands
default:
    @just --list

# ─────────────────────────────────────────────────────────────
# Dev - Flutter Run / Hot Reload / Attach
# ─────────────────────────────────────────────────────────────

# Run app on connected device (debug)
dev:
    flutter run

# Run app with verbose logging
dev-verbose:
    flutter run --verbose

# Attach to running app for hot reload (local device)
dev-attach:
    flutter attach --device-id {{LOCAL_HOST}}:{{ADB_PORT}}

# Attach to specific device by ID
dev-attach-device DEVICE_ID:
    flutter attach --device-id {{DEVICE_ID}}

# Run with dart-define environment variables
dev-env:
    flutter run --dart-define=API_URL=${API_URL:-http://localhost:3000}

# ─────────────────────────────────────────────────────────────
# Build - APK/AAB Builds
# ─────────────────────────────────────────────────────────────

# Build debug APK
build-debug:
    flutter build apk --debug

# Build release APK
build-release:
    flutter build apk --release

# Build release APK with split per ABI (smaller APKs)
build-split:
    flutter build apk --release --split-per-abi

# Build Android App Bundle (for Play Store)
build-aab:
    flutter build appbundle --release

# Build with dart-define environment variables
build-env:
    flutter build apk --release --dart-define=API_URL=${API_URL:-http://localhost:3000}

# Clean build artifacts
build-clean:
    flutter clean && flutter pub get

# ─────────────────────────────────────────────────────────────
# Test - Unit, Widget, Integration
# ─────────────────────────────────────────────────────────────

# Run all tests
test:
    flutter test

# Run tests with coverage
test-coverage:
    flutter test --coverage

# Run a specific test file
test-file FILE:
    flutter test {{FILE}}

# Run integration tests on device
test-integration:
    flutter test integration_test/

# ─────────────────────────────────────────────────────────────
# Lint - Analyze, Format
# ─────────────────────────────────────────────────────────────

# Run Flutter analyzer
lint:
    flutter analyze

# Check formatting (dry run)
format-check:
    dart format --set-exit-if-changed .

# Format all Dart code
format:
    dart format .

# Auto-fix lint issues
lint-fix:
    dart fix --apply

# ─────────────────────────────────────────────────────────────
# Check - Composite Quality Gate
# ─────────────────────────────────────────────────────────────

# Run all quality checks (analyze + format + test)
check: lint format-check test

# Fix all auto-fixable issues
fix: lint-fix format

# ─────────────────────────────────────────────────────────────
# ADB - Device Connection
# ─────────────────────────────────────────────────────────────

# Connect ADB to local Waydroid
adb-connect:
    #!/usr/bin/env bash
    echo "Connecting ADB to Waydroid..."
    WAYDROID_IP=$(waydroid status 2>/dev/null | grep -oP 'IP address:\s*\K[\d.]+' || echo "192.168.240.112")
    if [ -z "$WAYDROID_IP" ] || [ "$WAYDROID_IP" = "192.168.240.112" ]; then
        if ! waydroid status &>/dev/null; then
            echo "Warning: Waydroid may not be running. Start it first with: just waydroid-start"
        fi
        WAYDROID_IP="192.168.240.112"
    fi
    adb connect "$WAYDROID_IP:5555"
    echo "Connected to $WAYDROID_IP:5555"

# Connect ADB to local Waydroid from remote instance (via Tailscale)
adb-connect-remote:
    adb connect {{LOCAL_HOST}}:{{ADB_PORT}}

# Expose ADB over Tailscale (run on local machine)
adb-expose:
    adb tcpip {{ADB_PORT}}
    @echo "ADB exposed on :{{ADB_PORT}} — remote can now connect via: adb connect {{LOCAL_HOST}}:{{ADB_PORT}}"

# List connected devices
adb-devices:
    adb devices -l

# Restart ADB server
adb-restart:
    @echo "Restarting ADB server..."
    adb kill-server
    adb start-server
    @echo "ADB restarted. Run 'just adb-connect' to reconnect."

# Set up ADB reverse port forwarding (API server)
adb-ports:
    #!/usr/bin/env bash
    echo "Setting up ADB reverse port forwarding..."
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    adb -s "$DEVICE" reverse tcp:3000 tcp:3000
    echo "  Port 3000 (API server) forwarded"

# ─────────────────────────────────────────────────────────────
# App - Install, Launch, Screenshot, Clear, Logs
# ─────────────────────────────────────────────────────────────

# Install debug APK on device
app-install:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    echo "Installing debug APK..."
    adb -s "$DEVICE" install -r {{APK_DEBUG}}

# Install release APK on device
app-install-release:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    echo "Installing release APK..."
    adb -s "$DEVICE" install -r {{APK_RELEASE}}

# Install APK from custom path
app-install-path APK_PATH:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    echo "Installing APK..."
    adb -s "$DEVICE" install -r "{{APK_PATH}}"

# Launch app on device
app-launch:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    echo "Launching {{APP_PKG}}..."
    adb -s "$DEVICE" shell am start -n {{APP_PKG}}/.MainActivity

# Force stop and relaunch app
app-restart:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    echo "Restarting app..."
    adb -s "$DEVICE" shell am force-stop {{APP_PKG}}
    sleep 1
    adb -s "$DEVICE" shell am start -n {{APP_PKG}}/.MainActivity
    echo "App restarted!"

# Clear app data
app-clear:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    echo "Clearing app data..."
    adb -s "$DEVICE" shell pm clear {{APP_PKG}}
    echo "App data cleared."

# Take screenshot from device
app-screenshot:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    FILEPATH="/tmp/screenshot_$TIMESTAMP.png"
    adb -s "$DEVICE" exec-out screencap -p > "$FILEPATH"
    echo "Screenshot saved to $FILEPATH"

# Stream device logs (Flutter only)
app-logs:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -z "$DEVICE" ]; then
        echo "No device connected. Run: just adb-connect"
        exit 1
    fi
    adb -s "$DEVICE" logcat -s flutter

# Stream all device logs
app-logs-all:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    adb -s "$DEVICE" logcat

# Uninstall app from device
app-uninstall:
    #!/usr/bin/env bash
    DEVICE=$(adb devices | grep -oP '[\d.]+:[\d]+' | head -1)
    adb -s "$DEVICE" uninstall {{APP_PKG}}

# ─────────────────────────────────────────────────────────────
# Waydroid - Android Container (Local Machine)
# ─────────────────────────────────────────────────────────────

# Full Waydroid setup (start + connect + expose ADB)
waydroid-setup: waydroid-start
    @sleep 3
    @just adb-connect
    @sleep 1
    @just adb-expose

# Start Waydroid container session
waydroid-start:
    #!/usr/bin/env bash
    echo "Starting Waydroid session..."
    if waydroid status 2>/dev/null | grep -q "RUNNING"; then
        echo "Waydroid already running"
    else
        waydroid session start &
        sleep 5
        if waydroid status 2>/dev/null | grep -q "RUNNING"; then
            echo "Waydroid started"
        else
            echo "Waydroid still starting..."
            sleep 5
        fi
    fi

# Stop Waydroid session
waydroid-stop:
    @echo "Stopping Waydroid session..."
    waydroid session stop

# Check Waydroid status
waydroid-status:
    @waydroid status

# Show Waydroid in a window
waydroid-show:
    waydroid show-full-ui

# ─────────────────────────────────────────────────────────────
# Remote - Build on Instance, Deploy to Local
# ─────────────────────────────────────────────────────────────

# Sync project to remote instance
remote-sync:
    rsync -avz --exclude='build/' --exclude='.dart_tool/' --exclude='.gradle/' \
        . {{REMOTE_HOST}}:{{PROJECT_DIR}}/

# Build debug APK on remote instance
remote-build:
    #!/usr/bin/env bash
    echo "Building APK on {{REMOTE_HOST}}..."
    ssh {{REMOTE_HOST}} "cd {{PROJECT_DIR}} && flutter build apk --debug"
    echo "Fetching APK..."
    mkdir -p build/app/outputs/flutter-apk/
    scp {{REMOTE_HOST}}:{{PROJECT_DIR}}/{{APK_DEBUG}} {{APK_DEBUG}}
    echo "APK downloaded to {{APK_DEBUG}}"

# Build release APK on remote instance
remote-build-release:
    #!/usr/bin/env bash
    echo "Building release APK on {{REMOTE_HOST}}..."
    ssh {{REMOTE_HOST}} "cd {{PROJECT_DIR}} && flutter build apk --release"
    echo "Fetching APK..."
    mkdir -p build/app/outputs/flutter-apk/
    scp {{REMOTE_HOST}}:{{PROJECT_DIR}}/{{APK_RELEASE}} {{APK_RELEASE}}
    echo "APK downloaded to {{APK_RELEASE}}"

# Full pipeline: sync → build on instance → install → launch on local device
remote-deploy:
    #!/usr/bin/env bash
    echo "=== Remote Deploy Pipeline ==="
    echo ""
    echo "1/4 Syncing project to {{REMOTE_HOST}}..."
    just remote-sync
    echo ""
    echo "2/4 Building APK on {{REMOTE_HOST}}..."
    just remote-build
    echo ""
    echo "3/4 Installing APK..."
    just app-install
    echo ""
    echo "4/4 Launching app..."
    just app-launch
    echo ""
    echo "=== Deploy Complete ==="

# Run flutter analyze on remote instance
remote-analyze:
    ssh {{REMOTE_HOST}} "cd {{PROJECT_DIR}} && flutter analyze"

# Run tests on remote instance
remote-test:
    ssh {{REMOTE_HOST}} "cd {{PROJECT_DIR}} && flutter test"

# Run full check on remote instance
remote-check:
    ssh {{REMOTE_HOST}} "cd {{PROJECT_DIR}} && flutter analyze && dart format --set-exit-if-changed . && flutter test"

# Start Waydroid on local machine from remote instance
remote-waydroid-start:
    ssh {{LOCAL_HOST}} "waydroid session start &" &
    @echo "Waydroid start command sent to {{LOCAL_HOST}}"
    @sleep 8
    @echo "Connecting ADB..."
    @just adb-connect-remote

# ─────────────────────────────────────────────────────────────
# DB - Optional Docker PostgreSQL
# ─────────────────────────────────────────────────────────────

# Start PostgreSQL database
db-up:
    docker compose up -d postgres

# Stop PostgreSQL database
db-down:
    docker compose down

# View database logs
db-logs:
    docker compose logs -f postgres

# Connect to database with psql
db-shell:
    docker compose exec postgres psql -U postgres -d template_db

# Reset database (destroys all data)
db-reset:
    docker compose down -v && docker compose up -d postgres

# ─────────────────────────────────────────────────────────────
# Dependencies & Cleanup
# ─────────────────────────────────────────────────────────────

# Get all dependencies
install:
    flutter pub get

# Clean and reinstall dependencies
install-clean:
    flutter clean && flutter pub get

# Run build_runner (code generation)
codegen:
    dart run build_runner build --delete-conflicting-outputs

# Watch build_runner (continuous code generation)
codegen-watch:
    dart run build_runner watch --delete-conflicting-outputs

# Show Flutter doctor
doctor:
    flutter doctor -v

# Show project info
info:
    flutter --version
    @echo ""
    flutter devices

# ─────────────────────────────────────────────────────────────
# Status & Troubleshooting
# ─────────────────────────────────────────────────────────────

# Check all service statuses
status:
    #!/usr/bin/env bash
    echo "=== Service Status ==="
    echo ""
    # Waydroid
    if waydroid status 2>/dev/null | grep -q "RUNNING"; then
        echo "  Waydroid:         Running"
    else
        echo "  Waydroid:         Not running"
    fi
    # ADB (local)
    DEVICE=$(adb devices 2>/dev/null | grep -oP '[\d.]+:[\d]+' | head -1)
    if [ -n "$DEVICE" ]; then
        echo "  ADB (local):      Connected ($DEVICE)"
    else
        echo "  ADB (local):      Not connected"
    fi
    # ADB (remote via Tailscale)
    if adb devices 2>/dev/null | grep -q "{{LOCAL_HOST}}:{{ADB_PORT}}"; then
        echo "  ADB (remote):     Connected ({{LOCAL_HOST}}:{{ADB_PORT}})"
    else
        echo "  ADB (remote):     Not connected"
    fi
    # Remote host
    if ssh -o ConnectTimeout=3 -o BatchMode=yes {{REMOTE_HOST}} "echo ok" &>/dev/null; then
        echo "  Remote host:      Reachable ({{REMOTE_HOST}})"
    else
        echo "  Remote host:      Unreachable ({{REMOTE_HOST}})"
    fi
    # Flutter
    if command -v flutter &>/dev/null; then
        FLUTTER_VER=$(flutter --version 2>/dev/null | head -1 | grep -oP 'Flutter \K[\d.]+')
        echo "  Flutter:          $FLUTTER_VER"
    else
        echo "  Flutter:          Not found"
    fi
    # Docker / PostgreSQL
    if docker compose ps 2>/dev/null | grep -q "postgres.*running"; then
        echo "  PostgreSQL:       Running"
    else
        echo "  PostgreSQL:       Not running"
    fi
    echo ""

# Kill processes on dev ports
kill-ports:
    #!/usr/bin/env bash
    echo "Killing all processes on development ports..."
    fuser -k 3000/tcp 2>/dev/null || true
    sleep 1
    echo "Port 3000: $(lsof -ti:3000 >/dev/null 2>&1 && echo 'IN USE' || echo 'free')"
    echo "Ready to restart services."
