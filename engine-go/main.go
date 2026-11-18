package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"net/http"
	"os"
	"os/exec"
	"runtime"
	"strconv"
	"strings"
)

type Manifest struct {
	ManifestVersion string `json:"manifest_version"`
	LastUpdated     string `json:"last_updated"`
	WhatsappContact string `json:"whatsapp_contact"`
	AgencyNode      struct {
		Hostname        string `json:"hostname"`
		Endpoint        string `json:"endpoint"`
		ServerTokensSec int    `json:"server_tokens_sec"`
	} `json:"agency_node"`
	GradingRules struct {
		MachineGrades map[string]MachineGrade `json:"machine_grades"`
		BaseValuesZAR map[string]int          `json:"base_values_zar"`
	} `json:"grading_rules"`
	Models map[string]ModelSpec `json:"models"`
	Apps   []AppSpec            `json:"apps"`
	Tiers  map[string]TierSpec  `json:"tiers"`
}

type MachineGrade struct {
	Label      string  `json:"label"`
	Multiplier float64 `json:"multiplier"`
	Criteria   string  `json:"criteria"`
}

type ModelSpec struct {
	ID              string            `json:"id"`
	DisplaySize     string            `json:"display_size"`
	Quant           string            `json:"quant"`
	MinRAMGB        int               `json:"min_ram_gb"`
	MinFreeDiskGB   int               `json:"min_free_disk_gb"`
	MinTokensSec    int               `json:"min_tokens_sec"`
	RecommendedTier string            `json:"recommended_tier"`
	OffloadNode     string            `json:"offload_node"`
	Endpoint        string            `json:"endpoint"`
	EngineMap       map[string]string `json:"engine_map"`
}

type AppSpec struct {
	ID               string `json:"id"`
	Name             string `json:"name"`
	Subtitle         string `json:"subtitle"`
	BusinessSubtitle string `json:"business_subtitle"`
	Icon             string `json:"icon"`
	MinTier          string `json:"min_tier"`
}

type TierSpec struct {
	Label         string   `json:"label"`
	Badge         string   `json:"badge"`
	PriceLabel    string   `json:"price_label"`
	Recommended   bool     `json:"recommended"`
	Description   string   `json:"description"`
	TilesUnlocked []string `json:"tiles_unlocked"`
	UpgradePath   string   `json:"upgrade_path"`
}

type SystemMetrics struct {
	Arch         string `json:"arch"`
	RAMGB        int    `json:"ram_gb"`
	FreeDiskGB   int    `json:"free_disk_gb"`
	TotalDiskGB  int    `json:"total_disk_gb"`
	MacOSVersion string `json:"macos_version"`
	TokensSec    int    `json:"tokens_sec"`
	ModelId      string `json:"model_id"`
}

type CheckReport struct {
	Grade            string `json:"grade"` // PASS, LITE, FAIL
	TokensSec        int    `json:"tokens_sec"`
	RecommendedTier  string `json:"recommended_tier"`
	RecommendedModel string `json:"recommended_model"`
	ModelSize        string `json:"model_size"`
	Quant            string `json:"quant"`
	EngineArtifact   string `json:"engine_artifact"`
	UseServerAI      bool   `json:"use_server_ai"`
	ServerNode       string `json:"server_node"`
	ServerEndpoint   string `json:"server_endpoint"`
	ServerTokensSec  int    `json:"server_tokens_sec"`
	BaseValue        int    `json:"base_value_zar"`
	Multiplier       float64 `json:"multiplier"`
	AdjustedValue    int    `json:"adjusted_value_zar"`
	ModelId          string `json:"model_id"`
	MachineGrade     string `json:"machine_grade"` // A+, A, B, C
	System           SystemMetrics `json:"system"`
}

func LoadManifest(path string) (*Manifest, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	var m Manifest
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, err
	}
	return &m, nil
}

