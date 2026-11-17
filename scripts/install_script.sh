#!/bin/bash
# r3mac Learner Hub Install Script v1.4.0
set -euo pipefail

echo "⬡ r3mac Learner Hub - Initializing..."

ARCH=$(uname -m)
RAM_GB=$(($(sysctl -n hw.memsize) / 1024 / 1024 / 1024))
FREE_DISK_GB=$(df -g / | awk 'NR==2 {print $4}')
MACOS_VER=$(sw_vers -productVersion 2>/dev/null || echo "macOS")

echo "🚀 Applying r3macOS REVIVE Profile on $MACOS_VER ($ARCH, ${RAM_GB}GB RAM, ${FREE_DISK_GB}GB free)..."
defaults write com.apple.universalaccess reduceMotion -bool true
defaults write com.apple.universalaccess reduceTransparency -bool true

if [[ "$ARCH" == "arm64" ]]; then
    echo "🍏 Apple Silicon Detected. Deploying MLX Engine..."
    pip3 install --upgrade mlx-lm
else
    echo "🔹 Intel Detected. Deploying llama.cpp Engine..."
    brew install llama.cpp
fi

GRADE="FAIL"
if [[ $RAM_GB -ge 16 && $FREE_DISK_GB -ge 20 ]]; then
    GRADE="PASS"
elif [[ $RAM_GB -ge 8 && $FREE_DISK_GB -ge 10 ]]; then
    GRADE="LITE"
fi

echo "✅ r3macOS REVIVE Complete. Grade: $GRADE"
