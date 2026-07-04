#!/bin/bash
# RMX Studio Pro — one-command build & run.
# Usage: double-click won't work from Finder; open Terminal, cd into this
# folder, and run:  ./run.sh
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swift >/dev/null 2>&1; then
    echo "Swift is not installed."
    echo "Install the free Apple Command Line Tools first:"
    echo "    xcode-select --install"
    echo "then run ./run.sh again."
    exit 1
fi

echo "Building RMX Studio Pro (first build takes a minute)…"
swift build -c release

echo "Launching…"
exec ./.build/release/RMXStudioPro
