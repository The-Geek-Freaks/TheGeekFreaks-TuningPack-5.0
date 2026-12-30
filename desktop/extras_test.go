package main

import (
	"context"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"tgf5/desktop/measure"
	"tgf5/desktop/tuning"
)

func TestDesktopServerCatalog(t *testing.T) {
	raw, err := os.ReadFile("../server/tgf5-community/tgf5-community.php")
	if err != nil {
		t.Fatal(err)
	}
	body := string(raw)
	for osname, list := range map[string][]tuning.Setting{"linux": append(tuning.Linux(), tuning.Plasma()...), "darwin": tuning.Mac()} {
		for _, kind := range []string{"cpu", "memory", "disk", "dns", "profile"} {
			if len(boardName(osname, kind)) > 12 || boardName(osname, kind) == "" {
				t.Fatal(kind)
			}
		}
		seen := map[string]bool{}
		for _, s := range list {
			if seen[s.ID] || strings.Count(body, "'"+s.ID+"'") != 1 {
				t.Fatal("missing or duplicate allowed id", s.ID)
			}
			seen[s.ID] = true
		}
		t.Log(osname, len(list))
	}
}
func TestShareConsent(t *testing.T) {
	ctx := context.Background()
	s := tuning.Setting{ID: "linux.test", Target: tuning.State{Value: "true", Present: true}, Read: func(context.Context) (tuning.State, error) { return tuning.State{}, nil }}
	dir := t.TempDir()
	a := app{engine: tuning.Engine{All: []tuning.Setting{s}, Path: filepath.Join(dir, "undo.json")}}
	now := time.Now().UTC()
	if err := tuning.Save(filepath.Join(dir, "measurements.json"), []run{{"dns", now, []measure.Result{{Name: "System", Value: 12, Samples: 3}, {Name: "Google", Value: 15, Samples: 2, Failed: 1}}}}); err != nil {
		t.Fatal(err)
	}
	req := request{Kind: "dns", Time: now, Provider: "System", Alias: "Test"}
	if _, err := a.submission(ctx, "linux", req); err == nil {
		t.Fatal("consent required")
	}
	req.Confirmed = true
	if b, err := a.submission(ctx, "linux", req); err != nil || b.Kind != "lnx_dns" || b.Score != 12 || b.Runs != 3 {
		t.Fatal(b, err)
	}
	req.Provider = "Google"
	if _, err := a.submission(ctx, "linux", req); err == nil {
		t.Fatal("partial run")
	}
	req.Provider = "System"
	req.IDs = []string{"linux.test"}
	if _, err := a.submission(ctx, "linux", req); err == nil {
		t.Fatal("implicit profile")
	}
	req.ProfileShared = true
	req.ProfileName = "Known"
	if _, err := a.submission(ctx, "linux", req); err != nil {
		t.Fatal(err)
	}
	req.IDs = []string{"foo"}
	if _, err := a.submission(ctx, "linux", req); err == nil {
		t.Fatal("unknown id")
	}
	for _, p := range []string{"/api/remove", "/api/package", "/api/share"} {
		if _, err := a.extras(ctx, p, request{}); err == nil {
			t.Fatal("accepted unconfirmed", p)
		}
	}
}
