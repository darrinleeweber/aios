package repair

import (
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestNewEngine(t *testing.T) {
	config := DefaultRepairConfig()
	if config.ProbeTimeout != 30*time.Second {
		t.Errorf("expected default probe timeout 30s, got %v", config.ProbeTimeout)
	}
	if config.DryRun {
		t.Errorf("expected default dry-run false, got true")
	}

	e := NewEngine(config)
	if e == nil {
		t.Fatal("expected non-nil engine")
	}
	if e.config.LogDir != config.LogDir {
		t.Errorf("expected log dir %q, got %q", config.LogDir, e.config.LogDir)
	}
}

func TestProposeOllamaNotRunning(t *testing.T) {
	e := NewEngine(DefaultRepairConfig())
	candidates := e.propose(OllamaNotRunning, nil)

	if len(candidates) != 2 {
		t.Errorf("expected 2 candidates, got %d", len(candidates))
	}
	if candidates[0] != "start_ollama_service" {
		t.Errorf("expected first candidate 'start_ollama_service', got %q", candidates[0])
	}
	if candidates[1] != "restart_ollama_daemon" {
		t.Errorf("expected second candidate 'restart_ollama_daemon', got %q", candidates[1])
	}
}

func TestProposeModelMissing(t *testing.T) {
	e := NewEngine(DefaultRepairConfig())
	candidates := e.propose(ModelMissing, nil)

	if len(candidates) != 2 {
		t.Errorf("expected 2 candidates, got %d", len(candidates))
	}
	if candidates[0] != "download_missing_model" {
		t.Errorf("expected 'download_missing_model', got %q", candidates[0])
	}
}

func TestProposeDiskFull(t *testing.T) {
	e := NewEngine(DefaultRepairConfig())
	candidates := e.propose(DiskFull, nil)

	if len(candidates) != 2 {
		t.Errorf("expected 2 candidates, got %d", len(candidates))
	}
	if candidates[0] != "clear_stale_downloads" {
		t.Errorf("expected 'clear_stale_downloads', got %q", candidates[0])
	}
}

func TestProposeAppMissingAndManifestOutdated(t *testing.T) {
	e := NewEngine(DefaultRepairConfig())

	appCandidates := e.propose(AppMissing, nil)
	if len(appCandidates) != 2 || appCandidates[0] != "reinstall_app" {
		t.Errorf("unexpected AppMissing candidates: %v", appCandidates)
	}

	manifestCandidates := e.propose(ManifestOutdated, nil)
	if len(manifestCandidates) != 2 || manifestCandidates[0] != "sync_manifest" {
		t.Errorf("unexpected ManifestOutdated candidates: %v", manifestCandidates)
	}
}

func TestProposeUnknown(t *testing.T) {
	e := NewEngine(DefaultRepairConfig())
	candidates := e.propose(UnknownSignature, nil)

	if len(candidates) != 2 {
		t.Errorf("expected 2 candidates for unknown signature, got %d", len(candidates))
	}
}

func TestProbeDryRun(t *testing.T) {
	config := DefaultRepairConfig()
	config.DryRun = true
	e := NewEngine(config)

	candidates := []string{"start_ollama_service", "clear_stale_downloads"}
	results := e.probe(candidates)

	if len(results) != 2 {
		t.Errorf("expected 2 results, got %d", len(results))
	}

	for _, r := range results {
		if !r.Succeeded {
			t.Errorf("expected candidate %q to succeed in dry-run mode, got exit code %d, stderr: %s", r.Candidate, r.ExitCode, r.Stderr)
		}
	}
}

func TestProbeUnknownCandidate(t *testing.T) {
	e := NewEngine(DefaultRepairConfig())
	results := e.probe([]string{"nonexistent_candidate"})

	if len(results) != 1 {
		t.Fatalf("expected 1 result, got %d", len(results))
	}
	if results[0].Succeeded {
		t.Error("expected unknown candidate to fail")
	}
	if results[0].ExitCode != -1 {
		t.Errorf("expected exit code -1 for unknown candidate, got %d", results[0].ExitCode)
	}
}

func TestComposeRecordVerified(t *testing.T) {
	config := DefaultRepairConfig()
	config.DryRun = true
	e := NewEngine(config)

	results := []ProbeResult{
		{
			Candidate:   "start_ollama_service",
			ExitCode:    0,
			Stdout:      "[dry-run] would execute: pgrep -x ollama",
			Succeeded:   true,
			DurationMs:  5,
			Timestamp:   time.Now(),
		},
	}

	record := e.compose(OllamaNotRunning, []string{"start_ollama_service"}, results, nil)

	if !record.Verified {
		t.Error("expected verified=true for successful probe")
	}
	if record.Resolution != "start_ollama_service" {
		t.Errorf("expected resolution 'start_ollama_service', got %q", record.Resolution)
	}
	if !record.Promoted {
		t.Error("expected promoted=true for verified resolution")
	}
}

func TestComposeRecordUnresolved(t *testing.T) {
	e := NewEngine(DefaultRepairConfig())

	results := []ProbeResult{
		{
			Candidate:   "failing_candidate",
			ExitCode:    1,
			Stdout:      "",
			Stderr:      "command not found",
			Succeeded:   false,
			DurationMs:  10,
			Timestamp:   time.Now(),
		},
	}

	record := e.compose(UnknownSignature, []string{"failing_candidate"}, results, nil)

	if record.Verified {
		t.Error("expected verified=false for failed probe")
	}
	if record.Resolution != "unresolved" {
		t.Errorf("expected resolution 'unresolved', got %q", record.Resolution)
	}
	if record.Promoted {
		t.Error("expected promoted=false for unresolved failure")
	}
}

func TestRunFullCycle(t *testing.T) {
	tmpDir := t.TempDir()
	config := DefaultRepairConfig()
	config.LogDir = tmpDir
	config.DryRun = true

	e := NewEngine(config)

	record, err := e.Run(OllamaNotRunning, map[string]string{
		"ram_gb":     "16",
		"disk_gb":    "500",
		"ollama_pid": "",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if record == nil {
		t.Fatal("expected non-nil record")
	}
	if !record.Verified {
		t.Error("expected verified=true for full cycle with dry-run")
	}
	if record.Resolution != "start_ollama_service" {
		t.Errorf("expected resolution 'start_ollama_service', got %q", record.Resolution)
	}

	// Verify record was persisted
	entries, err := os.ReadDir(tmpDir)
	if err != nil {
		t.Fatalf("failed to read log dir: %v", err)
	}
	if len(entries) == 0 {
		t.Error("expected at least one repair record file")
	}

	// Verify recipe was promoted
	recipePath := filepath.Join(tmpDir, "recipes", string(OllamaNotRunning)+".json")
	if _, err := os.Stat(recipePath); err != nil {
		t.Errorf("expected promoted recipe at %s: %v", recipePath, err)
	}
}

func TestVerifyHealth(t *testing.T) {
	// These commands exist on macOS/Linux, so health check should pass
	if err := VerifyHealth(); err != nil {
		t.Errorf("unexpected health check failure: %v", err)
	}
}
