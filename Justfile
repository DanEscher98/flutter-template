# Flutter Template - Development Commands (Split Workflow: Instance + Waydroid)
# Usage: just <recipe>
# Help: just --list
#
# Heavy commands (dev, build, lint, test, etc.) run inside tmux sessions.
# Pass "kill" to stop a session: just build-debug kill
# Kill ALL dopmi sessions: just dopmi-kill

set dotenv-load
set shell := ["bash", "-uc"]

# App package name
APP_PKG := env_var_or_default("APP_PKG", "com.example.flutter_template")

# Remote/local host names (Tailscale hostnames)
REMOTE_HOST := env_var_or_default("REMOTE_HOST", "dev-workstation")
LOCAL_HOST  := env_var_or_default("LOCAL_HOST", "fedora-e7470")
ADB_PORT    := env_var_or_default("ADB_PORT", "5555")

# Project directory on remote host
PROJECT_DIR := env_var_or_default("PROJECT_DIR", justfile_directory())

# APK output paths
APK_DEBUG   := "build/app/outputs/flutter-apk/app-debug.apk"
APK_RELEASE := "build/app/outputs/flutter-apk/app-release.apk"

# === DEFAULT ===

# Show all available recipes
default:
    @just --list --unsorted

# === TMUX HELPER ===

# Internal: run a command in a detached tmux session
[private]
_tmux name cmd action="start":
    #!/usr/bin/env bash
    session="dopmi-{{name}}"
    if [ "{{action}}" = "kill" ]; then
        tmux kill-session -t "$session" 2>/dev/null \
            && echo "Killed $session" \
            || echo "No session $session found"
        exit 0
    fi
    if tmux has-session -t "$session" 2>/dev/null; then
        echo "Session $session is already running."
        echo "  Attach:  tmux attach -t $session"
        echo "  Kill:    just {{name}} kill"
    else
        tmux new-session -d -s "$session" "{{cmd}}"
        echo "Started $session (detached)"
        echo "  Attach:  tmux attach -t $session"
        echo "  Kill:    just {{name}} kill"
    fi

# Kill ALL dopmi-* tmux sessions
dopmi-kill:
    #!/usr/bin/env bash
    sessions=$(tmux list-sessions -F '#S' 2>/dev/null | grep '^dopmi-' || true)
    if [ -z "$sessions" ]; then
        echo "No dopmi sessions running."
    else
        for s in $sessions; do
            tmux kill-session -t "$s" && echo "Killed $s"
        done
    fi

# List all active dopmi-* tmux sessions
dopmi-list:
    #!/usr/bin/env bash
    sessions=$(tmux list-sessions -F '#S #{session_created_string}' 2>/dev/null | grep '^dopmi-' || true)
    if [ -z "$sessions" ]; then
        echo "No dopmi sessions running."
    else
        echo "$sessions"
    fi

# ─────────────────────────────────────────────────────────────
# Dev - Flutter Run / Hot Reload / Attach
# ─────────────────────────────────────────────────────────────

# Run app on connected device (debug)
dev action="start":
    @just _tmux dev "flutter run" {{action}}

# Run app with verbose logging
dev-verbose action="start":
    @just _tmux dev-verbose "flutter run --verbose" {{action}}

# Attach to running app for hot reload (local device)
dev-attach action="start":
    @just _tmux dev-attach "flutter attach --device-id {{LOCAL_HOST}}:{{ADB_PORT}}" {{action}}

# Attach to specific device by ID
dev-attach-device DEVICE_ID action="start":
    @just _tmux dev-attach "flutter attach --device-id {{DEVICE_ID}}" {{action}}

# Run with dart-define environment variables
dev-env action="start":
    @just _tmux dev-env "flutter run --dart-define=API_URL=${API_URL:-http://localhost:3000}" {{action}}

# ─────────────────────────────────────────────────────────────
# Build - APK/AAB Builds
# ─────────────────────────────────────────────────────────────

# Build debug APK
build-debug action="start":
    @just _tmux build-debug "flutter build apk --debug" {{action}}

# Build release APK
build-release action="start":
    @just _tmux build-release "flutter build apk --release" {{action}}

# Build release APK with split per ABI (smaller APKs)
build-split action="start":
    @just _tmux build-split "flutter build apk --release --split-per-abi" {{action}}

# Build Android App Bundle (for Play Store)
build-aab action="start":
    @just _tmux build-aab "flutter build appbundle --release" {{action}}

# Build with dart-define environment variables
build-env action="start":
    @just _tmux build-env "flutter build apk --release --dart-define=API_URL=${API_URL:-http://localhost:3000}" {{action}}

# Clean build artifacts and re-fetch deps
build-clean action="start":
    @just _tmux build-clean "flutter clean && flutter pub get" {{action}}

# ─────────────────────────────────────────────────────────────
# Test - Unit, Widget, Integration
# ─────────────────────────────────────────────────────────────

# Run all tests
test action="start":
    @just _tmux test "flutter test" {{action}}

# Run tests with coverage
test-coverage action="start":
    @just _tmux test-coverage "flutter test --coverage" {{action}}

# Run a specific test file
test-file FILE:
    flutter test {{FILE}}

# Run integration tests on device
test-integration action="start":
    @just _tmux test-integration "flutter test integration_test/" {{action}}

# ─────────────────────────────────────────────────────────────
# Lint - Analyze, Format
# ─────────────────────────────────────────────────────────────

