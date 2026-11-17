package engine

import (
	"encoding/json"
	"flag"
	"fmt"
	"os"
	"path/filepath"
)

// defaultManifestPath is relative to the engine-go directory, matching the repo layout.
const defaultManifestPath = "../scripts/r3mac_manifest.json"

// CLI runs the engine command line. args excludes the program name.
// It returns an exit code and writes JSON to stdout.
func CLI(args []string) int {
	var (
		manifestPath string
		modelID      string
		osName       string
		ssdHealth    int
		wear         string
		batteryCycles int
		needsRepair  bool
		functional   bool
		ramGB        int
		tokensSec    float64
		arch         string
	)

	fs := flag.NewFlagSet("engine", flag.ContinueOnError)
	fs.StringVar(&manifestPath, "manifest", defaultManifestPath, "path to r3mac_manifest.json")
	fs.StringVar(&modelID, "model", "", "machine model id (base value key), e.g. mbp_13_2015")
	fs.StringVar(&osName, "os", "native_sequoia", "OS support: native_sequoia, oclp_sequoia, other")
	fs.IntVar(&ssdHealth, "ssd", 100, "SSD health percent (0-100)")
	fs.StringVar(&wear, "wear", "none", "cosmetic wear: none, minor, major")
	fs.IntVar(&batteryCycles, "battery", 1000, "battery cycle count")
	fs.BoolVar(&needsRepair, "repair", false, "machine needs hardware repair")
	fs.BoolVar(&functional, "functional", true, "machine is functional")
	fs.IntVar(&ramGB, "ram", 16, "RAM in GB")
	fs.Float64Var(&tokensSec, "tokens", 20.0, "benchmark tokens/sec")
	fs.StringVar(&arch, "arch", "arm64", "CPU arch: arm64 or x86_64")

	if err := fs.Parse(args); err != nil {
		fmt.Fprintln(os.Stderr, err)
		return 2
	}

	// Resolve manifest path relative to the current working directory if not absolute.
	if !filepath.IsAbs(manifestPath) {
		cwd, err := os.Getwd()
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			return 1
		}
		manifestPath = filepath.Join(cwd, manifestPath)
	}

	m, err := LoadManifest(manifestPath)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		return 1
	}

	spec := MachineSpec{
		ModelID:       modelID,
		OS:            osName,
		SSDHealthPct:  ssdHealth,
		CosmeticWear:  wear,
		BatteryCycles: batteryCycles,
		NeedsRepair:   needsRepair,
		Functional:    functional,
		RAMGB:         ramGB,
		TokensSec:     tokensSec,
		Arch:          arch,
	}

	result, err := Evaluate(spec, m)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		return 1
	}

	enc := json.NewEncoder(os.Stdout)
	enc.SetIndent("", "  ")
	if err := enc.Encode(result); err != nil {
		fmt.Fprintln(os.Stderr, err)
		return 1
	}
	return 0
}
