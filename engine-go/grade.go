package engine

import (
	"fmt"
	"math"
)

// MachineSpec describes the hardware/OS state of a Mac to be graded.
type MachineSpec struct {
	ModelID       string  // base value key, e.g. "mbp_13_2015"
	OS            string  // "native_sequoia", "oclp_sequoia", "other"
	SSDHealthPct  int     // 0-100
	CosmeticWear  string  // "none", "minor", "major"
	BatteryCycles int
	NeedsRepair   bool
	Functional    bool
	RAMGB         int
	TokensSec     float64
	Arch          string  // "arm64" or "x86_64"
}

// GradeResult is the full outcome of grading a machine and resolving its engine.
type GradeResult struct {
	ManifestVersion string `json:"manifest_version"`
	MachineGrade    string `json:"machine_grade"`   // "A+" | "A" | "B" | "C"
	MachineLabel    string `json:"machine_label"`
	Multiplier      float64 `json:"multiplier"`
	ModelID         string `json:"model_id"`
	BaseValue       int    `json:"base_value"`
	AdjustedValue   int    `json:"adjusted_value"` // BaseValue * Multiplier, rounded
	EngineTier      string `json:"engine_tier"`      // "pass" | "lite" | "fail"
	EngineModel     string `json:"engine_model"`     // resolved local model (empty when fallback)
	FallbackEndpoint string `json:"fallback_endpoint"` // set when tier == fail
	TilesUnlocked   []string `json:"tiles_unlocked"`
}

// EvaluateMachineGrade returns the A+..C machine grade for the spec, ordered best to worst.
func EvaluateMachineGrade(spec MachineSpec, m *Manifest) (string, error) {
	g := m.GradingRules.MachineGrades

	// Needs hardware repair or not functional -> Project Grade (C).
	if spec.NeedsRepair || !spec.Functional {
		if _, ok := g["C"]; ok {
			return "C", nil
		}
	}
	// A+: Native Sequoia support, SSD Health >95%, No cosmetic wear.
	if spec.OS == "native_sequoia" && spec.SSDHealthPct > 95 && spec.CosmeticWear == "none" {
		if _, ok := g["A+"]; ok {
			return "A+", nil
		}
	}
	// A: Native or OCLP Sequoia, SSD Health >80%, Minor-or-better cosmetic wear.
	if (spec.OS == "native_sequoia" || spec.OS == "oclp_sequoia") &&
		spec.SSDHealthPct > 80 &&
		(spec.CosmeticWear == "none" || spec.CosmeticWear == "minor") {
		if _, ok := g["A"]; ok {
			return "A", nil
		}
	}
	// B: Functional (ensured above), Battery cycles >500 (Staingate/Minor dents acceptable).
	if spec.BatteryCycles > 500 {
		if _, ok := g["B"]; ok {
			return "B", nil
		}
	}
	// C: Project Grade — default for anything that does not qualify for A+/A/B.
	if _, ok := g["C"]; ok {
		return "C", nil
	}
	return "", fmt.Errorf("manifest defines no machine grades")
}

// EvaluateEngineTier returns the Pass/Lite/Fail engine tier for the spec.
func EvaluateEngineTier(spec MachineSpec, m *Manifest) (string, error) {
	pass, ok := m.Models["pass"]
	if !ok {
		return "", fmt.Errorf("pass model not defined in manifest")
	}
	lite, ok := m.Models["lite"]
	if !ok {
		return "", fmt.Errorf("lite model not defined in manifest")
	}

	if spec.RAMGB >= pass.MinRAMGB && spec.TokensSec >= float64(pass.MinTokensSec) {
		return "pass", nil
	}
	if spec.RAMGB >= lite.MinRAMGB && spec.TokensSec >= float64(lite.MinTokensSec) {
		return "lite", nil
	}
	return "fail", nil
}

// ResolveEngine resolves the local engine model for a tier/arch, or the fallback endpoint.
func ResolveEngine(tier, arch string, m *Manifest) (model string, endpoint string, isFallback bool, err error) {
	if tier == "fail" {
		fail, ok := m.Models["fail"]
		if !ok {
			return "", "", false, fmt.Errorf("fail model not defined in manifest")
		}
		return "", fail.Endpoint, true, nil
	}

	modelDef, ok := m.Models[tier]
	if !ok {
		return "", "", false, fmt.Errorf("tier %q not defined in manifest", tier)
	}
	engineModel, ok := modelDef.EngineMap[arch]
	if !ok {
		return "", "", false, fmt.Errorf("no engine mapping for arch %q in tier %q", arch, tier)
	}
	return engineModel, "", false, nil
}

// Evaluate runs the full grading + engine resolution pipeline for a machine spec.
func Evaluate(spec MachineSpec, m *Manifest) (*GradeResult, error) {
	machineGrade, err := EvaluateMachineGrade(spec, m)
	if err != nil {
		return nil, err
	}
	machineDef, ok := m.MachineGradeDef(machineGrade)
	if !ok {
		return nil, fmt.Errorf("machine grade %q not defined in manifest", machineGrade)
	}

	engineTier, err := EvaluateEngineTier(spec, m)
	if err != nil {
		return nil, err
	}
	engineModel, fallbackEndpoint, _, err := ResolveEngine(engineTier, spec.Arch, m)
	if err != nil {
		return nil, err
	}

	baseValue, _ := m.BaseValue(spec.ModelID)
	adjustedValue := int(math.Round(float64(baseValue) * machineDef.Multiplier))

	var tilesUnlocked []string
	// Derive unlocked tiles from the tier matching the engine tier when possible.
	if tier, ok := m.Tiers[engineTier]; ok {
		tilesUnlocked = tier.TilesUnlocked
	}

	return &GradeResult{
		ManifestVersion:   m.ManifestVersion,
		MachineGrade:      machineGrade,
		MachineLabel:      machineDef.Label,
		Multiplier:        machineDef.Multiplier,
		ModelID:           spec.ModelID,
		BaseValue:         baseValue,
		AdjustedValue:     adjustedValue,
		EngineTier:        engineTier,
		EngineModel:       engineModel,
		FallbackEndpoint:  fallbackEndpoint,
		TilesUnlocked:     tilesUnlocked,
	}, nil
}