# Run Flutter analyzer
lint action="start":
    @just _tmux lint "flutter analyze" {{action}}

# Check formatting (dry run)
format-check action="start":
    @just _tmux format-check "dart format --set-exit-if-changed ." {{action}}

# Format all Dart code
format:
    dart format .

# Auto-fix lint issues
lint-fix:
    dart fix --apply

# Watch lib/ for .dart changes and re-run analyzer
lint-watch action="start":
    #!/usr/bin/env bash
    cmd='echo "Watching lib/ for changes — Ctrl+C to stop"; while inotifywait -r -e close_write --include "\.dart$" lib/; do echo "--- $(date +%H:%M:%S) ---"; flutter analyze || true; done'
    just _tmux lint-watch "$cmd" {{action}}

# ─────────────────────────────────────────────────────────────
# Check - Composite Quality Gate
# ─────────────────────────────────────────────────────────────

# Run all quality checks (analyze + format + test)
check action="start":
    @just _tmux check "flutter analyze && dart format --set-exit-if-changed . && flutter test && echo '=== All checks passed ==='" {{action}}

# Quick check — analyze + format only
check-quick action="start":
    @just _tmux check-quick "flutter analyze && dart format --set-exit-if-changed . && echo '=== Quick checks passed ==='" {{action}}

# Fix all auto-fixable issues
fix: lint-fix format

# ─────────────────────────────────────────────────────────────
# Dependencies & Code Generation
# ─────────────────────────────────────────────────────────────

# Get all dependencies
install:
    flutter pub get

# Clean and reinstall dependencies
install-clean:
    flutter clean && flutter pub get

# Run build_runner (one-shot code generation)
codegen action="start":
    @just _tmux codegen "dart run build_runner build --delete-conflicting-outputs" {{action}}

# Watch build_runner (continuous code generation)
codegen-watch action="start":
    @just _tmux codegen-watch "dart run build_runner watch --delete-conflicting-outputs" {{action}}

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
remote-build action="start":
    #!/usr/bin/env bash
    cmd="echo 'Building APK on {{REMOTE_HOST}}...' && ssh {{REMOTE_HOST}} 'cd {{PROJECT_DIR}} && flutter build apk --debug' && echo 'Fetching APK...' && mkdir -p build/app/outputs/flutter-apk/ && scp {{REMOTE_HOST}}:{{PROJECT_DIR}}/{{APK_DEBUG}} {{APK_DEBUG}} && echo 'APK downloaded to {{APK_DEBUG}}'"
    just _tmux remote-build "$cmd" {{action}}

# Build release APK on remote instance
remote-build-release action="start":
    #!/usr/bin/env bash
    cmd="echo 'Building release APK on {{REMOTE_HOST}}...' && ssh {{REMOTE_HOST}} 'cd {{PROJECT_DIR}} && flutter build apk --release' && mkdir -p build/app/outputs/flutter-apk/ && scp {{REMOTE_HOST}}:{{PROJECT_DIR}}/{{APK_RELEASE}} {{APK_RELEASE}} && echo 'APK downloaded to {{APK_RELEASE}}'"
    just _tmux remote-build-release "$cmd" {{action}}

# Full pipeline: sync → build on instance → install → launch on local device
remote-deploy action="start":
    #!/usr/bin/env bash
    cmd="echo '=== Remote Deploy Pipeline ===' && just remote-sync && just remote-build && just app-install && just app-launch && echo '=== Deploy Complete ==='"
    just _tmux remote-deploy "$cmd" {{action}}

# Run flutter analyze on remote instance
remote-analyze action="start":
    @just _tmux remote-analyze "ssh {{REMOTE_HOST}} 'cd {{PROJECT_DIR}} && flutter analyze'" {{action}}

# Run tests on remote instance
remote-test action="start":
    @just _tmux remote-test "ssh {{REMOTE_HOST}} 'cd {{PROJECT_DIR}} && flutter test'" {{action}}

# Run full check on remote instance
remote-check action="start":
    @just _tmux remote-check "ssh {{REMOTE_HOST}} 'cd {{PROJECT_DIR}} && flutter analyze && dart format --set-exit-if-changed . && flutter test'" {{action}}

# Start Waydroid on local machine from remote instance
remote-waydroid-start:
    ssh {{LOCAL_HOST}} "waydroid session start &" &
    @echo "Waydroid start command sent to {{LOCAL_HOST}}"
    @sleep 8
    @echo "Connecting ADB..."
    @just adb-connect-remote

# ─────────────────────────────────────────────────────────────
# DB - Optional Docker PostgreSQL (Supabase local dev)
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
[confirm("This will reset the database. Continue?")]
db-reset:
    docker compose down -v && docker compose up -d postgres

# ─────────────────────────────────────────────────────────────
# Status & Troubleshooting
# ─────────────────────────────────────────────────────────────

# Show Flutter doctor
doctor:
    flutter doctor -v

# Show project and device info
info:
    flutter --version
    @echo ""
    flutter devices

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
    # Active tmux sessions
    SESSIONS=$(tmux list-sessions -F '#S' 2>/dev/null | grep '^dopmi-' || true)
    if [ -n "$SESSIONS" ]; then
        echo "  Tmux sessions:    $(echo "$SESSIONS" | tr '\n' ' ')"
    else
        echo "  Tmux sessions:    None"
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

# === ALIASES ===

alias d  := dev
alias b  := build-debug
alias br := build-release
alias l  := lint
alias t  := test
alias c  := check
alias cq := check-quick
