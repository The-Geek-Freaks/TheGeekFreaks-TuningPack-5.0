package measure

import (
	"context"
	"errors"
	"math"
	"testing"
)

func TestSummary(t *testing.T) {
	r := summary("x", "ms", []float64{7, 1, 3, 5}, 2, true)
	if r.Value != 4 || r.P95 != 7 || r.Samples != 4 || r.Failed != 2 || !r.LowerBetter {
		t.Fatalf("unexpected summary: %+v", r)
	}
	empty := summary("x", "ms", nil, 3, true)
	if empty.Samples != 0 || empty.Failed != 3 || math.IsNaN(empty.Value) {
		t.Fatal(empty)
	}
}
func TestDNSWithFixture(t *testing.T) {
	calls := 0
	got, err := dns(context.Background(), func(_ context.Context, server, domain string) error {
		calls++
		if server == "8.8.8.8:53" && domain == dnsDomains[1] {
			return errors.New("synthetic failure")
		}
		return nil
	})
	if err != nil || calls != (1+2*(len(dnsTargets)-1))*len(dnsDomains) || len(got) != len(dnsTargets) {
		t.Fatalf("calls %d result %v err %v", calls, got, err)
	}
	if got[2].Samples != 5 || got[2].Failed != 1 || !got[2].LowerBetter {
		t.Fatal(got[2])
	}
}
func TestCancellationAndInvalidKind(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	if _, err := dns(ctx, func(context.Context, string, string) error { t.Fatal("lookup called after cancel"); return nil }); !errors.Is(err, context.Canceled) {
		t.Fatal(err)
	}
	if _, err := Run(context.Background(), "invalid"); err == nil {
		t.Fatal("unknown kind accepted")
	}
	if _, err := Run(nil, "dns"); err == nil {
		t.Fatal("nil context accepted")
	}
}
