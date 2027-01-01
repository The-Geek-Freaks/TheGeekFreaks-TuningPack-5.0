package dnssettings

import (
	"context"
	"fmt"
	"strings"
	"testing"
)

func TestNetworkSetupMock(t *testing.T) {
	dns := "1.1.1.1\n8.8.8.8\n"
	writes := 0
	b := &NetworkSetupBackend{run: func(_ context.Context, p string, a ...string) (string, error) {
		switch {
		case p == "/sbin/route":
			return " interface: en0\n", nil
		case p == "/usr/bin/id":
			return "0\n", nil
		case a[0] == "-listnetworkserviceorder":
			return "(1) Wi-Fi\n(Hardware Port: Wi-Fi, Device: en0)\n", nil
		case a[0] == "-getdnsservers":
			return dns, nil
		case a[0] == "-setdnsservers":
			writes++
			if a[2] == "Empty" {
				dns = "There aren't any DNS Servers set on Wi-Fi.\n"
			} else {
				dns = strings.Join(a[2:], "\n")
			}
			return "", nil
		}
		t.Fatal("unexpected call")
		return "", nil
	}}
	s, e := b.Primary(context.Background())
	if e != nil || s.Connection != "Wi-Fi" || len(s.Servers) != 2 {
		t.Fatalf("read: %#v %v", s, e)
	}
	if e = b.Write(context.Background(), State{Adapter: "en0", Connection: "Wi-Fi", Automatic: true}); e != nil || writes != 1 {
		t.Fatalf("automatic: %v", e)
	}
	if e = b.Write(context.Background(), State{Adapter: "en1", Connection: "Wi-Fi", Servers: []string{"9.9.9.9"}}); e == nil || writes != 1 {
		t.Fatal("identity mismatch accepted")
	}
}

func TestNetworkSetupAuthorizationArgv(t *testing.T) {
	service := "Alex's Wi-Fi; $(touch nope)"
	dns := "1.1.1.1\n8.8.8.8\n"
	calls := 0
	b := &NetworkSetupBackend{run: func(_ context.Context, p string, a ...string) (string, error) {
		switch {
		case p == "/sbin/route":
			return " interface: en0\n", nil
		case p == "/usr/bin/id":
			return "501\n", nil
		case p == "/usr/sbin/networksetup" && a[0] == "-listnetworkserviceorder":
			return "(1) " + service + "\n(Hardware Port: Wi-Fi, Device: en0)\n", nil
		case p == "/usr/sbin/networksetup" && a[0] == "-getdnsservers":
			return dns, nil
		case p == "/usr/bin/osascript":
			calls++
			if len(a) != 7 || a[0] != "-e" || a[1] != networkSetupAuthorization || a[2] != "--" || a[3] != "en0" || a[4] != service || strings.Contains(a[1], service) || !strings.Contains(a[1], "quoted form of") {
				t.Fatalf("unsafe authorization args: %#v", a)
			}
			dns = strings.Join(a[5:], "\n")
			return "", nil
		}
		t.Fatalf("unexpected command %s %#v", p, a)
		return "", nil
	}}
	err := b.Write(context.Background(), State{Adapter: "en0", Connection: service, Servers: []string{"9.9.9.9", "149.112.112.112"}})
	if err != nil || calls != 1 {
		t.Fatalf("authorization: %v calls=%d", err, calls)
	}
}

func TestNetworkSetupAuthorizationDenied(t *testing.T) {
	b := &NetworkSetupBackend{run: func(_ context.Context, p string, a ...string) (string, error) {
		switch {
		case p == "/sbin/route":
			return " interface: en0\n", nil
		case p == "/usr/bin/id":
			return "501\n", nil
		case p == "/usr/bin/osascript":
			return "", fmt.Errorf("user cancelled (-128)")
		case a[0] == "-listnetworkserviceorder":
			return "(1) Wi-Fi\n(Hardware Port: Wi-Fi, Device: en0)\n", nil
		}
		t.Fatal("unexpected post-denial call")
		return "", nil
	}}
	if e := b.Write(context.Background(), State{Adapter: "en0", Connection: "Wi-Fi", Servers: []string{"1.1.1.1"}}); e == nil || !strings.Contains(e.Error(), "cancelled") {
		t.Fatalf("denial lost: %v", e)
	}
}
