//go:build linux

package dnssettings

import (
	"context"
	"os"
	"os/exec"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func TestNetworkManagerIsolatedLive(t *testing.T) {
	if os.Getenv("TGF_DNS_LIVE_TEST") != "1" || os.Getenv("TGF_TEST_DNS_ISOLATED") != "1" || os.Getenv("GITHUB_ACTIONS") != "true" || os.Getenv("RUNNER_ENVIRONMENT") != "github-hosted" {
		t.Skip("isolated CI only")
	}
	ns, err := os.Readlink("/proc/self/ns/net")
	if err != nil || os.Getenv("TGF_DNS_HOST_NS") == "" || ns == os.Getenv("TGF_DNS_HOST_NS") {
		t.Fatal("network namespace isolation not established")
	}
	out, err := exec.Command("/usr/sbin/ip", "-o", "link", "show").Output()
	if err != nil || !strings.Contains(string(out), "tgf-dns-test") {
		t.Fatal("isolated test adapter missing")
	}
	ctx := context.Background()
	backend := NewNetworkManager()
	before, err := backend.Primary(ctx)
	if err != nil {
		t.Fatal("primary read:", err)
	}
	if before.Adapter != "tgf-dns-test" {
		t.Fatal("unexpected active adapter", before.Adapter)
	}
	e := Engine{Backend: backend, Path: filepath.Join(t.TempDir(), "receipt.json")}
	plan, err := e.Preview(ctx, before.Adapter, []string{"1.1.1.1", "1.0.0.1"})
	if err != nil {
		t.Fatal(err)
	}
	if err = e.Apply(ctx, plan); err != nil {
		t.Fatal("apply:", err)
	}
	t.Cleanup(func() {
		if _, err := os.Stat(e.Path); err == nil {
			if err = e.Undo(ctx); err != nil {
				t.Error("cleanup undo:", err)
			}
		}
	})
	after, err := backend.Read(ctx, before.Adapter)
	if err != nil || !reflect.DeepEqual(after, plan.After) {
		t.Fatalf("apply readback %+v: %v", after, err)
	}
	if err = e.Undo(ctx); err != nil {
		t.Fatal("undo:", err)
	}
	restored, err := backend.Read(ctx, before.Adapter)
	if err != nil || !reflect.DeepEqual(restored, before) {
		t.Fatalf("undo readback %+v: %v", restored, err)
	}
}
