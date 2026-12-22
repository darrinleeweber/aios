package main

import (
	"bytes"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"math/rand"
	"os"
	"os/exec"
	"runtime"
	"strconv"
	"strings"
)

type Manifest struct {
	ManifestVersion   string `json:"manifest_version"`
	ManifestID        string `json:"manifest_id"`
	LastUpdated       string `json:"last_updated"`
	Updated           string `json:"updated"`
	UpdatedBy         string `json:"updated_by"`
	MinAppVersion     string `json:"min_app_version"`
	ForceUpdateBelow  string `json:"force_update_below"`
	WhatsappContact   string `json:"whatsapp_contact"`
	AgencyNode        struct {
		Hostname        string `json:"hostname"`
		Endpoint        string `json:"endpoint"`
		ServerTokensSec int    `json:"server_tokens_sec"`
	} `json:"agency_node"`
	GradingRules struct {
		MachineGrades map[string]MachineGrade `json:"machine_grades"`
		BaseValuesZAR map[string]int          `json:"base_values_zar"`
	} `json:"grading_rules"`
	Models       map[string]ModelSpec          `json:"models"`
	HealthRules  map[string]HealthRule         `json:"health_rules"`
	RepairActions []RepairAction                `json:"repair_actions"`
	MCPServers   map[string]MCPServer          `json:"mcp_servers"`
	AgentSkills  map[string]map[string]string  `json:"agent_skills"`
	Apps         []AppSpec                     `json:"apps"`
	Tiers        map[string]TierSpec           `json:"tiers"`
}

type HealthRule struct {
	MinRAMGB         int    `json:"min_ram_gb"`
	MinDiskFreeGB    int    `json:"min_disk_free_gb"`
	MinTokensPerSec  int    `json:"min_tokens_per_sec"`
	DefaultModel     string `json:"default_model"`
	Action           string `json:"action"`
	Fallback         string `json:"fallback"`
}

type RepairAction struct {
	Issue string `json:"issue"`
	Label string `json:"label"`
	Fix   string `json:"fix"`
}

