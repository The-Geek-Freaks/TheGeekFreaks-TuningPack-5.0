//go:build darwin

package inspect

import "testing"

func TestDarwinInputs(t *testing.T) {
	n, e := parseBootTime("{ sec = 1000, usec = 0 }", 1500)
	if e != nil || n != 500 {
		t.Fatal(n, e)
	}
	if _, e := parseBootTime("{ sec = 2000 }", 1500); e == nil {
		t.Fatal("future boot")
	}
	if parseMacGPU([]byte(`{"SPDisplaysDataType":[{"sppci_model":"Apple GPU","serial_number":"secret"}]}`)) != "Apple GPU" {
		t.Fatal("GPU")
	}
}
