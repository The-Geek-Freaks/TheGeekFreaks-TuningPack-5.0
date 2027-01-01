package main

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"embed"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"time"

	"tgf5/desktop/inspect"
	"tgf5/desktop/measure"
	"tgf5/desktop/tuning"
)

//go:embed web/*
var assets embed.FS

type run struct {
	Kind string           `json:"kind"`
	Time time.Time        `json:"time"`
	Rows []measure.Result `json:"rows"`
}
type request struct {
	IDs           []string  `json:"ids"`
	Ticket        string    `json:"ticket"`
	Time          time.Time `json:"time"`
	Kind          string    `json:"kind"`
	Period        string    `json:"period"`
	ID            string    `json:"id"`
	Action        string    `json:"action"`
	Alias         string    `json:"alias"`
	ProfileName   string    `json:"profileName"`
	ProfileShared bool      `json:"profileShared"`
	Confirmed     bool      `json:"confirmed"`
	Provider      string    `json:"provider"`
	Token         string    `json:"token"`
}
type app struct {
	lock                sync.Mutex
	engine              tuning.Engine
	host, token, ticket string
	plan                []tuning.Change
	expires             time.Time
	exit                func()
	touched             chan struct{}
	dns                 *dnsAPI
	updates             *applicationUpdate
}

func random() string {
	var key [32]byte
	rand.Read(key[:])
	return hex.EncodeToString(key[:])
}
func settings() []tuning.Setting {
	switch runtime.GOOS {
	case "darwin":
		return tuning.Mac()
	case "linux":
		// Keep every ID in the journal resolvable across desktop changes.
		kde := tuning.Plasma()
		if !strings.Contains(strings.ToUpper(os.Getenv("XDG_CURRENT_DESKTOP")), "KDE") && os.Getenv("KDE_FULL_SESSION") != "true" {
			for i := range kde {
				kde[i].Read = func(context.Context) (tuning.State, error) { return tuning.State{}, tuning.ErrRead }
			}
		}
		return append(tuning.Linux(), kde...)
	}
	return nil
}

