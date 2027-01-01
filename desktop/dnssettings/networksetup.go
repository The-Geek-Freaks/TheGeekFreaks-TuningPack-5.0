package dnssettings

import (
	"context"
	"errors"
	"fmt"
	"net/netip"
	"os/exec"
	"regexp"
	"strings"
)

type NetworkSetupBackend struct {
	run func(context.Context, string, ...string) (string, error)
}

func NewNetworkSetupBackend() *NetworkSetupBackend {
	return &NetworkSetupBackend{run: func(ctx context.Context, p string, args ...string) (string, error) {
		b, e := exec.CommandContext(ctx, p, args...).CombinedOutput()
		if e != nil {
			return "", fmt.Errorf("%s: %w: %s", p, e, strings.TrimSpace(string(b)))
		}
		return string(b), nil
	}}
}

// Values are passed as argv, never embedded into AppleScript source. The fixed
// shell guard rechecks the default interface after the authorization dialog.
const networkSetupAuthorization = `on run argv
set expectedInterface to item 1 of argv
set expectedService to item 2 of argv
set cmd to "/usr/sbin/networksetup -setdnsservers"
repeat with i from 2 to count of argv
set cmd to cmd & " " & quoted form of (item i of argv)
end repeat
set guard to "test " & quoted form of expectedInterface & " = \"$(/sbin/route -n get default | /usr/bin/awk '$1 == \"interface:\" {print $2}')\" && test " & quoted form of expectedService & " = \"$(/usr/sbin/networksetup -listnetworkserviceorder | /usr/bin/awk -v dev=" & quoted form of expectedInterface & " '/^\\([0-9]+\\) / { sub(/^\\([0-9]+\\) /, \"\"); name=$0; next } index($0, \"Device: \" dev \")\") { print name }')\" && "
do shell script (guard & cmd) with administrator privileges
end run`

var macInterface = regexp.MustCompile(`(?m)^\s*interface:\s*(\S+)\s*$`)
var macService = regexp.MustCompile(`^\(\d+\) (.+)$`)
var macDevice = regexp.MustCompile(`\(Hardware Port: .*?, Device: ([^)]+)\)`)

func (b *NetworkSetupBackend) identify(ctx context.Context) (string, string, error) {
	route, e := b.run(ctx, "/sbin/route", "-n", "get", "default")
	if e != nil {
		return "", "", e
	}
	m := macInterface.FindAllStringSubmatch(route, -1)
	if len(m) != 1 {
		return "", "", errors.New("default interface is ambiguous")
	}
	dev := m[0][1]
	list, e := b.run(ctx, "/usr/sbin/networksetup", "-listnetworkserviceorder")
	if e != nil {
		return "", "", e
	}
	var service string
	matches := 0
	pending := ""
	for _, line := range strings.Split(list, "\n") {
		line = strings.TrimSpace(line)
		if x := macService.FindStringSubmatch(line); len(x) == 2 {
			pending = x[1]
			continue
		}
		if x := macDevice.FindStringSubmatch(line); len(x) == 2 {
			if x[1] == dev && pending != "" {
				service = pending
				matches++
			}
			pending = ""
		}
	}
	if matches != 1 || strings.HasPrefix(service, "*") {
		return "", "", errors.New("network service is ambiguous or disabled")
	}
	return dev, service, nil
}
func (b *NetworkSetupBackend) Primary(ctx context.Context) (State, error) {
	dev, _, err := b.identify(ctx)
	if err != nil {
		return State{}, err
	}
	return b.Read(ctx, dev)
}
func (b *NetworkSetupBackend) Read(ctx context.Context, adapter string) (State, error) {
	dev, service, e := b.identify(ctx)
	if e != nil {
		return State{}, e
	}
	if adapter != dev {
		return State{}, ErrConflict
	}
	raw, e := b.run(ctx, "/usr/sbin/networksetup", "-getdnsservers", service)
	if e != nil {
		return State{}, e
	}
	raw = strings.TrimSpace(raw)
	s := State{Adapter: dev, Connection: service}
	if strings.HasPrefix(raw, "There aren't any DNS Servers set on ") && strings.HasSuffix(raw, ".") {
		s.Automatic = true
		return s, nil
	}
	for _, v := range strings.Split(raw, "\n") {
		v = strings.TrimSpace(v)
		a, err := netip.ParseAddr(v)
		if err != nil || a.IsUnspecified() || a.IsLoopback() || a.IsMulticast() {
			return State{}, errors.New("unknown DNS output")
		}
		s.Servers = append(s.Servers, a.String())
	}
	if len(s.Servers) == 0 || len(s.Servers) > 8 {
		return State{}, errors.New("invalid DNS server list")
	}
	return s, nil
}
func (b *NetworkSetupBackend) Write(ctx context.Context, s State) error {
	if !validState(s) || (!s.Automatic && len(s.Servers) == 0) || (s.Automatic && len(s.Servers) != 0) {
		return errors.New("invalid DNS state")
	}
	uid, e := b.run(ctx, "/usr/bin/id", "-u")
	if e != nil {
		return e
	}

	dev, service, e := b.identify(ctx)
	if e != nil {
		return e
	}
	if dev != s.Adapter || service != s.Connection {
		return ErrConflict
	}
	args := []string{"-setdnsservers", service}
	if s.Automatic {
		args = append(args, "Empty")
	} else {
		args = append(args, s.Servers...)
	}
	if strings.TrimSpace(uid) == "0" {
		if _, e = b.run(ctx, "/usr/sbin/networksetup", args...); e != nil {
			return e
		}
	} else {
		argv := append([]string{"-e", networkSetupAuthorization, "--", dev}, args[1:]...)
		if _, e = b.run(ctx, "/usr/bin/osascript", argv...); e != nil {
			return fmt.Errorf("administrator authorization or DNS change failed: %w", e)
		}
	}
	after, e := b.Read(ctx, s.Adapter)
	if e != nil {
		return e
	}
	if after.Connection != s.Connection || after.Automatic != s.Automatic || strings.Join(after.Servers, ",") != strings.Join(s.Servers, ",") {
		return errors.New("DNS readback mismatch")
	}
	return nil
}
