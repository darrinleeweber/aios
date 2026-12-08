# R3mac Learner Hub

R3mac Learner Hub (AIOS) is a macOS-first learning workstation that combines a native SwiftUI application, a Go hardware-grading engine, an interactive HTML prototype, a macOS installer, and a TypeScript control-plane API.

The project assesses a Mac, recommends a local or server-backed AI model, manages learner tiers and app access, and provides tools for study, writing, research, revision, and content generation.

> **Project status:** The native app and Go engine are implemented, the HTML dashboard is an interactive prototype, and the control-plane API currently includes a Paystack webhook implementation with some persistence work left as TODOs.

## Features

- Detects macOS architecture, RAM, disk capacity, macOS version, and Mac model
- Assigns PASS, LITE, or FAIL hardware grades
- Maps Apple Silicon to MLX and Intel Macs to llama.cpp
- Supports local AI and offload to the `agency-r3mac.node` server
- Provides Student, Personal, Business, and Agency tiers
- Includes a SwiftUI macOS interface for dashboards and learning tools
- Calculates ZAR equipment values from the shared manifest
- Includes POPIA consent presentation for server-AI study, research, and content features
- Packages the Swift app and Go engine as a macOS `.dmg`
- Provides a Paystack HMAC-SHA512 webhook handler for South African ZAR subscriptions

## Architecture

```text
scripts/r3mac_manifest.json
        │
        ├── engine-go/                 Hardware detection and grading CLI
        │       └── JSON check report
        │
        ├── app-swift/                 Native SwiftUI macOS application
        │       ├── R3macLearnerHub     UI and stores
        │       └── R3macModels         Shared Codable data models
        │
        ├── ui/                        Interactive HTML/CSS/JavaScript prototype
        ├── services/control-plane-api/ Express + TypeScript Paystack API
        └── scripts/install_script.sh  macOS engine/model installer and repair
