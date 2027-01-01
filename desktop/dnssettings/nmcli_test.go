package dnssettings

import (
	"context"
	"errors"
	"strings"
	"testing"
)

func TestNetworkManagerReadWriteFake(t *testing.T) {
	uuid := "12345678-1234-1234-1234-123456789abc"
	var calls []string
	n := &NetworkManager{run: func(_ context.Context, a ...string) (string, error) {
		s := strings.Join(a, " ")
		calls = append(calls, s)
		switch {
		case strings.Contains(s, "UUID,DEVICE"):
			return uuid + ":eth0", nil
		case strings.Contains(s, "ipv4.method"):
			return "auto", nil
		case strings.Contains(s, "ipv4.ignore-auto-dns") && a[0] == "-g":
			return "no", nil
		case strings.Contains(s, "ipv4.dns") && a[0] == "-g":
			return "", nil
		case a[0] == "connection" || a[0] == "device":
			return "", nil
		}
		return "", errors.New("unexpected")
	}}
	s, err := n.Read(context.Background(), "eth0")
	if err != nil || !s.Automatic || s.Connection != uuid {
		t.Fatal(s, err)
	}
	s.Automatic = false
	s.Servers = []string{"1.1.1.1", "1.0.0.1"}
	if err = n.Write(context.Background(), s); err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(strings.Join(calls, "|"), "connection modify uuid "+uuid+" ipv4.ignore-auto-dns yes ipv4.dns 1.1.1.1,1.0.0.1|device reapply eth0") {
		t.Fatal(calls)
	}
	if _, err = n.Read(context.Background(), "--help"); err == nil {
		t.Fatal("unsafe interface accepted")
	}
}

func TestNetworkManagerPrimary(t *testing.T) {
	uuid := "12345678-1234-1234-1234-123456789abc"
	n := &NetworkManager{route: func(context.Context) (string, error) {
		return `[{"dev":"eth0","metric":10},{"dev":"eth1","metric":20}]`, nil
	}, run: func(_ context.Context, a ...string) (string, error) {
		k := strings.Join(a, " ")
		switch {
		case strings.Contains(k, "UUID,DEVICE"):
			return uuid + ":eth0", nil
		case strings.Contains(k, "ipv4.method"):
			return "auto", nil
		case strings.Contains(k, "ipv4.ignore-auto-dns"):
			return "no", nil
		case strings.Contains(k, "ipv4.dns"):
			return "", nil
		}
		return "", errors.New("unexpected")
	}}
	s, err := n.Primary(context.Background())
	if err != nil || s.Adapter != "eth0" || s.Connection != uuid {
		t.Fatal(s, err)
	}
	n.route = func(context.Context) (string, error) {
		return `[{"dev":"eth0","metric":10},{"dev":"eth1","metric":10}]`, nil
	}
	if _, err = n.Primary(context.Background()); err == nil {
		t.Fatal("ambiguous routes accepted")
	}
}
