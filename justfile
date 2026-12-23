# Helge Launcher: keyboard launcher for macOS.
set shell := ["bash", "-euo", "pipefail", "-c"]
set positional-arguments

[private]
default:
    @just --list --unsorted

# ── build ─────────────────────────────────────────────────────────────

# Debug build.
[group('build')]
build:
    swift build

# Development app in build/ (Developer ID signed when available, so Accessibility survives rebuilds).
[group('build')]
bundle:
    scripts/bundle.sh

# Install the development build to /Applications and restart it.
[group('build')]
install: bundle
    pkill -x HelgeLauncher || true
    ditto "build/Helge Launcher.app" "/Applications/Helge Launcher.app"
    open "/Applications/Helge Launcher.app"

# Quit and remove /Applications/Helge Launcher.app; config (~/.config/hl) and history stay.
[group('build')]
uninstall:
    pkill -x HelgeLauncher || true
    if brew list --cask helge-launcher >/dev/null 2>&1; then brew uninstall --cask helge-launcher; fi
    rm -rf "/Applications/Helge Launcher.app"

# Uninstall, then install a fresh development build.
[group('build')]
reinstall: uninstall install

# Regenerate the app icon and the menu-bar icon.
[group('build')]
icons:
    swift tools/icon.swift magnifier assets/AppIcon.png 1024
    swift tools/icon.swift template Resources/MenuBarIcon@2x.png 44
    swift tools/icon.swift template Resources/MenuBarIcon.png 22

# Redraw the README screenshots with demo data (see tools/capture.sh); check processes.png before committing.
[group('build')]
screenshots dest="docs/screenshots":
    tools/capture.sh "$1"

# ── test ──────────────────────────────────────────────────────────────

# Run the test suite.
[group('test')]
test:
    swift test

# Format Sources and Tests with .swift-format (one argument per line when a call wraps).
[group('test')]
fmt:
    swift format -i -r Sources Tests

# Check formatting without changing files.
[group('test')]
lint:
    swift format lint -r Sources Tests

# Ranked search without the UI, e.g. `just search tp` or `just search thumbs emoji`.
[group('test')]
search query mode="root":
    swift build -q && .build/debug/HelgeLauncher --mode "$2" --search "$1"

# Run a configured plugin, e.g. `just plugin Calc "2*21"`.
[group('test')]
plugin name query="":
    swift build -q && .build/debug/HelgeLauncher --plugin "$1" --search "$2"

# Evaluate a calculator query, e.g. `just calc "100 usd in nok"`.
[group('test')]
calc query:
    swift build -q && .build/debug/HelgeLauncher --calc "$1"

# Expand a snippet text, e.g. `just expand 'Today is {weekday}'`.
[group('test')]
expand text:
    swift build -q && .build/debug/HelgeLauncher --expand "$1"

# Ask the AI from the terminal.
[group('test')]
ask question:
    swift build -q && .build/debug/HelgeLauncher --ai "$1"

# Draw the launcher offscreen to a PNG, e.g. `just render /tmp/hl.png --search cap`.
[group('test')]
render out *args:
    swift build -q && .build/debug/HelgeLauncher --render "$@"

# ── release ───────────────────────────────────────────────────────────

# Check the Developer ID identity and notary profile.
[group('release')]
release-status:
    security find-identity -v -p codesigning | grep "Developer ID Application" || echo "no Developer ID Application identity"
    xcrun notarytool history --keychain-profile "${APPLE_NOTARY_PROFILE:-$(plutil -extract notaryProfile raw -o - ~/.config/terminal/release.json)}" --output-format json | head -c 200; echo

# Universal app, signed, without notarization (dist/).
[group('release')]
package:
    scripts/release.sh --no-notarize

# Universal app, signed, notarized and stapled (dist/).
[group('release')]
release:
    scripts/release.sh
