package engine

import (
	"os"
	"path/filepath"
	"testing"
)

func testManifestPath(t *testing.T) string {
	t.Helper()
	p := filepath.Join("..", "scripts", "r3mac_manifest.json")
	if _, err := os.Stat(p); err != nil {
		t.Skipf("manifest not found at %s: %v", p, err)
	}
	return p
}

func TestLoadManifest(t *testing.T) {
	m, err := LoadManifest(testManifestPath(t))
	if err != nil {
		t.Fatalf("LoadManifest() error = %v", err)
	}
	if m.ManifestVersion != "3.1.0" {
		t.Errorf("ManifestVersion = %q, want %q", m.ManifestVersion, "3.1.0")
	}
	if _, ok := m.Models["pass"]; !ok {
		t.Error("expected 'pass' model in manifest")
	}
	if _, ok := m.Models["lite"]; !ok {
		t.Error("expected 'lite' model in manifest")
	}
	if _, ok := m.Models["fail"]; !ok {
		t.Error("expected 'fail' model in manifest")
	}
	if _, ok := m.GradingRules.BaseValues["mbp_13_2015"]; !ok {
		t.Error("expected base value for mbp_13_2015")
	}
	if _, ok := m.Tiers["student"]; !ok {
		t.Error("expected 'student' tier in manifest")
	}
}

func TestLoadManifestMissingFile(t *testing.T) {
	if _, err := LoadManifest("does-not-exist.json"); err == nil {
		t.Error("expected error for missing manifest file")
	}
}

func TestManifestBaseValueAndGradeDef(t *testing.T) {
	m, err := LoadManifest(testManifestPath(t))
	if err != nil {
		t.Fatalf("LoadManifest() error = %v", err)
	}

	v, ok := m.BaseValue("mbp_13_2015")
	if !ok || v != 3500 {
		t.Errorf("BaseValue(mbp_13_2015) = %d, %v; want 3500, true", v, ok)
	}
	if _, ok := m.BaseValue("nope"); ok {
		t.Error("BaseValue(nope) should not be ok")
	}

	g, ok := m.MachineGradeDef("A+")
	if !ok || g.Label != "Pristine / AI-Ready" || g.Multiplier != 1.1 {
		t.Errorf("MachineGradeDef(A+) = %+v, %v", g, ok)
	}
	if _, ok := m.MachineGradeDef("Z"); ok {
		t.Error("MachineGradeDef(Z) should not be ok")
	}
}
