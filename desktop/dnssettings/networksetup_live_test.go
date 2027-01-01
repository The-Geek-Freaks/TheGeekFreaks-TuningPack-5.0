//go:build darwin

package dnssettings

import (
	"context"
	"os"
	"os/exec"
	"path/filepath"
	"reflect"
	"testing"
	"time"
)

// This opt-in integration check only reads the runner's default route, service and DNS.
// It never creates a service or writes to the management interface.
func TestNetworkSetupLiveRead(t *testing.T) {
	if os.Getenv("TGF_DNS_MACOS_LIVE") != "1" {
		t.Skip("set TGF_DNS_MACOS_LIVE=1 on a disposable macOS runner")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	// Compile the actual authorization dialog without invoking it.
	if out, err := exec.CommandContext(ctx, "/usr/bin/osacompile", "-o", filepath.Join(t.TempDir(), "check.scpt"), "-e", networkSetupAuthorization).CombinedOutput(); err != nil {
		t.Fatalf("authorization script: %v %s", err, out)
	}
	backend := NewNetworkSetupBackend()
	first, err := backend.Primary(ctx)
	if err != nil {
		t.Fatalf("primary DNS service is not readable: %v", err)
	}
	if !validState(first) || (first.Automatic && len(first.Servers) != 0) || (!first.Automatic && len(first.Servers) == 0) {
		t.Fatalf("invalid primary DNS state: %+v", first)
	}
	second, err := backend.Read(ctx, first.Adapter)
	if err != nil {
		t.Fatalf("primary DNS reread failed: %v", err)
	}
	if !reflect.DeepEqual(first, second) {
		t.Fatalf("primary DNS identity or state changed during read: before=%+v after=%+v", first, second)
	}
	t.Logf("primary route, service and DNS state read consistently; automatic=%t server_count=%d", first.Automatic, len(first.Servers))
}