func DetectSystem() SystemMetrics {
	arch := runtime.GOARCH
	if arch == "amd64" {
		arch = "x86_64"
	}
	ramGB := 16
	if out, err := exec.Command("sysctl", "-n", "hw.memsize").Output(); err == nil {
		if bytes, err := strconv.ParseInt(strings.TrimSpace(string(out)), 10, 64); err == nil && bytes > 0 {
			ramGB = int(bytes / 1024 / 1024 / 1024)
		}
	}
	macVer := "macOS 14.5 Sonoma"
	if out, err := exec.Command("sw_vers", "-productVersion").Output(); err == nil {
		v := strings.TrimSpace(string(out))
		if v != "" {
			macVer = "macOS " + v
		}
	}
	tokens := 15
	if ramGB < 16 {
		tokens = 9
	}
	if ramGB < 8 {
		tokens = 4
	}
	return SystemMetrics{
		Arch:         arch,
		RAMGB:        ramGB,
		FreeDiskGB:   120,
		TotalDiskGB:  512,
		MacOSVersion: macVer,
		TokensSec:    tokens,
		ModelId:      "mbp_13_2015",
	}
}

func EvaluateSystem(m *Manifest, sys SystemMetrics) CheckReport {
	passSpec := m.Models["pass"]
	liteSpec := m.Models["lite"]
	failSpec := m.Models["fail"]

	grade := "FAIL"
	spec := failSpec
	useServer := true

	if sys.RAMGB >= passSpec.MinRAMGB && sys.FreeDiskGB >= passSpec.MinFreeDiskGB && sys.TokensSec >= passSpec.MinTokensSec {
		grade = "PASS"
		spec = passSpec
		useServer = false
	} else if sys.RAMGB >= liteSpec.MinRAMGB && sys.FreeDiskGB >= liteSpec.MinFreeDiskGB && sys.TokensSec >= liteSpec.MinTokensSec {
		grade = "LITE"
		spec = liteSpec
		useServer = true
	}

	artifact := spec.EngineMap[sys.Arch]
	if artifact == "" {
		artifact = spec.ID
	}

	recTier := spec.RecommendedTier
	if recTier == "" {
		recTier = "student"
	}

	machineGrade := gradeToMachineGrade(grade)

	zarBase, zarErr := EstimateValueZAR(m, sys.ModelId, machineGrade)
	if zarErr != nil {
		zarBase = 0
	}

	return CheckReport{
		Grade:            grade,
		TokensSec:        sys.TokensSec,
		RecommendedTier:  recTier,
		RecommendedModel: spec.ID,
		ModelSize:        spec.DisplaySize,
		Quant:            spec.Quant,
		EngineArtifact:   artifact,
		UseServerAI:      useServer,
		ServerNode:       m.AgencyNode.Hostname,
		ServerEndpoint:   m.AgencyNode.Endpoint,
		ServerTokensSec:  m.AgencyNode.ServerTokensSec,
		BaseValue:        zarBase,
		Multiplier:       float64(zarBase) / float64(baseValueFromModel(m, sys.ModelId)),
		AdjustedValue:    zarBase,
		ModelId:          sys.ModelId,
		MachineGrade:     machineGrade,
		System:           sys,
	}
}

func baseValueFromModel(m *Manifest, modelKey string) int {
	base, ok := m.GradingRules.BaseValuesZAR[modelKey]
	if !ok {
		return 10000 // fallback default
	}
	return base
}

func gradeToMachineGrade(grade string) string {
	switch grade {
	case "PASS":
		return "A+"
	case "LITE":
		return "B"
	case "FAIL":
		return "C"
	default:
		return "A+"
	}
}

func EstimateValueZAR(m *Manifest, modelKey string, machineGrade string) (int, error) {
	base, ok := m.GradingRules.BaseValuesZAR[modelKey]
	if !ok {
		return 0, fmt.Errorf("unknown model key: %s", modelKey)
	}
	mg, ok := m.GradingRules.MachineGrades[machineGrade]
	if !ok {
		return 0, fmt.Errorf("unknown machine grade: %s", machineGrade)
	}
	return int(float64(base) * mg.Multiplier), nil
}

