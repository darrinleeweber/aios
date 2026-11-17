package engine

import (
	"testing"
)

func TestEvaluateMachineGrade(t *testing.T) {
	m, err := LoadManifest(testManifestPath(t))
	if err != nil {
		t.Fatalf("LoadManifest() error = %v", err)
	}

	tests := []struct {
		name    string
		spec    MachineSpec
		want    string
		wantErr bool
	}{
		{
			name: "A+ native sequoia high ssd no wear",
			spec: MachineSpec{OS: "native_sequoia", SSDHealthPct: 98, CosmeticWear: "none", Functional: true, BatteryCycles: 1000},
			want: "A+",
		},
		{
			name: "A+ boundary SSD 95 (not >95) falls to A",
			spec: MachineSpec{OS: "native_sequoia", SSDHealthPct: 95, CosmeticWear: "none", Functional: true, BatteryCycles: 1000},
			want: "A",
		},
		{
			name: "A native sequoia high ssd minor wear",
			spec: MachineSpec{OS: "native_sequoia", SSDHealthPct: 90, CosmeticWear: "minor", Functional: true, BatteryCycles: 1000},
			want: "A",
		},
		{
			name: "A oclp sequoia high ssd no wear",
			spec: MachineSpec{OS: "oclp_sequoia", SSDHealthPct: 90, CosmeticWear: "none", Functional: true, BatteryCycles: 1000},
			want: "A",
		},
		{
			name: "A boundary SSD 80 (not >80) falls to B",
			spec: MachineSpec{OS: "oclp_sequoia", SSDHealthPct: 80, CosmeticWear: "none", Functional: true, BatteryCycles: 600},
			want: "B",
		},
		{
			name: "B functional high battery cycles",
			spec: MachineSpec{OS: "other", SSDHealthPct: 50, CosmeticWear: "major", Functional: true, BatteryCycles: 600},
			want: "B",
		},
		{
			name: "B not functional with high cycles falls to C",
			spec: MachineSpec{OS: "other", SSDHealthPct: 50, CosmeticWear: "major", Functional: false, BatteryCycles: 900},
			want: "C",
		},
		{
			name: "C low battery cycles",
			spec: MachineSpec{OS: "other", SSDHealthPct: 50, CosmeticWear: "major", Functional: true, BatteryCycles: 100},
			want: "C",
		},
		{
			name: "C needs repair overrides pristine stats",
			spec: MachineSpec{OS: "native_sequoia", SSDHealthPct: 99, CosmeticWear: "none", Functional: true, BatteryCycles: 100, NeedsRepair: true},
			want: "C",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := EvaluateMachineGrade(tt.spec, m)
			if (err != nil) != tt.wantErr {
				t.Errorf("EvaluateMachineGrade() error = %v, wantErr %v", err, tt.wantErr)
				return
			}
			if err != nil {
				return
			}
			if got != tt.want {
				t.Errorf("EvaluateMachineGrade() = %q, want %q", got, tt.want)
			}
		})
	}
}

func TestEvaluateEngineTier(t *testing.T) {
	m, err := LoadManifest(testManifestPath(t))
	if err != nil {
		t.Fatalf("LoadManifest() error = %v", err)
	}

	tests := []struct {
		name string
		spec MachineSpec
		want string
	}{
		{"pass: 16gb 20 tok/s", MachineSpec{RAMGB: 16, TokensSec: 20}, "pass"},
		{"pass: exactly min 16gb 15 tok/s", MachineSpec{RAMGB: 16, TokensSec: 15}, "pass"},
		{"pass: 32gb 50 tok/s", MachineSpec{RAMGB: 32, TokensSec: 50}, "pass"},
		{"lite: 8gb 10 tok/s", MachineSpec{RAMGB: 8, TokensSec: 10}, "lite"},
		{"lite: exactly min 8gb 8 tok/s", MachineSpec{RAMGB: 8, TokensSec: 8}, "lite"},
		{"lite: 8gb 8 tok/s not pass (tokens <15)", MachineSpec{RAMGB: 16, TokensSec: 8}, "lite"},
		{"fail: 4gb 4 tok/s", MachineSpec{RAMGB: 4, TokensSec: 4}, "fail"},
		{"fail: low ram high tokens", MachineSpec{RAMGB: 4, TokensSec: 50}, "fail"},
		{"fail: high ram low tokens", MachineSpec{RAMGB: 64, TokensSec: 1}, "fail"},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := EvaluateEngineTier(tt.spec, m)
			if err != nil {
				t.Fatalf("EvaluateEngineTier() error = %v", err)
			}
			if got != tt.want {
				t.Errorf("EvaluateEngineTier() = %q, want %q", got, tt.want)
			}
		})
	}
}