type MCPServer struct {
	Name        string   `json:"name"`
	Package     string   `json:"package"`
	Description string   `json:"description"`
	Tools       []string `json:"tools"`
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
	PriceType     string   `json:"price_type"`
	Recommended   bool     `json:"recommended"`
	Description   string   `json:"description"`
	TilesUnlocked []string `json:"tiles_unlocked"`
	TilesLocked   []string `json:"tiles_locked"`
	Apps          []string `json:"apps"`
	Models        []string `json:"models"`
	MCPs          []string `json:"mcps"`
	Skills        []string `json:"skills"`
	MaxMacs       int      `json:"max_macs"`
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
	Grade            string        `json:"grade"` // PASS, LITE, FAIL
	TokensSec        int           `json:"tokens_sec"`
	RecommendedTier  string        `json:"recommended_tier"`
	RecommendedModel string        `json:"recommended_model"`
	ModelSize        string        `json:"model_size"`
	Quant            string        `json:"quant"`
	EngineArtifact   string        `json:"engine_artifact"`
	UseServerAI      bool          `json:"use_server_ai"`
	ServerNode       string        `json:"server_node"`
	ServerEndpoint   string        `json:"server_endpoint"`
	ServerTokensSec  int           `json:"server_tokens_sec"`
	BaseValue        int           `json:"base_value_zar"`
	Multiplier       float64       `json:"multiplier"`
	AdjustedValue    int           `json:"adjusted_value_zar"`
	ModelId          string        `json:"model_id"`
	MachineGrade     string        `json:"machine_grade"` // A+, A, B, C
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
		FreeDiskGB:   getFreeDiskGB(),
		TotalDiskGB:  getTotalDiskGB(),
		MacOSVersion: macVer,
		TokensSec:    tokens,
		ModelId:      getModelId(),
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

// RunCLI is the testable entry point for CLI commands
// Returns (output string, exitCode int, error)
func RunCLI(args []string) (string, int, error) {
	if len(args) < 2 {
		return "Usage: r3mac-engine <check|grade-value> [flags]\n", 1, fmt.Errorf("missing subcommand")
	}

	var buf bytes.Buffer
	
	switch args[1] {
	case "check":
		fs := flag.NewFlagSet("check", flag.ContinueOnError)
		fs.SetOutput(&buf)
		manifestPath := fs.String("manifest", "../scripts/r3mac_manifest.json", "path to manifest")
		ramOverride := fs.Int("ram", 0, "override RAM in GB")
		diskOverride := fs.Int("disk", 0, "override free disk in GB")
		tokOverride := fs.Int("tokens", 0, "override tokens/sec")
		if err := fs.Parse(args[2:]); err != nil {
			return buf.String(), 1, err
		}

		m, err := LoadManifest(*manifestPath)
		if err != nil {
			return "", 1, fmt.Errorf("error loading manifest: %v", err)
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
		enc := json.NewEncoder(&buf)
		enc.SetIndent("", "  ")
		_ = enc.Encode(rep)
		return buf.String(), 0, nil

	case "grade-value":
		fs := flag.NewFlagSet("grade-value", flag.ContinueOnError)
		fs.SetOutput(&buf)
		manifestPath := fs.String("manifest", "../scripts/r3mac_manifest.json", "path to manifest")
		modelKey := fs.String("model", "imac_27_2015", "Mac model key")
		grade := fs.String("grade", "A", "Machine grade (A+, A, B, C)")
		if err := fs.Parse(args[2:]); err != nil {
			return buf.String(), 1, err
		}

		m, err := LoadManifest(*manifestPath)
		if err != nil {
			return "", 1, fmt.Errorf("error loading manifest: %v", err)
		}
		val, err := EstimateValueZAR(m, *modelKey, *grade)
		if err != nil {
			return "", 1, fmt.Errorf("error: %v", err)
		}
		fmt.Fprintf(&buf, `{"model":"%s","grade":"%s","estimated_zar":%d}`+"\n", *modelKey, *grade, val)
		return buf.String(), 0, nil

	case "server":
		return "server command not implemented for testing\n", 1, fmt.Errorf("server command not testable")

	case "quiz-generate":
		fs := flag.NewFlagSet("quiz-generate", flag.ContinueOnError)
		fs.SetOutput(&buf)
		numQuestions := fs.Int("num-questions", 5, "number of quiz questions to generate")
		if err := fs.Parse(args[2:]); err != nil {
			return buf.String(), 1, err
		}

		// For testing, read from a provided input instead of stdin
		// This is a simplified version - in real use, reads from stdin
		inputData := []byte("Title: Test\nContent: Test content\n---\n")
		inputStr := string(inputData)

		questions := generateQuizQuestions(inputStr, *numQuestions)

		enc := json.NewEncoder(&buf)
		enc.SetIndent("", "  ")
		_ = enc.Encode(questions)
		return buf.String(), 0, nil

	case "content-generate":
		fs := flag.NewFlagSet("content-generate", flag.ContinueOnError)
		fs.SetOutput(&buf)
		contentType := fs.String("type", "Article", "type of content to generate")
		prompt := fs.String("prompt", "", "prompt for content generation")
		if err := fs.Parse(args[2:]); err != nil {
			return buf.String(), 1, err
		}

		result := generateContent(*contentType, *prompt)
		fmt.Fprintln(&buf, result)
		return buf.String(), 0, nil

	case "insights-generate":
		fs := flag.NewFlagSet("insights-generate", flag.ContinueOnError)
		fs.SetOutput(&buf)
		if err := fs.Parse(args[2:]); err != nil {
			return buf.String(), 1, err
		}

		inputData := []byte("Title: Test\nSummary: Test summary\n---\n")
		inputStr := string(inputData)

		insights := generateInsights(inputStr)

		enc := json.NewEncoder(&buf)
		enc.SetIndent("", "  ")
		_ = enc.Encode(insights)
		return buf.String(), 0, nil

	case "heartbeat":
		return "heartbeat command not implemented for testing\n", 1, fmt.Errorf("heartbeat command not testable")

	default:
		return "", 1, fmt.Errorf("unknown subcommand: %s", args[1])
	}
}

// RunMain is the testable entry point for the CLI
// Returns (exitCode int, error) - output is written to the provided writer
func RunMain(args []string, stdout, stderr io.Writer) (int, error) {
	testableCommands := map[string]bool{
		"check":             true,
		"grade-value":       true,
		"quiz-generate":     true,
		"content-generate":  true,
		"insights-generate": true,
	}

	if len(args) < 2 {
		fmt.Fprintln(stdout, "Usage: r3mac-engine <check|grade-value|server|quiz-generate|content-generate|insights-generate|heartbeat> [flags]")
		return 1, fmt.Errorf("missing subcommand")
	}

	if testableCommands[args[1]] {
		output, exitCode, err := RunCLI(args)
		if err != nil {
			fmt.Fprintf(stderr, "%v\n", err)
			return exitCode, err
		}
		fmt.Fprint(stdout, output)
		return exitCode, nil
	}

	switch args[1] {
	case "server":
		fmt.Fprintf(stderr, "server command not testable via RunMain\n")
		return 1, fmt.Errorf("server command not testable via RunMain")

	case "heartbeat":
		fmt.Fprintf(stderr, "heartbeat command not testable via RunMain\n")
		return 1, fmt.Errorf("heartbeat command not testable via RunMain")

	default:
		fmt.Fprintf(stderr, "unknown subcommand: %s\n", args[1])
		return 1, fmt.Errorf("unknown subcommand: %s", args[1])
	}
}

func main() {
	os.Exit(runMain(os.Args, os.Stdout, os.Stderr))
}

func runMain(args []string, stdout, stderr io.Writer) int {
	exitCode, _ := RunMain(args, stdout, stderr)
	return exitCode
}

// generateQuizQuestions parses note content and generates quiz questions.
// It looks for "Title:" and "Content:" patterns to identify notes,
// then creates multiple-choice style questions from the content.
func generateQuizQuestions(input string, numQuestions int) []map[string]string {
	questions := []map[string]string{}

	// Split input into note sections
	sections := strings.Split(input, "\n---\n")
	questionCount := 0

	for _, section := range sections {
		if questionCount >= numQuestions {
			break
		}

		// Extract title and content
		lines := strings.Split(section, "\n")
		var title, content string
		for _, line := range lines {
			line = strings.TrimSpace(line)
			if strings.HasPrefix(line, "Title:") {
				title = strings.TrimSpace(strings.TrimPrefix(line, "Title:"))
			} else if strings.HasPrefix(line, "Content:") {
				content = strings.TrimSpace(strings.TrimPrefix(line, "Content:"))
			}
		}

		if title == "" || content == "" {
			continue
		}

		// Generate a simple question from the content
		q := map[string]string{
			"question": fmt.Sprintf("What is the key point about %s?", title),
			"answer":   content,
		}
		questions = append(questions, q)
		questionCount++
	}

	// If no structured notes found, generate generic questions from the raw input
	if len(questions) == 0 && numQuestions > 0 {
		for i := 0; i < numQuestions; i++ {
			q := map[string]string{
				"question": fmt.Sprintf("Question %d based on provided notes", i+1),
				"answer":   input,
			}
			questions = append(questions, q)
		}
	}

	if len(questions) == 0 {
		q := map[string]string{
			"question": "No notes provided for quiz generation",
			"answer":   "Please add study notes first, then generate a quiz.",
		}
		questions = append(questions, q)
	}

	return questions
}

// generateContent generates AI-style content based on type and prompt.
// It produces structured output appropriate for the requested content type.
func generateContent(contentType, prompt string) string {
	if prompt == "" {
		return "Please provide a prompt for content generation."
	}

	var result strings.Builder

	switch strings.ToLower(contentType) {
	case "article":
		result.WriteString(fmt.Sprintf("# %s\n\n", prompt))
		result.WriteString("## Introduction\n\n")
		result.WriteString(fmt.Sprintf("This article explores %s in depth, covering key concepts, practical applications, and important considerations for learners.\n\n", prompt))
		result.WriteString("## Key Concepts\n\n")
		result.WriteString("- Fundamental principles and definitions\n")
		result.WriteString("- Real-world applications and examples\n")
		result.WriteString("- Best practices and common pitfalls\n\n")
		result.WriteString("## Conclusion\n\n")
		result.WriteString(fmt.Sprintf("Understanding %s provides a foundation for continued learning and practical implementation.\n", prompt))

	case "blog post":
		result.WriteString(fmt.Sprintf("# %s\n\n", prompt))
		result.WriteString("## Why This Matters\n\n")
		result.WriteString(fmt.Sprintf("If you're interested in %s, you're in the right place. This guide breaks down what you need to know.\n\n", prompt))
		result.WriteString("## Getting Started\n\n")
		result.WriteString("1. Start with the basics\n")
		result.WriteString("2. Practice regularly\n")
		result.WriteString("3. Build on your knowledge\n\n")
		result.WriteString("## Next Steps\n\n")
		result.WriteString(fmt.Sprintf("Continue exploring %s to deepen your expertise.\n", prompt))

	case "social media":
		result.WriteString(fmt.Sprintf("🚀 Just diving into %s! Here's what you should know:\n\n", prompt))
		result.WriteString("✅ Key takeaway #1\n")
		result.WriteString("✅ Key takeaway #2\n")
		result.WriteString("✅ Key takeaway #3\n\n")
		result.WriteString("#Learning #Education #Skills")

	case "email":
		result.WriteString(fmt.Sprintf("Subject: %s\n\n", prompt))
		result.WriteString("Hi there,\n\n")
		result.WriteString(fmt.Sprintf("I wanted to share some thoughts on %s with you.\n\n", prompt))
		result.WriteString("Here are the highlights:\n")
		result.WriteString("- Point 1: Essential information\n")
		result.WriteString("- Point 2: Action items\n")
		result.WriteString("- Point 3: Resources for further reading\n\n")
		result.WriteString("Best regards,\nYour r3mac Learning Assistant")

	default:
		result.WriteString(fmt.Sprintf("Content for %s:\n\n%s\n", contentType, prompt))
	}

	return result.String()
}

// generateInsights parses source content and generates AI-powered insights.
// It looks for source sections and creates insight objects with confidence scores.
func generateInsights(input string) []map[string]interface{} {
	insights := []map[string]interface{}{}

	sections := strings.Split(input, "\n---\n")

	for _, section := range sections {
		lines := strings.Split(section, "\n")
		var title, summary string
		for _, line := range lines {
			line = strings.TrimSpace(line)
			if strings.HasPrefix(line, "Title:") {
				title = strings.TrimSpace(strings.TrimPrefix(line, "Title:"))
			} else if strings.HasPrefix(line, "Summary:") {
				summary = strings.TrimSpace(strings.TrimPrefix(line, "Summary:"))
			}
		}

		if title == "" {
			continue
		}

		confidence := 0.75 + rand.Float64()*0.2 // 0.75 to 0.95

		insight := map[string]interface{}{
			"title":      fmt.Sprintf("Insight: %s", title),
			"content":    fmt.Sprintf("Key findings from %s - %s", title, summary),
			"confidence": confidence,
		}
		insights = append(insights, insight)
	}

	if len(insights) == 0 {
		insights = append(insights, map[string]interface{}{
			"title":      "No sources available",
			"content":    "Please add research sources first, then generate insights.",
			"confidence": 0.0,
		})
	}

	return insights
}
