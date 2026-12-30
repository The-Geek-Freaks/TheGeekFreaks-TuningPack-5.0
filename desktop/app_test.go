package main

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"tgf5/desktop/tuning"
)

func TestWebSession(t *testing.T) {
	v := tuning.State{}
	s := tuning.Setting{ID: "test", Target: tuning.State{Value: "true", Present: true}, Read: func(context.Context) (tuning.State, error) { return v, nil }, Write: func(ctx context.Context, n tuning.State) error { v = n; return nil }}
	a := &app{host: "127.0.0.1:12345", token: random(), engine: tuning.Engine{All: []tuning.Setting{s}, Path: filepath.Join(t.TempDir(), "undo.json")}}
	invoke := func(path, body, origin, token string, want int) string {
		t.Helper()
		w := httptest.NewRecorder()
		r := httptest.NewRequest("POST", "http://"+a.host+"/api/"+path, strings.NewReader(body))
		r.Header.Set("Authorization", "Bearer "+token)
		r.Header.Set("Content-Type", "application/json")
		r.Header.Set("Origin", origin)
		a.ServeHTTP(w, r)
		if w.Code != want {
			t.Fatalf("%s: %d %s", path, w.Code, w.Body.String())
		}
		return w.Body.String()
	}
	origin := "http://" + a.host
	for _, path := range []string{"/", "/app.js", "/frames.js", "/extras.js", "/style.css", "/pattern.jpg", "/brand.png"} {
		w := httptest.NewRecorder()
		a.ServeHTTP(w, httptest.NewRequest(http.MethodGet, origin+path, nil))
		if w.Code != 200 || w.Body.Len() == 0 || strings.Contains(w.Body.String(), a.token) {
			t.Fatal(path)
		}
	}
	invoke("apply", "{}", "https://example.org", a.token, 403)
	invoke("preview", "{}", origin, "wrong", 403)
	invoke("preview", `{"ids":["test"],"value":"user input"}`, origin, a.token, 400)
	invoke("apply", "{}", origin, a.token, 409)
	invoke("preview", `{"ids":["test"]}`, origin, a.token, 200)
	if v.Present {
		t.Fatal("preview was not read-only")
	}
	ticket := `{"ticket":"` + a.ticket + `"}`
	invoke("apply", ticket, origin, a.token, 200)
	if !v.Present {
		t.Fatal("missing change")
	}
	invoke("apply", ticket, origin, a.token, 409)
	var state struct {
		History []tuning.Batch `json:"history"`
	}
	value := invoke("options", "{}", origin, a.token, 200)
	if json.Unmarshal([]byte(value), &state) != nil || len(state.History) != 1 {
		t.Fatal(value)
	}
	invoke("undo", `{"time":"`+state.History[0].Time.Format(time.RFC3339Nano)+`"}`, origin, a.token, 200)
	if v.Present {
		t.Fatal("not restored")
	}
	invoke("preview", `{"ids":["test"]}`, origin, a.token, 200)
	a.expires = time.Now().Add(-1 * time.Second)
	invoke("apply", `{"ticket":"`+a.ticket+`"}`, origin, a.token, 409)
	if v.Present {
		t.Fatal("expired preview")
	}
}

// This round trip is opt-in and limited to disposable GitHub runner sessions.
func TestNativeRoundTrip(t *testing.T) {
	if os.Getenv("GITHUB_ACTIONS") != "true" || os.Getenv("RUNNER_ENVIRONMENT") != "github-hosted" || os.Getenv("TGF_TEST_DESKTOP") != "1" {
		t.Skip("requires disposable VM")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 90*time.Second)
	defer cancel()
	engine := tuning.Engine{Path: filepath.Join(t.TempDir(), "undo.json"), All: settings()}
	options := engine.Catalog(ctx)
	ids := []string{}
	// On the disposable Mac, also check restoration when a boolean already has
	// the target value. Use a private test copy of the definition.
	for _, o := range options {
		if !o.Available || o.Current != o.Target || !strings.HasPrefix(o.ID, "mac.") ||
			(o.Current.Value != "true" && o.Current.Value != "false") {
			continue
		}
		t.Run("restore_existing_"+o.ID, func(t *testing.T) {
			alternate := o.Current
			if alternate.Value == "true" {
				alternate.Value = "false"
			} else {
				alternate.Value = "true"
			}
			defer func() {
				if err := o.Write(ctx, o.Current); err != nil {
					t.Fatal(err)
				}
				got, err := o.Read(ctx)
				if err != nil || got != o.Current {
					t.Fatal("restore of explicit value", err)
				}
			}()
			if err := o.Write(ctx, alternate); err != nil {
				t.Fatal(err)
			}
			if got, err := o.Read(ctx); err != nil || got != alternate {
				t.Fatal("alternate value", err)
			}
		})
	}
	for _, o := range options {
		if o.ID == "linux.power.balanced" || !o.Available {
			t.Log("unavailable or not isolated", o.ID)
			continue
		}
		ids = append(ids, o.ID)
	}
	if len(ids) == 0 {
		t.Fatal("no supported settings")
	}
	plan, err := engine.Preview(ctx, ids)
	if err != nil || len(plan) == 0 {
		t.Fatal("no change", err)
	}
	defer func() {
		h, e := engine.History()
		if e != nil || len(h) != 1 {
			t.Fatalf("missing journal %v", e)
		}
		if e = engine.Undo(context.Background(), h[0].Time); e != nil {
			t.Fatal(e)
		}
		for _, o := range options {
			if !o.Available || o.ID == "linux.power.balanced" {
				continue
			}
			state, e := o.Read(context.Background())
			if e != nil || state != o.Current {
				t.Errorf("%s failed recovery: %v", o.ID, e)
			}
		}
		t.Logf("available=%d applied=%d restored and checked", len(ids), len(plan))
	}()
	if err := engine.Apply(ctx, plan); err != nil {
		t.Fatal(err)
	}
}
