# Flutter Template — Split Dev Workflow

Flutter project template optimized for a **split development workflow**: heavy compute runs on a GCP instance, visual testing on a local laptop with Waydroid.

## Architecture

```
GCP Instance (dev-workstation)          Local Laptop (fedora-e7470)
├── Claude Code sessions                ├── Waydroid (Android container)
├── flutter build apk (8-core)          ├── ADB exposed on :5555
├── flutter analyze / test              ├── Visual testing
├── mobile-mcp → Tailscale ADB ───────→ └── APK install + launch
└── flutter attach (hot reload) ───────→
```

## Prerequisites

- **Flutter SDK** 3.41+ on both machines
- **Tailscale** on both machines (same tailnet)
- **Waydroid** on local machine
- **just** command runner (`cargo install just` or package manager)
- **ADB** (Android platform-tools)

## Quick Start

### 1. Clone and install dependencies

```bash
git clone <repo-url>
cd flutter-template
cp .env.example .env  # Edit with your hostnames
just install
```

### 2. Setup local machine (run on fedora-e7470)

```bash
# One-time setup: start Waydroid + expose ADB over Tailscale
just waydroid-setup
# Or run the setup script directly:
./scripts/setup-adb-tailscale.sh
```

### 3. Connect from instance (run on dev-workstation)

```bash
just adb-connect-remote    # Connect to Waydroid via Tailscale
just status                # Verify everything is connected
```

### 4. Build and deploy

```bash
# Full pipeline (from instance)
just remote-deploy         # Sync → Build → Install → Launch

# Or step by step
just build-debug           # Build locally
just app-install           # Install on device
just app-launch            # Launch app

# Hot reload after initial install
just dev-attach            # Attach for hot reload over Tailscale
```

## Project Structure

```
lib/
├── main.dart              # App entry point (Riverpod + GoRouter)
├── core/
│   ├── constants.dart     # App-wide constants
│   └── env.dart           # Environment configuration
├── features/
│   └── home/
│       └── home_screen.dart
├── router/
│   └── app_router.dart    # GoRouter configuration
└── shared/
    ├── theme/
    │   └── app_theme.dart # Material 3 theme
    ├── widgets/           # Reusable widgets
    └── services/          # Shared services
```

## All Justfile Commands

Run `just` to see all available commands. Key groups:

### Development
| Command | Description |
|---------|-------------|
| `just dev` | Run app on connected device |
| `just dev-attach` | Attach for hot reload over Tailscale |
| `just dev-verbose` | Run with verbose logging |

### Building
| Command | Description |
|---------|-------------|
| `just build-debug` | Build debug APK |
| `just build-release` | Build release APK |
| `just build-split` | Build split APKs (per ABI) |
| `just build-aab` | Build Android App Bundle |

### Quality
| Command | Description |
|---------|-------------|
| `just check` | Run all checks (analyze + format + test) |
| `just lint` | Flutter analyze |
| `just format` | Format code |
| `just test` | Run all tests |
| `just fix` | Auto-fix lint + format |

### Device / Waydroid
| Command | Description |
|---------|-------------|
| `just waydroid-setup` | Start Waydroid + connect + expose ADB |
| `just waydroid-start` | Start Waydroid session |
| `just adb-connect` | Connect ADB to local Waydroid |
| `just adb-connect-remote` | Connect from instance via Tailscale |
| `just adb-expose` | Expose ADB on port 5555 |

### App Control
| Command | Description |
|---------|-------------|
| `just app-install` | Install debug APK |
| `just app-launch` | Launch app |
| `just app-restart` | Force stop + relaunch |
| `just app-screenshot` | Capture screenshot to /tmp/ |
| `just app-logs` | Stream Flutter logs |

### Remote (Instance → Local)
| Command | Description |
|---------|-------------|
| `just remote-deploy` | Full pipeline: sync → build → install → launch |
| `just remote-build` | Build APK on instance, download locally |
| `just remote-sync` | Rsync project to instance |
| `just remote-check` | Run checks on instance |
| `just remote-waydroid-start` | Start Waydroid on local from instance |

### Database
| Command | Description |
|---------|-------------|
| `just db-up` | Start PostgreSQL |
| `just db-down` | Stop PostgreSQL |
| `just db-shell` | Connect with psql |
| `just db-reset` | Reset database |

### Status
| Command | Description |
|---------|-------------|
| `just status` | Check all services |
| `just doctor` | Flutter doctor |
| `just info` | Flutter version + devices |

## ADB over Tailscale

The key mechanism enabling the split workflow:

1. **Local machine** runs Waydroid and exposes ADB: `adb tcpip 5555`
2. **Instance** connects via Tailscale hostname: `adb connect fedora-e7470:5555`
3. All ADB commands work transparently — install, launch, logcat, screencap
4. `flutter attach` works for hot reload without rebuilding

### Troubleshooting

| Problem | Solution |
|---------|----------|
| Waydroid not running | `just waydroid-start` (local) or `just remote-waydroid-start` (from instance) |
| ADB disconnected | `just adb-connect` (local) or `just adb-connect-remote` (instance) |
| Instance unreachable | Check Tailscale: `tailscale status`, or start instance from GCP console |
| Build fails on instance | SSH in: `ssh dev-workstation`, check `flutter doctor` |
| Hot reload not working | Re-attach: `just dev-attach` |

## mobile-mcp

The `.mcp.json` configures mobile-mcp to target Waydroid via `ANDROID_SERIAL=fedora-e7470:5555`. Claude Code on the instance can use this to take screenshots, interact with the app UI, and verify changes visually.
