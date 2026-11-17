package engine

import (
	"encoding/json"
	"fmt"
	"os"
)

// Manifest is the top-level structure of scripts/r3mac_manifest.json (v3.1.0).
// It is the single source of truth for grading rules, model IDs, and tier unlocks.
type Manifest struct {
	ManifestVersion string            `json:"manifest_version"`
	LastUpdated     string            `json:"last_updated"`
	GradingRules    GradingRules      `json:"grading_rules"`
	Models          map[string]Model  `json:"models"`
	Tiers           map[string]Tier   `json:"tiers"`
}

// GradingRules holds machine grade definitions and per-model base values.
type GradingRules struct {
	MachineGrades map[string]MachineGrade `json:"machine_grades"`
	BaseValues    map[string]int          `json:"base_values"`
}

// MachineGrade describes a single A+..C machine grade.
type MachineGrade struct {
	Label      string  `json:"label"`
	Multiplier float64 `json:"multiplier"`
	Criteria   string  `json:"criteria"`
}

// Model describes an AI model/engine tier mapped in the manifest.
type Model struct {
	ID           string            `json:"id"`
	MinRAMGB     int               `json:"min_ram_gb"`
	MinTokensSec int               `json:"min_tokens_sec"`
	EngineMap    map[string]string `json:"engine_map"`
	Endpoint     string            `json:"endpoint"`
}

// Tier describes a software tier and its unlocked tiles.
type Tier struct {
	Label         string   `json:"label"`
	TilesUnlocked []string `json:"tiles_unlocked"`
	UpgradePath   string   `json:"upgrade_path"`
}

// LoadManifest reads and parses the manifest at the given path.
func LoadManifest(path string) (*Manifest, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, fmt.Errorf("read manifest: %w", err)
	}
	var m Manifest
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, fmt.Errorf("parse manifest: %w", err)
	}
	return &m, nil
}

// BaseValue returns the base value for the given model id, or zero if absent.
func (m *Manifest) BaseValue(modelID string) (int, bool) {
	v, ok := m.GradingRules.BaseValues[modelID]
	return v, ok
}

// MachineGradeDef returns the machine grade definition for a grade letter.
func (m *Manifest) MachineGradeDef(grade string) (MachineGrade, bool) {
	g, ok := m.GradingRules.MachineGrades[grade]
	return g, ok
}