func TestResolveEngine(t *testing.T) {
	m, err := LoadManifest(testManifestPath(t))
	if err != nil {
		t.Fatalf("LoadManifest() error = %v", err)
	}

	tests := []struct {
		name          string
		tier          string
		arch          string
		wantModel     string
		wantEndpoint  string
		wantFallback  bool
	}{
		{"pass arm64", "pass", "arm64", "mlx-community/Meta-Llama-3.1-8B-Instruct-4bit", "", false},
		{"pass x86_64", "pass", "x86_64", "Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf", "", false},
		{"lite arm64", "lite", "arm64", "mlx-community/Llama-3.2-3B-Instruct-4bit", "", false},
		{"lite x86_64", "lite", "x86_64", "Llama-3.2-3B-Instruct-Q4_K_M.gguf", "", false},
		{"fail fallback", "fail", "arm64", "", "http://192.168.1.101:11434", true},
		{"fail fallback x86_64", "fail", "x86_64", "", "http://192.168.1.101:11434", true},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			model, endpoint, fallback, err := ResolveEngine(tt.tier, tt.arch, m)
			if err != nil {
				t.Fatalf("ResolveEngine() error = %v", err)
			}
			if model != tt.wantModel {
				t.Errorf("ResolveEngine() model = %q, want %q", model, tt.wantModel)
			}
			if endpoint != tt.wantEndpoint {
				t.Errorf("ResolveEngine() endpoint = %q, want %q", endpoint, tt.wantEndpoint)
			}
			if fallback != tt.wantFallback {
				t.Errorf("ResolveEngine() fallback = %v, want %v", fallback, tt.wantFallback)
			}
		})
	}
}

func TestResolveEngineUnknown(t *testing.T) {
	m, _ := LoadManifest(testManifestPath(t))
	if _, _, _, err := ResolveEngine("nope", "arm64", m); err == nil {
		t.Error("expected error for unknown tier")
	}
	if _, _, _, err := ResolveEngine("pass", "riscv64", m); err == nil {
		t.Error("expected error for unknown arch")
	}
}

func TestEvaluateFullPipeline(t *testing.T) {
	m, err := LoadManifest(testManifestPath(t))
	if err != nil {
		t.Fatalf("LoadManifest() error = %v", err)
	}

	spec := MachineSpec{
		ModelID:        "mbp_13_2015",
		OS:             "native_sequoia",
		SSDHealthPct:   98,
		CosmeticWear:   "none",
		BatteryCycles:  200,
		Functional:     true,
		RAMGB:          32,
		TokensSec:      40,
		Arch:           "arm64",
	}
	result, err := Evaluate(spec, m)
	if err != nil {
		t.Fatalf("Evaluate() error = %v", err)
	}
	if result.MachineGrade != "A+" {
		t.Errorf("MachineGrade = %q, want %q", result.MachineGrade, "A+")
	}
	if result.Multiplier != 1.1 {
		t.Errorf("Multiplier = %v, want 1.1", result.Multiplier)
	}
	if result.BaseValue != 3500 {
		t.Errorf("BaseValue = %d, want 3500", result.BaseValue)
	}
	if result.AdjustedValue != 3850 {
		t.Errorf("AdjustedValue = %d, want 3850", result.AdjustedValue)
	}
	if result.EngineTier != "pass" {
		t.Errorf("EngineTier = %q, want %q", result.EngineTier, "pass")
	}
	if result.EngineModel != "mlx-community/Meta-Llama-3.1-8B-Instruct-4bit" {
		t.Errorf("EngineModel = %q, want mlx model", result.EngineModel)
	}
	if result.FallbackEndpoint != "" {
		t.Errorf("FallbackEndpoint = %q, want empty", result.FallbackEndpoint)
	}
}

func TestEvaluateFailFallsBackToAgency(t *testing.T) {
	m, err := LoadManifest(testManifestPath(t))
	if err != nil {
		t.Fatalf("LoadManifest() error = %v", err)
	}

	spec := MachineSpec{
		ModelID:        "mba_13_2017",
		OS:             "other",
		SSDHealthPct:   40,
		CosmeticWear:   "major",
		Functional:     false,
		BatteryCycles:  50,
		RAMGB:          4,
		TokensSec:      2,
		Arch:           "x86_64",
	}
	result, err := Evaluate(spec, m)
	if err != nil {
		t.Fatalf("Evaluate() error = %v", err)
	}
	if result.EngineTier != "fail" {
		t.Errorf("EngineTier = %q, want %q", result.EngineTier, "fail")
	}
	if result.FallbackEndpoint != "http://192.168.1.101:11434" {
		t.Errorf("FallbackEndpoint = %q, want agency_server_ai endpoint", result.FallbackEndpoint)
	}
	if result.EngineModel != "" {
		t.Errorf("EngineModel = %q, want empty for fallback", result.EngineModel)
	}
	if result.MachineGrade != "C" {
		t.Errorf("MachineGrade = %q, want %q", result.MachineGrade, "C")
	}
}
