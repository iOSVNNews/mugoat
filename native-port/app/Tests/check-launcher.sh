#!/bin/sh
# Foundation-only regressions. No game files, UIKit or network required.
# Optional UIKit check on a Mac: generate the Preview/project.yml target only.
# Launch with --language vi|en, --preview-missing, --preview-error, --preview-busy,
# --preview-log or --preview-connected. No credentials, assets or servers required.
set -eu
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp Resources/Localizations.json "$tmp/"
swiftc -frontend -parse -swift-version 5 App/*.swift App/GameInstaller/*.swift Preview/PreviewApp.swift
swiftc -swift-version 5 App/LauncherState.swift App/Localization.swift App/GameSettings.swift \
    App/GameFiles.swift Tests/launcher_state.swift -o "$tmp/launcher-checks"
HOME="$tmp" XDG_CONFIG_HOME="$tmp" TMPDIR="$tmp" "$tmp/launcher-checks"
