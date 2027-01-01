package main

import (
	"context"
	"errors"
	"path/filepath"
	"testing"
	"tgf5/desktop/dnssettings"
)

type dnsFake struct {
	s          dnssettings.State
	writes     int
	primaryErr error
}

func (f *dnsFake) Primary(context.Context) (dnssettings.State, error) {
	if f.primaryErr != nil {
		return dnssettings.State{}, f.primaryErr
	}
	return f.s, nil
}
func (f *dnsFake) Read(_ context.Context, _ string) (dnssettings.State, error) { return f.s, nil }
func (f *dnsFake) Write(_ context.Context, s dnssettings.State) error {
	f.s = s
	f.writes++
	return nil
}
func TestDNSAPI(t *testing.T) {
	f := &dnsFake{s: dnssettings.State{Adapter: "eth0", Connection: "fixture", Automatic: true, Servers: []string{}}}
	a := &app{dns: &dnsAPI{backend: f, engine: dnssettings.Engine{Backend: f, Path: filepath.Join(t.TempDir(), "receipt.json")}}}
	ctx := context.Background()
	raw, err := a.dnsAction(ctx, "/api/dns/preview", request{Provider: "cloudflare"})
	if err != nil {
		t.Fatal(err)
	}
	token := raw.(map[string]any)["token"].(string)
	if _, err = a.dnsAction(ctx, "/api/dns/apply", request{Token: token}); err != nil {
		t.Fatal(err)
	}
	if f.writes != 1 || f.s.Automatic {
		t.Fatal(f.s)
	}
	if _, err = a.dnsAction(ctx, "/api/dns/apply", request{Token: token}); err == nil {
		t.Fatal("replay accepted")
	}
	raw, err = a.dnsAction(ctx, "/api/dns/preview", request{Provider: "undo"})
	if err != nil {
		t.Fatal(err)
	}
	token = raw.(map[string]any)["token"].(string)
	if _, err = a.dnsAction(ctx, "/api/dns/undo", request{Token: token}); err != nil {
		t.Fatal(err)
	}
	if f.writes != 2 || !f.s.Automatic {
		t.Fatal(f.s)
	}
	if _, err = a.dnsAction(ctx, "/api/dns/preview", request{Provider: "unknown"}); err == nil {
		t.Fatal("unknown provider accepted")
	}
}
func TestDNSAlreadyRestoredReceipt(t *testing.T) {
	ctx := context.Background()
	original := dnssettings.State{Adapter: "eth0", Connection: "fixture", Automatic: true, Servers: []string{}}
	f := &dnsFake{s: original}
	a := &app{dns: &dnsAPI{backend: f, engine: dnssettings.Engine{Backend: f, Path: filepath.Join(t.TempDir(), "receipt.json")}}}
	raw, err := a.dnsAction(ctx, "/api/dns/preview", request{Provider: "cloudflare"})
	if err != nil {
		t.Fatal(err)
	}
	if _, err = a.dnsAction(ctx, "/api/dns/apply", request{Token: raw.(map[string]any)["token"].(string)}); err != nil {
		t.Fatal(err)
	}
	f.s = original
	status := a.dns.status(ctx)
	if status["canUndo"] != true {
		t.Fatal(status)
	}
	raw, err = a.dnsAction(ctx, "/api/dns/preview", request{Provider: "undo"})
	if err != nil {
		t.Fatal(err)
	}
	if _, err = a.dnsAction(ctx, "/api/dns/undo", request{Token: raw.(map[string]any)["token"].(string)}); err != nil {
		t.Fatal(err)
	}
	if f.writes != 1 {
		t.Fatal("already restored state was written again")
	}
	if _, err = a.dnsAction(ctx, "/api/dns/preview", request{Provider: "cloudflare"}); err != nil {
		t.Fatal("receipt stuck", err)
	}
}
func TestDNSChangedAdapter(t *testing.T) {
	f := &dnsFake{s: dnssettings.State{Adapter: "eth0", Connection: "one", Automatic: true}}
	a := &app{dns: &dnsAPI{backend: f, engine: dnssettings.Engine{Backend: f, Path: filepath.Join(t.TempDir(), "receipt.json")}}}
	raw, err := a.dnsAction(context.Background(), "/api/dns/preview", request{Provider: "cloudflare"})
	if err != nil {
		t.Fatal(err)
	}
	f.s.Adapter = "eth1"
	if _, err = a.dnsAction(context.Background(), "/api/dns/apply", request{Token: raw.(map[string]any)["token"].(string)}); err == nil || f.writes != 0 {
		t.Fatal("changed adapter accepted")
	}
}

func TestDNSServiceFailureAfterPreview(t *testing.T) {
	f := &dnsFake{s: dnssettings.State{Adapter: "eth0", Connection: "one", Automatic: true}}
	a := &app{dns: &dnsAPI{backend: f, engine: dnssettings.Engine{Backend: f, Path: filepath.Join(t.TempDir(), "receipt.json")}}}
	raw, err := a.dnsAction(context.Background(), "/api/dns/preview", request{Provider: "cloudflare"})
	if err != nil {
		t.Fatal(err)
	}
	f.primaryErr = context.DeadlineExceeded
	if _, err = a.dnsAction(context.Background(), "/api/dns/apply", request{Token: raw.(map[string]any)["token"].(string)}); !errors.Is(err, context.DeadlineExceeded) || f.writes != 0 {
		t.Fatal("timeout did not fail closed", err)
	}
	if status := a.dns.status(context.Background()); status["available"] != false {
		t.Fatal(status)
	}
}
