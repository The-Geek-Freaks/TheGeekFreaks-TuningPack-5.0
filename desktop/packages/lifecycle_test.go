package packages

import (
	"context"
	"encoding/json"
	"fmt"
	"os"
	"runtime"
	"strings"
	"testing"
	"time"
)

// This test binary is built only by the manual lifecycle workflow. Use the same
// allowlist, inventory and native commands as the app, including the readback.
func TestGuestPackage(t *testing.T) {
	if os.Getenv("TGF_DISPOSABLE") != "1" || os.Getenv("RUNNER_ENVIRONMENT") != "github-hosted" || os.Getenv("GITHUB_ACTIONS") != "true" {
		t.Skip("disposable runner only")
	}
	if runtime.GOOS != "darwin" && runtime.GOOS != "linux" {
		t.Fatal("unexpected OS")
	}
	op, id := os.Getenv("TGF_OPERATION"), os.Getenv("TGF_ID")
	if op == "names" {
		names := map[string]string{}
		for _, d := range definitions {
			n := d.apt
			if runtime.GOOS == "darwin" {
				n = d.brew
			}
			names[d.id] = n
		}
		b, _ := json.Marshal(names)
		fmt.Printf("CATALOG %s\n", b)
		return
	}
	if op != "install" && op != "update" && op != "remove" && op != "status" {
		t.Fatal("bad operation")
	}
	ctx, stop := context.WithTimeout(context.Background(), 8*time.Minute)
	defer stop()
	original := packageRun
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		out, err := original(ctx, exe, env, args...)
		if err != nil {
			fmt.Printf("command %s %s failed: %v\n", exe, strings.Join(args, " "), err)
		}
		return out, err
	}
	if op != "status" {
		if err := Change(ctx, id, op); err != nil {
			t.Fatalf("%s %s: %v", id, op, err)
		}
	}
	items, err := Catalog(ctx)
	if err != nil {
		t.Fatal(err)
	}
	for _, item := range items {
		if item.ID == id {
			b, _ := json.Marshal(item)
			fmt.Printf("STATE %s\n", b)
			return
		}
	}
	t.Fatal("unknown id")
}
