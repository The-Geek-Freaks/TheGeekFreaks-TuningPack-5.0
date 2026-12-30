package inspect

import "testing"

func TestAdvice(t *testing.T) {
	r := Report{MemoryMiB: 16000, AvailableMiB: 100, DiskMiB: 100000, FreeMiB: 100}
	addAdvice(&r)
	if len(r.Advice) != 3 || r.Advice[0].Level != "warn" || r.Advice[1].Level != "warn" {
		t.Fatal(r.Advice)
	}
}
func TestKinds(t *testing.T) {
	for n, want := range map[string]string{"wlan0": "wifi", "eth0": "ethernet", "utun1": "virtual", "docker0": "virtual", "lo": "unknown"} {
		if got := adapterKind(n); got != want {
			t.Fatalf("%s: %s", n, got)
		}
	}
}
