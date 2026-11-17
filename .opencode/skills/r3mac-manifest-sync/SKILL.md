---
name: r3mac-manifest-sync
description: Keep r3mac_manifest.json, engine-go, app-swift, and ui/r3mac-all-in-one.html synchronized across tiers, grading thresholds, and Server AI offload states.
---

# r3mac Manifest & UI Sync Skill

When modifying tiers, grading thresholds, models, or dashboard views:
1. Update `scripts/r3mac_manifest.json` first.
2. Mirror any schema changes in `engine-go/main.go` (`Manifest` structs) and `app-swift/Sources/R3macLearnerHub/Models.swift`.
3. Ensure all 4 dashboard views remain intact:
   - **Home Dashboard**: Left Navigation + Resources sidebar, Active Apps (`Study`, `Write`, `Research`, `Revise`, `Create`), Locked Apps (`GIMP`, `Krita`, `AI Workflows`, `Zoho Books`, `Admin Panel`), right-hand Tier Selector (`Student` / `Personal` / `Business` / `Agency`), and live status bar.
   - **Check Your Mac**: 3-step progress bar, hardware cards (`RAM`, `Free Disk`, `macOS Version`), `Run Bench` button, `15 tokens/sec` / `PASS` Grade result card, and `Install` recommended model CTA.
   - **Lite Tier Mode**: Amber `Lite Tier` badge, `Server AI` tags on core tiles, amber `Your Mac is Lite — AI runs on Agency Server` banner with `Connect to Server`, and `Server 28 tokens/sec` telemetry.
   - **Business / Admin Mode**: Full 10-tile grid including `Zoho Books` and `Admin Panel`, `Health: Pass` pill, and `Update` / `Repair` buttons.
4. Run `cd engine-go && go test -v ./...` and `bash -n scripts/install_script.sh` before completing the task.