func (a *app) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Security-Policy", "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'; object-src 'none'")
	w.Header().Set("Referrer-Policy", "no-referrer")
	w.Header().Set("X-Content-Type-Options", "nosniff")
	w.Header().Set("Cache-Control", "no-store")
	if r.Host != a.host {
		http.Error(w, "Forbidden", 403)
		return
	}
	if r.Method == "GET" {
		path := r.URL.Path
		types := map[string]string{"/": "text/html; charset=utf-8", "/app.js": "text/javascript; charset=utf-8", "/frames.js": "text/javascript; charset=utf-8", "/extras.js": "text/javascript; charset=utf-8", "/style.css": "text/css; charset=utf-8", "/pattern.jpg": "image/jpeg", "/brand.png": "image/png"}
		typ, ok := types[path]
		if !ok {
			http.NotFound(w, r)
			return
		}
		if path == "/" {
			path = "/index.html"
		}
		content, err := assets.ReadFile("web" + path)
		if err != nil {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", typ)
		w.Write(content)
		return
	}
	if r.Method != "POST" || r.Header.Get("Origin") != "http://"+a.host || r.Header.Get("Content-Type") != "application/json" || subtle.ConstantTimeCompare([]byte(r.Header.Get("Authorization")), []byte("Bearer "+a.token)) != 1 {
		http.Error(w, "Forbidden", 403)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	dec := json.NewDecoder(http.MaxBytesReader(w, r.Body, 16384))
	dec.DisallowUnknownFields()
	var in request
	if dec.Decode(&in) != nil || dec.Decode(new(any)) != io.EOF {
		http.Error(w, `{"error":"selection"}`, 400)
		return
	}
	if a.updates != nil && r.URL.Path == "/api/update" && (in.Action == "status" || in.Action == "cancel") {
		a.updates.serve(in, w)
		return
	}
	if !a.lock.TryLock() {
		http.Error(w, `{"error":"busy"}`, 409)
		return
	}
	defer a.lock.Unlock()
	select {
	case a.touched <- struct{}{}:
	default:
	}
	if a.updates.blocked(r.URL.Path) {
		http.Error(w, `{"error":"busy"}`, 409)
		return
	}
	if a.updates != nil && r.URL.Path == "/api/update" {
		a.updates.serve(in, w)
		return
	}
	timeout := 40 * time.Second
	parent := r.Context()
	if r.URL.Path == "/api/package" {
		// Let the current package operation finish even if the user closes the window.
		parent = context.WithoutCancel(parent)
		timeout = 20 * time.Minute
	}
	ctx, cancel := context.WithTimeout(parent, timeout)
	defer cancel()
	result, err := a.action(ctx, r.URL.Path, in)
	if err != nil {
		code := "failed"
		for _, kind := range []error{tuning.ErrSelection, tuning.ErrConflict, tuning.ErrStore, tuning.ErrWrite, tuning.ErrRead, errCommunity, errShare, errPackages, errPackage} {
			if errors.Is(err, kind) {
				code = kind.Error()
				break
			}
		}
		w.WriteHeader(409)
		result = map[string]any{"error": code}
		if strings.HasPrefix(r.URL.Path, "/api/dns/") {
			result = map[string]any{"error": code, "detail": err.Error()}
		}
	}
	json.NewEncoder(w).Encode(result)
}

func (a *app) runs() ([]run, error) {
	records := []run{}
	data, err := os.ReadFile(filepath.Join(filepath.Dir(a.engine.Path), "measurements.json"))
	if errors.Is(err, os.ErrNotExist) {
		return records, nil
	}
	if err != nil || json.Unmarshal(data, &records) != nil || records == nil {
		return nil, tuning.ErrStore
	}
	return records, nil
}
func (a *app) action(ctx context.Context, path string, in request) (any, error) {
	switch path {
	case "/api/dns/status", "/api/dns/preview", "/api/dns/apply", "/api/dns/undo":
		return a.dnsAction(ctx, path, in)
	case "/api/board", "/api/share", "/api/mine", "/api/remove", "/api/packages", "/api/package":
		return a.extras(ctx, path, in)
	case "/api/system":
		return inspect.Scan(ctx), nil
	case "/api/options":
		h, err := a.engine.History()
		if err != nil {
			return nil, err
		}
		return map[string]any{"os": runtime.GOOS, "options": a.engine.Catalog(ctx), "history": h}, nil
	case "/api/preview":
		a.ticket = ""
		plan, err := a.engine.Preview(ctx, in.IDs)
		if err != nil {
			return nil, err
		}
		a.ticket = random()
		a.expires = time.Now().Add(5 * time.Minute)
		a.plan = plan
		return map[string]any{"changes": plan, "ticket": a.ticket}, nil
	case "/api/apply":
		if a.ticket == "" || in.Ticket != a.ticket || time.Now().After(a.expires) {
			return nil, tuning.ErrConflict
		}
		a.ticket = ""
		return true, a.engine.Apply(ctx, a.plan)
	case "/api/undo":
		a.ticket = ""
		return true, a.engine.Undo(ctx, in.Time)
	case "/api/runs":
		return a.runs()
	case "/api/measure":
		h, err := a.runs()
		if err != nil {
			return nil, err
		}
		rows, err := measure.Run(ctx, in.Kind)
		if err != nil {
			return nil, err
		}
		h = append(h, run{in.Kind, time.Now().UTC(), rows})
		if len(h) > 100 {
			h = h[len(h)-100:]
		}
		return h, tuning.Save(filepath.Join(filepath.Dir(a.engine.Path), "measurements.json"), h)
	case "/api/exit":
		a.exit()
		return true, nil
	default:
		return nil, tuning.ErrSelection
	}
}
