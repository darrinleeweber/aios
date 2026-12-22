#!/usr/bin/env bash
set -e

# Verifies the SwiftUI release build succeeded.
# On this Intel Mac, Tauri universal build is not available;
# instead we confirm the release binary was produced.

MONOREPO_ROOT="${MONOREPO_ROOT:-$(pwd)}"
APP_NAME="R3macLearnerHub"
BIN_PATH="${MONOREPO_ROOT}/app-swift/.build/release/${APP_NAME}"

if [ -f "${BIN_PATH}" ] || [ -d "${BIN_PATH}" ]; then
  echo "✓ SwiftUI release build confirmed: ${BIN_PATH}"
  exit 0
else
  echo "✗ Release binary not found at ${BIN_PATH}"
  exit 1
fi
