#!/bin/bash
# r3mac Learner Hub Install Script v1.3.0
set -euo pipefail

echo "⬡ r3mac Learner Hub - Initializing..."

ARCH=$(uname -m)
RAM_GB=$(($(sysctl -n hw.memsize) / 1024 / 1024 / 1024))

echo "🚀 Applying r3macOS REVIVE Profile..."
defaults write com.apple.universalaccess reduceMotion -bool true
defaults write com.apple.universalaccess reduceTransparency -bool true

if [[ "$ARCH" == "arm64" ]]; then
    echo "🍏 Apple Silicon Detected. Deploying MLX Engine..."
    pip3 install mlx-lm
else
    echo "🔹 Intel Detected. Deploying llama.cpp Engine..."
    brew install llama.cpp
fi

echo "✅ r3macOS REVIVE Complete. Grade: $([[ $RAM_GB -ge 16 ]] && echo "PASS" || echo "LITE")"
