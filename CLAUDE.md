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

`.mcp.json` configures mobile-mcp with `ANDROID_SERIAL=fedora-e7470:5555`. This lets you interact with Waydroid on the local machine from the instance — take screenshots, tap elements, etc.

### Hot Reload Over Tailscale

After building and installing an APK, use `just dev-attach` to attach to the running app for hot reload over Tailscale. This avoids rebuilding the entire APK for UI changes.

## Justfile Commands

All development is done through the Justfile. Run `just` to see all commands.

### Most Used Commands

```bash
just dev              # Run app on connected device
just check            # Run all quality checks (analyze + format + test)
just build-release    # Build release APK
just remote-deploy    # Full pipeline: sync → build on instance → install → launch
just status           # Check all services
```

### Command Naming Conventions

| Prefix       | Purpose                                |
| ------------ | -------------------------------------- |
| `dev-*`      | Flutter run / hot reload / attach      |
| `build-*`    | APK/AAB builds (debug, release, split) |
| `test-*`     | Unit, widget, integration tests        |
| `lint*`      | Analyze, format check, autofix         |
| `check`      | Composite quality gate                 |
| `adb-*`      | Device connection (local + remote)     |
| `app-*`      | Install, launch, screenshot, logs      |
| `waydroid-*` | Start, stop, setup, show UI            |
| `remote-*`   | Build on instance, sync, deploy        |
| `db-*`       | Optional Docker PostgreSQL             |

## Key Files

- `lib/features/` — Feature modules (screens + controllers)
- `lib/shared/` — Shared widgets, services, theme
- `lib/core/` — Constants, environment config
- `lib/router/` — go_router configuration
- `lib/main.dart` — App entry point
- `Justfile` — All development commands
- `.mcp.json` — mobile-mcp config (targets Waydroid over Tailscale)
- `scripts/setup-adb-tailscale.sh` — Local machine ADB setup

## Important Notes

- Always run `just check` before committing
- Build on the instance (`just remote-build`), test on local Waydroid
- If Waydroid is not running: `just waydroid-start` (local) or `just remote-waydroid-start` (from instance)
- If instance is suspended: start it from GCP console or local gcloud CLI
- ADB drops are common over Tailscale — use `just adb-connect` or `just adb-connect-remote` to reconnect
- App package name is configured in Justfile as `APP_PKG` variable and in `.env`
