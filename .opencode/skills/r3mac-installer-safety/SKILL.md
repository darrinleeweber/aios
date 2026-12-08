---
name: r3mac-installer-safety
description: Review installer inputs and download sources, enforce trusted source/checksum policy, and test repair/install behavior without changing a user's system during tests.
---

# r3mac Installer Safety Skill

Owns `scripts/install_script.sh` — the macOS REVIVE profile and engine installer.

## Trusted Source Policy

All downloads must come from official sources only:

| Tool | Official Source | Allowed URL Pattern |
|------|----------------|---------------------|
| mlx-lm | PyPI / GitHub (mlx-lm) | `https://pypi.org/project/mlx-lm/` |
| llama.cpp | Homebrew / GitHub | `https://github.com/ggerganov/llama.cpp` |
| MLX models | Hugging Face (mlx-community) | `https://huggingface.co/mlx-community/*` |
| llama.cpp models | Hugging Face | `https://huggingface.co/*` |

**Never** add unverified downloads, cracked installers, or third-party mirrors.

## Installer Behavior

### Repair Subcommand (`install_script.sh repair`)

- Clears stale downloads (`/tmp/r3mac_*`, `~/Library/Caches/r3mac`, `~/Library/Application Support/r3mac/.cache`)
- Removes partial model downloads (`.partial`, `.tmp`, `.download`)
- Touches repair flag at `~/Library/Application Support/r3mac/.repair_done`
- Outputs JSON status with arch, RAM, free disk

### Install Subcommand (default)

- Detects arch (arm64 → MLX, x86_64 → llama.cpp)
- Installs engine via `pip3 install mlx-lm` or `brew install llama.cpp`
- Downloads model via `curl -L --fail` from Hugging Face
- Outputs JSON with grade, download status, paths

## Testing Without System Changes

### 1. Syntax check (read-only)
```bash
bash -n scripts/install_script.sh
```

### 2. Repair subcommand (safe — only clears caches/temp files)
```bash
scripts/install_script.sh repair
```
This only touches `/tmp/r3mac_*`, `~/Library/Caches/r3mac`, `~/Library/Application Support/r3mac/.cache`, and partial downloads. It does not modify system settings or user data.

### 3. Install subcommand (use with caution — modifies system)
The default subcommand runs `defaults write`, `pip3 install`, and `brew install`. Test in a disposable VM or container first.

## Before Completing

- [ ] `bash -n scripts/install_script.sh` passes
- [ ] `scripts/install_script.sh repair` runs without error
- [ ] All download URLs are from official/trusted sources
- [ ] No unverified or cracked downloads referenced
- [ ] JSON output is valid and parseable by Swift
