package main

import "testing"

func TestEvaluateSystem(t *testing.T) {
	m, err := LoadManifest("../scripts/r3mac_manifest.json")
	if err != nil {
		t.Fatalf("LoadManifest failed: %v", err)
	}

	passRep := EvaluateSystem(m, SystemMetrics{
		Arch:       "arm64",
		RAMGB:      16,
		FreeDiskGB: 120,
		TokensSec:  15,
	})
	if passRep.Grade != "PASS" || passRep.RecommendedModel != "llama3.1:8b" || passRep.UseServerAI {
		t.Fatalf("expected PASS with llama3.1:8b, got %+v", passRep)
	}

	liteRep := EvaluateSystem(m, SystemMetrics{
		Arch:       "x86_64",
		RAMGB:      8,
		FreeDiskGB: 40,
		TokensSec:  9,
	})
	if liteRep.Grade != "LITE" || !liteRep.UseServerAI || liteRep.ServerNode != "agency-r3mac.node" {
		t.Fatalf("expected LITE with agency-r3mac.node offload, got %+v", liteRep)
	}

	failRep := EvaluateSystem(m, SystemMetrics{
		Arch:       "x86_64",
		RAMGB:      4,
		FreeDiskGB: 5,
		TokensSec:  3,
	})
	if failRep.Grade != "FAIL" || !failRep.UseServerAI {
		t.Fatalf("expected FAIL with Server AI offload, got %+v", failRep)
	}

	val, err := EstimateValueZAR(m, "imac_27_2015", "A+")
	if err != nil || val != 9350 {
		t.Fatalf("expected 9350 ZAR for A+ imac_27_2015, got %d (err=%v)", val, err)
	}
}