func main() {
	if len(os.Args) < 2 {
		fmt.Println("Usage: r3mac-engine <check|grade-value> [flags]")
		os.Exit(1)
	}

	switch os.Args[1] {
	case "check":
		fs := flag.NewFlagSet("check", flag.ExitOnError)
		manifestPath := fs.String("manifest", "../scripts/r3mac_manifest.json", "path to manifest")
		ramOverride := fs.Int("ram", 0, "override RAM in GB")
		diskOverride := fs.Int("disk", 0, "override free disk in GB")
		tokOverride := fs.Int("tokens", 0, "override tokens/sec")
		_ = fs.Parse(os.Args[2:])

		m, err := LoadManifest(*manifestPath)
		if err != nil {
			fmt.Fprintf(os.Stderr, "error loading manifest: %v\n", err)
			os.Exit(1)
		}
		sys := DetectSystem()
		if *ramOverride > 0 {
			sys.RAMGB = *ramOverride
		}
		if *diskOverride > 0 {
			sys.FreeDiskGB = *diskOverride
		}
		if *tokOverride > 0 {
			sys.TokensSec = *tokOverride
		}
		rep := EvaluateSystem(m, sys)
		enc := json.NewEncoder(os.Stdout)
		enc.SetIndent("", "  ")
		_ = enc.Encode(rep)

	case "grade-value":
		fs := flag.NewFlagSet("grade-value", flag.ExitOnError)
		manifestPath := fs.String("manifest", "../scripts/r3mac_manifest.json", "path to manifest")
		modelKey := fs.String("model", "imac_27_2015", "Mac model key")
		grade := fs.String("grade", "A", "Machine grade (A+, A, B, C)")
		_ = fs.Parse(os.Args[2:])

		m, err := LoadManifest(*manifestPath)
		if err != nil {
			fmt.Fprintf(os.Stderr, "error loading manifest: %v\n", err)
			os.Exit(1)
		}
		val, err := EstimateValueZAR(m, *modelKey, *grade)
		if err != nil {
			fmt.Fprintf(os.Stderr, "error: %v\n", err)
			os.Exit(1)
		}
		fmt.Printf(`{"model":"%s","grade":"%s","estimated_zar":%d}`+"\n", *modelKey, *grade, val)

	case "server":
		fs := flag.NewFlagSet("server", flag.ExitOnError)
		manifestPath := fs.String("manifest", "../scripts/r3mac_manifest.json", "path to manifest")
		port := fs.Int("port", 11434, "HTTP server port")
		host := fs.String("host", "127.0.0.1", "HTTP server host")
		_ = fs.Parse(os.Args[2:])

		m, err := LoadManifest(*manifestPath)
		if err != nil {
			fmt.Fprintf(os.Stderr, "error loading manifest: %v\n", err)
			os.Exit(1)
		}

		http.HandleFunc("/check", func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.Header().Set("Access-Control-Allow-Origin", "*")
			sys := DetectSystem()
			rep := EvaluateSystem(m, sys)
			enc := json.NewEncoder(w)
			enc.SetIndent("", "  ")
			_ = enc.Encode(rep)
		})

		http.HandleFunc("/grade-value", func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.Header().Set("Access-Control-Allow-Origin", "*")
			modelKey := r.URL.Query().Get("model")
			if modelKey == "" {
				modelKey = "imac_27_2015"
			}
			grade := r.URL.Query().Get("grade")
			if grade == "" {
				grade = "A"
			}
			val, err := EstimateValueZAR(m, modelKey, grade)
			if err != nil {
				http.Error(w, err.Error(), http.StatusBadRequest)
				return
			}
			fmt.Fprintf(w, `{"model":"%s","grade":"%s","estimated_zar":%d}`, modelKey, grade, val)
		})

		addr := *host + ":" + strconv.Itoa(*port)
		fmt.Printf("r3mac-engine server listening on http://%s\n", addr)
		if err := http.ListenAndServe(addr, nil); err != nil {
			fmt.Fprintf(os.Stderr, "error starting server: %v\n", err)
			os.Exit(1)
		}

	default:
		fmt.Fprintf(os.Stderr, "unknown subcommand: %s\n", os.Args[1])
		os.Exit(1)
	}
}
