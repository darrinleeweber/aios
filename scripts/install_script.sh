#!/bin/bash
# r3mac Learner Hub Install Script v1.5.1
# Supports model download (--model/--url) and system repair (repair subcommand)
set -euo pipefail

# Check for repair subcommand
if [[ "${1:-}" == "repair" ]]; then
    echo "🔧 r3mac Learner Hub - System Repair"
    echo "====================================="

    ARCH=$(uname -m)
    RAM_GB=$(($(sysctl -n hw.memsize) / 1024 / 1024 / 1024))
    FREE_DISK_GB=$(df -k / 2>/dev/null | awk 'NR==2 {print int($4/1024/1024)}')

    # Clear stale downloads and temp files
    echo "🧹 Clearing stale downloads..."
    rm -rf /tmp/r3mac_* 2>/dev/null || true
    rm -rf ~/Library/Caches/r3mac 2>/dev/null || true
    rm -rf ~/Library/Application\ Support/r3mac/.cache 2>/dev/null || true

    # Clear any partial model downloads
    MODEL_DIR="$HOME/Library/Application Support/r3mac/models"
    if [[ -d "$MODEL_DIR" ]]; then
        # Remove incomplete downloads (.partial, .tmp)
        find "$MODEL_DIR" -name "*.partial" -delete 2>/dev/null || true
        find "$MODEL_DIR" -name "*.tmp" -delete 2>/dev/null || true
        find "$MODEL_DIR" -name "*.download" -delete 2>/dev/null || true
        echo "   Cleaned partial downloads in $MODEL_DIR"
    fi

    # Reset repair flag
    REPAIR_FLAG="$HOME/Library/Application Support/r3mac/.repair_done"
    touch "$REPAIR_FLAG" 2>/dev/null || true

    echo "✅ Repair complete: stale downloads cleared, cache reset"
    echo ""
    cat <<JSON
{
  "repair_status": "completed",
  "arch": "$ARCH",
  "ram_gb": $RAM_GB,
  "free_disk_gb": $FREE_DISK_GB,
  "stale_downloads_cleared": true,
  "cache_reset": true
}
JSON
    exit 0
fi

echo "⬡ r3mac Learner Hub - Initializing..."

ARCH=$(uname -m)
RAM_GB=$(($(sysctl -n hw.memsize) / 1024 / 1024 / 1024))
# Portable free disk in GB (df -k gives KB, divide by 1024*1024)
FREE_DISK_GB=$(df -k / 2>/dev/null | awk 'NR==2 {print int($4/1024/1024)}')
MACOS_VER=$(sw_vers -productVersion 2>/dev/null || echo "macOS")

MODEL_ARTIFACT=""
MODEL_URL=""
TARGET_DIR="$HOME/Library/Application Support/r3mac/models"

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --model)
            MODEL_ARTIFACT="$2"
            shift 2
            ;;
        --url)
            MODEL_URL="$2"
            shift 2
            ;;
        --dir)
            TARGET_DIR="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            shift
            ;;
    esac
done

echo "🚀 Applying r3macOS REVIVE Profile on $MACOS_VER ($ARCH, ${RAM_GB}GB RAM, ${FREE_DISK_GB}GB free)..."
defaults write com.apple.universalaccess reduceMotion -bool true
defaults write com.apple.universalaccess reduceTransparency -bool true

# Determine engine based on architecture
if [[ "$ARCH" == "arm64" ]]; then
    ENGINE="mlx"
    echo "🍏 Apple Silicon Detected. Deploying MLX Engine..."
    if ! command -v mlx-lm &> /dev/null; then
        echo "📦 Installing mlx-lm..."
        pip3 install --upgrade mlx-lm 2>&1 | tail -5
    fi
else
    ENGINE="llama.cpp"
    echo "🔹 Intel Detected. Deploying llama.cpp Engine..."
    if ! command -v llama-server &> /dev/null && ! command -v llama.cpp &> /dev/null; then
        echo "📦 Installing llama.cpp..."
        brew install llama.cpp 2>&1 | tail -5
    fi
fi

# Download model if specified
DOWNLOAD_STATUS="skipped"
DOWNLOAD_PATH=""
if [[ -n "$MODEL_ARTIFACT" ]]; then
    mkdir -p "$TARGET_DIR"
    echo "📥 Downloading model: $MODEL_ARTIFACT"

    if [[ "$ENGINE" == "mlx" ]]; then
        DOWNLOAD_PATH="$TARGET_DIR/$MODEL_ARTIFACT"
        if [[ -z "$MODEL_URL" ]]; then
            MODEL_URL="https://huggingface.co/$MODEL_ARTIFACT/resolve/main/model.safetensors"
        fi
        echo "   Engine: MLX (Apple Silicon)"
        echo "   URL: $MODEL_URL"
        if curl -L --fail -o "$DOWNLOAD_PATH" "$MODEL_URL" 2>&1; then
            DOWNLOAD_STATUS="completed"
            echo "   ✅ Model downloaded to $DOWNLOAD_PATH"
        else
            DOWNLOAD_STATUS="failed"
            echo "   ❌ Model download failed"
        fi
    else
        DOWNLOAD_PATH="$TARGET_DIR/$MODEL_ARTIFACT"
        if [[ -z "$MODEL_URL" ]]; then
            MODEL_URL="https://huggingface.co/$MODEL_ARTIFACT/resolve/main/$MODEL_ARTIFACT"
        fi
        echo "   Engine: llama.cpp (Intel)"
        echo "   URL: $MODEL_URL"
        if curl -L --fail -o "$DOWNLOAD_PATH" "$MODEL_URL" 2>&1; then
            DOWNLOAD_STATUS="completed"
            echo "   ✅ Model downloaded to $DOWNLOAD_PATH"
        else
            DOWNLOAD_STATUS="failed"
            echo "   ❌ Model download failed"
        fi
    fi
else
    echo "ℹ️  No model specified for download"
fi

# Determine grade
GRADE="FAIL"
if [[ $RAM_GB -ge 16 && $FREE_DISK_GB -ge 20 ]]; then
    GRADE="PASS"
elif [[ $RAM_GB -ge 8 && $FREE_DISK_GB -ge 10 ]]; then
    GRADE="LITE"
fi

# Output JSON status for Swift to parse
cat <<EOF
{
  "grade": "$GRADE",
  "arch": "$ARCH",
  "engine": "$ENGINE",
  "ram_gb": $RAM_GB,
  "free_disk_gb": $FREE_DISK_GB,
  "macos_version": "$MACOS_VER",
  "model_artifact": "$MODEL_ARTIFACT",
  "download_status": "$DOWNLOAD_STATUS",
  "download_path": "$DOWNLOAD_PATH",
  "installed": $([ "$DOWNLOAD_STATUS" = "completed" ] && echo "true" || echo "false")
}
EOF

echo "✅ r3macOS REVIVE Complete. Grade: $GRADE"