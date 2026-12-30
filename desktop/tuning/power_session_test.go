//go:build linux

package tuning

import (
	"context"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// Opt-in integration test for an ephemeral Linux VM. It changes the system power profile.
func TestRealPowerProfileSession(t *testing.T) {
	if os.Getenv("TGF_POWER_VM_TEST") != "1" {
		t.Skip("explicit disposable VM opt-in required")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 90*time.Second)
	defer cancel()
	run := func(args ...string) string {
		t.Helper()
		out, err := exec.CommandContext(ctx, "powerprofilesctl", args...).CombinedOutput()
		if err != nil {
			t.Fatalf("powerprofilesctl %v: %v: %s", args, err, out)
		}
		return strings.TrimSpace(string(out))
	}
	original := run("get")
	if original != "balanced" && original != "power-saver" && original != "performance" {
		t.Fatalf("unsupported starting profile %q", original)
	}
	// Separate bounded cleanup context survives cancellation and a failed assertion.
	t.Cleanup(func() {
		c, stop := context.WithTimeout(context.Background(), 20*time.Second)
		defer stop()
		b, e := exec.CommandContext(c, "powerprofilesctl", "set", original).CombinedOutput()
		if e != nil {
			t.Errorf("RESTORE_FAILED original=%s: %v %s", original, e, b)
			return
		}
		b, e = exec.CommandContext(c, "powerprofilesctl", "get").Output()
		if e != nil || strings.TrimSpace(string(b)) != original {
			t.Errorf("RESTORE_UNCONFIRMED original=%s", original)
		} else {
			t.Logf("RESTORED original=%s", original)
		}
	})
	list := run("list")
	if !strings.Contains(list, "power-saver:") || !strings.Contains(list, "balanced:") {
		t.Fatalf("required profiles unavailable: %s", list)
	}
	t.Logf("PROFILE_LIST (driver information as reported by daemon):\n%s", list)
	setting := linuxPowerSetting()
	engine := Engine{All: []Setting{setting}, Path: filepath.Join(t.TempDir(), "journal.json")}
	for _, initial := range []string{"balanced", "power-saver"} {
		run("set", initial)
		if got := run("get"); got != initial {
			t.Fatalf("initial %s got %s", initial, got)
		}
		plan, err := engine.Preview(ctx, []string{setting.ID})
		if err != nil {
			t.Fatal(err)
		}
		if initial == "balanced" {
			if len(plan) != 0 {
				t.Fatal("balanced should be a no-op")
			}
			t.Log("PASS initial=balanced preview=no-op")
			continue
		}
		if len(plan) != 1 || plan[0].From.Value != "power-saver" || plan[0].To.Value != "balanced" {
			t.Fatalf("bad preview %+v", plan)
		}
		if err = engine.Apply(ctx, plan); err != nil {
			t.Fatalf("apply: %v", err)
		}
		if got := run("get"); got != "balanced" {
			t.Fatalf("apply readback=%s", got)
		}
		history, err := engine.History()
		if err != nil || len(history) != 1 {
			t.Fatalf("history: %v %+v", err, history)
		}
		if err = engine.Undo(ctx, history[0].Time); err != nil {
			t.Fatalf("undo: %v", err)
		}
		if got := run("get"); got != "power-saver" {
			t.Fatalf("undo readback=%s", got)
		}
		t.Log("PASS initial=power-saver apply=balanced undo=power-saver")
	}
}
