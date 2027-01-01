package main

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"runtime"
	"tgf5/desktop/dnssettings"
	"time"
)

type dnsBackend interface {
	dnssettings.Backend
	Primary(context.Context) (dnssettings.State, error)
}
type dnsProvider struct {
	ID      string   `json:"id"`
	Name    string   `json:"name"`
	Servers []string `json:"servers"`
}

var dnsProviders = []dnsProvider{{"cloudflare", "Cloudflare", []string{"1.1.1.1", "1.0.0.1"}}, {"google", "Google", []string{"8.8.8.8", "8.8.4.4"}}, {"quad9-unfiltered", "Quad9 unfiltered", []string{"9.9.9.10", "149.112.112.10"}}, {"cloudflare-family", "Cloudflare Family", []string{"1.1.1.3", "1.0.0.3"}}, {"cleanbrowsing-family", "CleanBrowsing Family", []string{"185.228.168.168", "185.228.169.168"}}}

type dnsAPI struct {
	backend dnsBackend
	engine  dnssettings.Engine
	ticket  string
	expires time.Time
	action  string
	receipt dnssettings.Receipt
	raw     []byte
}

func (a *app) dnsInit() {
	if a.dns != nil {
		return
	}
	d := &dnsAPI{}
	switch runtime.GOOS {
	case "linux":
		d.backend = dnssettings.NewNetworkManager()
	case "darwin":
		d.backend = dnssettings.NewNetworkSetupBackend()
	}
	if d.backend != nil {
		d.engine = dnssettings.Engine{Backend: d.backend, Path: filepath.Join(filepath.Dir(a.engine.Path), "dns-receipt.json")}
	}
	a.dns = d
}
func (d *dnsAPI) status(ctx context.Context) map[string]any {
	result := map[string]any{"available": false, "platform": runtime.GOOS, "adapter": "", "servers": []string{}, "automatic": false, "canUndo": false, "reason": "DNS configuration is unavailable on this platform.", "providers": dnsProviders}
	if d.backend == nil {
		return result
	}
	s, err := d.backend.Primary(ctx)
	if err != nil {
		result["reason"] = err.Error()
		return result
	}
	result["adapter"] = s.Adapter
	result["servers"] = append([]string{}, s.Servers...)
	result["automatic"] = s.Automatic
	result["available"] = true
	result["reason"] = ""
	data, err := os.ReadFile(d.engine.Path)
	if err == nil {
		var receipt dnssettings.Receipt
		if json.Unmarshal(data, &receipt) == nil && (reflect.DeepEqual(s, receipt.After) || reflect.DeepEqual(s, receipt.Before)) {
			result["canUndo"] = true
		}
	}
	if err != nil && !errors.Is(err, os.ErrNotExist) {
		result["available"] = false
		result["reason"] = "Cannot read DNS recovery record: " + err.Error()
	}
	return result
}
func (a *app) dnsAction(ctx context.Context, path string, in request) (any, error) {
	a.dnsInit()
	d := a.dns
	if path == "/api/dns/status" {
		return d.status(ctx), nil
	}
	if d.backend == nil {
		return nil, errors.New("DNS configuration is unavailable on this platform")
	}
	if path == "/api/dns/preview" {
		d.ticket = ""
		s, err := d.backend.Primary(ctx)
		if err != nil {
			return nil, err
		}
		var rec dnssettings.Receipt
		var raw []byte
		if in.Provider == "undo" {
			raw, err = os.ReadFile(d.engine.Path)
			if err != nil {
				return nil, err
			}
			if json.Unmarshal(raw, &rec) != nil {
				return nil, errors.New("invalid DNS recovery record")
			}
			if !reflect.DeepEqual(s, rec.After) && !reflect.DeepEqual(s, rec.Before) {
				return nil, dnssettings.ErrConflict
			}
		} else {
			var provider *dnsProvider
			for i := range dnsProviders {
				if dnsProviders[i].ID == in.Provider {
					provider = &dnsProviders[i]
					break
				}
			}
			if provider == nil {
				return nil, errors.New("unknown DNS provider")
			}
			if _, err = os.Lstat(d.engine.Path); err == nil {
				return nil, errors.New("restore existing DNS change first")
			} else if !errors.Is(err, os.ErrNotExist) {
				return nil, err
			}
			rec, err = d.engine.Preview(ctx, s.Adapter, provider.Servers)
			if err != nil {
				return nil, err
			}
			if !reflect.DeepEqual(s, rec.Before) {
				return nil, dnssettings.ErrConflict
			}
		}
		var token [32]byte
		if _, err = rand.Read(token[:]); err != nil {
			return nil, err
		}
		d.ticket = hex.EncodeToString(token[:])
		d.expires = time.Now().Add(2 * time.Minute)
		d.receipt = rec
		d.raw = raw
		d.action = in.Provider
		before, after := rec.Before, rec.After
		if in.Provider == "undo" {
			before, after = rec.After, rec.Before
		}
		return map[string]any{"adapter": before.Adapter, "before": before.Servers, "after": after.Servers, "automatic": after.Automatic, "token": d.ticket}, nil
	}
	if path != "/api/dns/apply" && path != "/api/dns/undo" {
		return nil, errors.New("unknown DNS action")
	}
	token := d.ticket
	d.ticket = ""
	if token == "" || in.Token != token || time.Now().After(d.expires) || (path == "/api/dns/undo") != (d.action == "undo") {
		return nil, dnssettings.ErrConflict
	}
	current, err := d.backend.Primary(ctx)
	if err != nil {
		return nil, err
	}
	if path == "/api/dns/undo" {
		data, err := os.ReadFile(d.engine.Path)
		if err != nil {
			return nil, err
		}
		if !reflect.DeepEqual(data, d.raw) || (!reflect.DeepEqual(current, d.receipt.After) && !reflect.DeepEqual(current, d.receipt.Before)) {
			return nil, dnssettings.ErrConflict
		}
		err = d.engine.Undo(ctx)
	} else {
		if !reflect.DeepEqual(current, d.receipt.Before) {
			return nil, dnssettings.ErrConflict
		}
		err = d.engine.Apply(ctx, d.receipt)
	}
	if err != nil {
		return nil, fmt.Errorf("DNS change not confirmed; inspect status before retrying: %w", err)
	}
	return d.status(ctx), nil
}
