# Flutter Template - Claude Code Instructions

## Project Overview

Flutter template with a **split dev workflow**: heavy compute (builds, lint, tests, Claude sessions) runs on a GCP instance (`dev-workstation`), while visual testing happens on the local laptop (`fedora-e7470`) via Waydroid. Communication is over Tailscale.

## Tech Stack

- **Framework**: Flutter 3.41+ (Android only)
- **Language**: Dart (strict analysis)
- **Routing**: go_router (declarative, in `lib/router/`)
- **State**: Riverpod (with code generation via riverpod_annotation)
- **Architecture**: Feature-first (`lib/features/<name>/`)
- **Testing**: flutter_test
- **Android Testing**: Waydroid on local machine, ADB over Tailscale

## Split Workflow Architecture

```
GCP Instance (dev-workstation)          Local (fedora-e7470)
├── Claude sessions (this)              ├── Waydroid (Android container)
├── flutter build apk                   ├── ADB exposed on :5555 via Tailscale
├── flutter analyze / test              ├── Human visual testing
└── mobile-mcp → ADB over Tailscale ──→ └── APK install + launch
```

### mobile-mcp Integration

`.mcp.json` configures mobile-mcp with `ANDROID_SERIAL=192.168.240.112:5555`. This lets you interact with Waydroid on the local machine from the instance — take screenshots, tap elements, etc.

### Hot Reload Over Tailscale

After building and installing an APK, use `just dev-attach` to attach to the running app for hot reload over Tailscale. This avoids rebuilding the entire APK for UI changes.

## Command Runner (Justfile) — MANDATORY

**You MUST use `just` for ALL heavy commands.** Never run `flutter`, `dart`, or `adb` commands directly in Bash — they will block or produce inconsistent results. The Justfile wraps heavy commands in tmux sessions so they run detached and don't hang the Claude session.

```bash
just                    # Show all available commands
just dev                # Run app on device (tmux: dopmi-dev)
just build-debug        # Build debug APK (tmux: dopmi-build-debug)
just build-release      # Build release APK (tmux: dopmi-build-release)
just lint               # Run analyzer (tmux: dopmi-lint)
just lint-watch         # Watch + re-analyze on save (tmux: dopmi-lint-watch)
just check              # analyze + format + test (tmux: dopmi-check)
just check-quick        # analyze + format only (tmux: dopmi-check-quick)
just test               # Run all tests (tmux: dopmi-test)
just codegen            # Run build_runner (tmux: dopmi-codegen)
just codegen-watch      # Watch build_runner (tmux: dopmi-codegen-watch)
just remote-deploy      # Full pipeline: sync → build → install → launch
```

### Tmux Session Management

```bash
just dopmi-list         # List all running sessions
just dopmi-kill         # Kill ALL dopmi-* sessions
just <cmd> kill         # Kill a specific session (e.g. just lint kill)
tmux attach -t dopmi-<name>   # Attach to read output
```

### Command Naming Conventions

| Prefix       | Purpose                                    |
| ------------ | ------------------------------------------ |
| `dev-*`      | Flutter run / hot reload / attach          |
| `build-*`    | APK/AAB builds (debug, release, split)     |
| `test-*`     | Unit, widget, integration tests            |
| `lint*`      | Analyze, format check, autofix, watch      |
| `check`      | Composite quality gate                     |
| `codegen*`   | build_runner code generation               |
| `adb-*`      | Device connection (local + remote)         |
| `app-*`      | Install, launch, screenshot, logs          |
| `waydroid-*` | Start, stop, setup, show UI                |
| `remote-*`   | Build on instance, sync, deploy            |
| `db-*`       | Optional Docker PostgreSQL                 |
| `dopmi-*`    | Tmux session management                    |

## Key Files

- `lib/features/` — Feature modules (screens + controllers)
- `lib/shared/` — Shared widgets, services, theme
- `lib/core/` — Constants, environment config
- `lib/router/` — go_router configuration
- `lib/main.dart` — App entry point
- `Justfile` — All development commands (source of truth)
- `.mcp.json` — mobile-mcp config (targets Waydroid over Tailscale)
- `scripts/setup-adb-tailscale.sh` — Local machine ADB setup

## Important Notes

- Always run `just check` before committing
- Build on the instance, test on local Waydroid — use `just remote-deploy` for the full pipeline
- If Waydroid is not running: `just waydroid-start` (local) or `just remote-waydroid-start` (from instance)
- If instance is suspended: start it from GCP console or local gcloud CLI
- ADB drops are common over Tailscale — use `just adb-connect` or `just adb-connect-remote` to reconnect
- App package name is configured in Justfile as `APP_PKG` variable and in `.env`
- After any Justfile change, verify with `just --list` to catch syntax errors
