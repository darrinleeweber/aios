package main

import (
	"fmt"
	"os"
	"os/exec"
	"strconv"
	"strings"
)

// diskRunner is an injectable function for running disk-related commands.
// Defaults to exec.Command.Output but can be overridden in tests.
type diskRunner func(cmd string, args ...string) ([]byte, error)

var runDiskCmd diskRunner = func(cmd string, args ...string) ([]byte, error) {
	return exec.Command(cmd, args...).Output()
}

// SetDiskRunner overrides the command runner (for testing).
func SetDiskRunner(r diskRunner) {
	runDiskCmd = r
}

// ResetDiskRunner restores the default command runner.
func ResetDiskRunner() {
	runDiskCmd = func(cmd string, args ...string) ([]byte, error) {
		return exec.Command(cmd, args...).Output()
	}
}

// getFreeDiskGB returns free disk space in GB
func getFreeDiskGB() int {
	return getFreeDiskGBImpl()
}

// getTotalDiskGB returns total disk space in GB
func getTotalDiskGB() int {
	return getTotalDiskGBImpl()
}

// getModelId returns the Mac model identifier
func getModelId() string {
	return getModelIdImpl()
}

// getFreeDiskGBImpl is the production implementation
func getFreeDiskGBImpl() int {
	out, err := runDiskCmd("df", "-k", "/")
	if err != nil {
		fmt.Fprintf(os.Stderr, "WARNING: df -k failed, using fallback free disk: 120 GB (err: %v)\n", err)
		return 120
	}
	lines := strings.Split(string(out), "\n")
	if len(lines) >= 2 {
		fields := strings.Fields(lines[1])
		if len(fields) >= 4 {
			freeSpace, err := strconv.ParseInt(fields[3], 10, 64)
			if err == nil && freeSpace > 0 {
				return int(freeSpace / 1024 / 1024)
			}
		}
	}
	fmt.Fprintf(os.Stderr, "WARNING: df -k parse failed, using fallback free disk: 120 GB\n")
	return 120
}

// getTotalDiskGBImpl is the production implementation
func getTotalDiskGBImpl() int {
	out, err := runDiskCmd("df", "-k", "/")
	if err != nil {
		fmt.Fprintf(os.Stderr, "WARNING: df -k failed, using fallback total disk: 512 GB (err: %v)\n", err)
		return 512
	}
	lines := strings.Split(string(out), "\n")
	if len(lines) >= 2 {
		fields := strings.Fields(lines[1])
		if len(fields) >= 2 {
			totalSpace, err := strconv.ParseInt(fields[1], 10, 64)
			if err == nil && totalSpace > 0 {
				return int(totalSpace / 1024 / 1024)
			}
		}
	}
	fmt.Fprintf(os.Stderr, "WARNING: df -k parse failed, using fallback total disk: 512 GB\n")
	return 512
}

// getModelIdImpl is the production implementation
func getModelIdImpl() string {
	out, err := runDiskCmd("sysctl", "-n", "hw.model")
	if err != nil {
		fmt.Fprintf(os.Stderr, "WARNING: sysctl hw.model failed, using fallback model: mbp_13_2015 (err: %v)\n", err)
		return "mbp_13_2015"
	}
	return strings.TrimSpace(string(out))
}