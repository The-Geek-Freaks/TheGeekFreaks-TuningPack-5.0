//go:build linux

package inspect

import "testing"

func TestMeminfo(t *testing.T) {
	a, b := parseMeminfo("MemTotal: 1048576 kB\nMemAvailable: 524288 kB\n")
	if a != 1024 || b != 512 {
		t.Fatal(a, b)
	}
}
func TestLinuxInputs(t *testing.T) {
	if parseSpeed("2500\n") != 2500 || parseSpeed("-1") != 0 || parseSpeed("broken") != 0 {
		t.Fatal("speed")
	}
	if parseLspci("00:02.0 \"VGA compatible controller\" \"Vendor\" \"Graphics\"\n") != "Vendor Graphics" {
		t.Fatal("GPU")
	}
	if parseLspci("00:00.0 \"Network controller\" \"Vendor\" \"Adapter\"") != "" {
		t.Fatal("network mistaken for GPU")
	}
}
