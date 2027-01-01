package main

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"os"
	"path/filepath"
	"sync"

	"tgf5/desktop/tuning"
	"tgf5/desktop/update"
)

type updateStatus struct {
	Phase     string       `json:"phase"`
	Code      string       `json:"code"`
	Automatic bool         `json:"automatic"`
	Offer     update.Offer `json:"offer"`
	Received  int64        `json:"received"`
	Total     int64        `json:"total"`
}

type applicationUpdate struct {
	mu         sync.Mutex
	state      updateStatus
	manager    *update.Manager
	start      update.Starter
	dir        string
	lifetime   context.Context
	cancel     context.CancelFunc
	wg         sync.WaitGroup
	canCheck   bool
	handover   chan struct{}
	pending    bool
	installing bool
}

func desktopUpdates(ctx context.Context, m *update.Manager, dir string, lock *os.File, automatic, candidate bool) *applicationUpdate {
	u := &applicationUpdate{handover: make(chan struct{}), manager: m, lifetime: ctx, dir: dir, start: update.StartProcess(lock), canCheck: automatic, pending: candidate}
	u.state.Phase = "idle"
	u.state.Automatic = true
	u.state.Offer.Current = update.Version
	var prefs struct {
		Automatic bool `json:"automatic"`
	}
	if b, err := os.ReadFile(filepath.Join(dir, "release-prefs.json")); !errors.Is(err, os.ErrNotExist) {
		u.state.Automatic = err == nil && len(b) < 512 && json.Unmarshal(b, &prefs) == nil && prefs.Automatic
	}
	return u
}

func (u *applicationUpdate) blocked(path string) bool {
	if u == nil {
		return false
	}
	u.mu.Lock()
	defer u.mu.Unlock()
	if u.pending {
		return path != "/api/system" && path != "/api/options" && path != "/api/runs" && path != "/api/update"
	}
	return u.installing && path != "/api/update"
}

func (u *applicationUpdate) serve(in request, w http.ResponseWriter) {
	u.mu.Lock()
	defer u.mu.Unlock()
	reply := func() { _ = json.NewEncoder(w).Encode(u.state) }
	refuse := func(code string) { http.Error(w, `{"error":"`+code+`"}`, http.StatusConflict) }
	if in.Action == "status" {
		reply()
		return
	}
	if u.pending {
		refuse("busy")
		return
	}
	if in.Action == "cancel" {
		if u.cancel != nil && u.state.Phase != "start" {
			u.cancel()
		}
		reply()
		return
	}
	if u.cancel != nil || u.installing || u.lifetime.Err() != nil {
		refuse("busy")
		return
	}
	switch in.Action {
	case "enable", "disable":
		enabled := in.Action == "enable"
		if err := tuning.Save(filepath.Join(u.dir, "release-prefs.json"), map[string]bool{"automatic": enabled}); err != nil {
			refuse("store")
			return
		}
		u.state.Automatic = enabled
	case "later":
		if !u.state.Offer.Available || u.state.Offer.ID != in.ID {
			refuse("conflict")
			return
		}
		if err := u.manager.Later(in.ID); err != nil {
			refuse("store")
			return
		}
		u.state.Offer.Available = false
		u.state.Phase = "idle"
	case "check", "auto":
		if in.Action == "auto" && (!u.canCheck || !u.state.Automatic) {
			reply()
			return
		}
		u.state.Phase = "check"
		u.state.Code = ""
		u.state.Offer = update.Offer{Current: update.Version}
		ctx, cancel := context.WithCancel(u.lifetime)
		u.cancel = cancel
		u.wg.Add(1)
		go func() {
			defer u.wg.Done()
			defer cancel()
			var offer update.Offer
			var err error
			if in.Action == "auto" {
				offer, err = u.manager.Auto(ctx)
			} else {
				offer, err = u.manager.Check(ctx)
			}
			u.mu.Lock()
			defer u.mu.Unlock()
			if err == nil {
				u.state.Offer = offer
			}
			u.state.Phase = "done"
			u.state.Code = update.Code(err)
			u.cancel = nil
		}()
	case "apply":
		if !in.Confirmed || !u.state.Offer.Available || in.ID != u.state.Offer.ID || in.ID == "" {
			refuse("conflict")
			return
		}
		ctx, cancel := context.WithCancel(u.lifetime)
		u.state.Phase = "prepare"
		u.state.Code = ""
		u.state.Received = 0
		u.state.Total = u.state.Offer.Size
		u.installing = true
		u.cancel = cancel
		u.wg.Add(1)
		go func() {
			defer u.wg.Done()
			defer cancel()
			err := u.manager.Install(ctx, in.ID, func(phase string, n, total int64) {
				u.mu.Lock()
				defer u.mu.Unlock()
				u.state.Phase = phase
				u.state.Received = n
				u.state.Total = total
			}, u.start)
			u.mu.Lock()
			defer u.mu.Unlock()
			u.cancel = nil
			u.state.Code = update.Code(err)
			if err == nil {
				u.state.Phase = "installed"
				close(u.handover)
			} else {
				u.installing = false
				u.state.Phase = "done"
			}
		}()
	default:
		refuse("selection")
		return
	}
	reply()
}
