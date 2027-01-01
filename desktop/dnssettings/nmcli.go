package dnssettings

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"strings"
)

var nmUUID = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$`)
var nmAdapter = regexp.MustCompile(`^[A-Za-z0-9_.-]{1,15}$`)

type NetworkManager struct {
	run   func(context.Context, ...string) (string, error)
	route func(context.Context) (string, error)
}

func NewNetworkManager() *NetworkManager {
	return &NetworkManager{route: func(ctx context.Context) (string, error) {
		out, err := exec.CommandContext(ctx, "/usr/sbin/ip", "-j", "route", "show", "default").Output()
		return string(out), err
	}, run: func(ctx context.Context, args ...string) (string, error) {
		c := exec.CommandContext(ctx, "/usr/bin/nmcli", args...)
		c.Env = append(os.Environ(), "LC_ALL=C")
		out, err := c.Output()
		if err != nil {
			return "", fmt.Errorf("NetworkManager command failed: %w", err)
		}
		return strings.TrimSpace(string(out)), nil
	}}
}
func (n *NetworkManager) query(ctx context.Context, args ...string) (string, error) {
	if n == nil || n.run == nil {
		return "", errors.New("NetworkManager unavailable")
	}
	return n.run(ctx, args...)
}
func (n *NetworkManager) active(ctx context.Context, adapter string) (string, error) {
	raw, err := n.query(ctx, "-t", "-f", "UUID,DEVICE", "connection", "show", "--active")
	if err != nil {
		return "", err
	}
	found := ""
	for _, line := range strings.Split(raw, "\n") {
		p := strings.Split(line, ":")
		if len(p) != 2 {
			continue
		}
		if p[1] == adapter {
			if found != "" || !nmUUID.MatchString(p[0]) {
				return "", ErrConflict
			}
			found = p[0]
		}
	}
	if found == "" {
		return "", errors.New("active connection unavailable")
	}
	return found, nil
}
func (n *NetworkManager) Primary(ctx context.Context) (State, error) {
	if n == nil || n.route == nil {
		return State{}, errors.New("route unavailable")
	}
	raw, err := n.route(ctx)
	if err != nil {
		return State{}, err
	}
	var routes []struct {
		Dev    string `json:"dev"`
		Metric int    `json:"metric"`
		Type   string `json:"type"`
	}
	if json.Unmarshal([]byte(raw), &routes) != nil {
		return State{}, errors.New("invalid routes")
	}
	device := ""
	metric := int(^uint(0) >> 1)
	ambiguous := false
	for _, r := range routes {
		if r.Dev == "" || (r.Type != "" && r.Type != "unicast") {
			continue
		}
		if r.Metric < metric {
			metric = r.Metric
			device = r.Dev
			ambiguous = false
		} else if r.Metric == metric && r.Dev != device {
			ambiguous = true
		}
	}
	if device == "" || ambiguous {
		return State{}, ErrConflict
	}
	return n.Read(ctx, device)
}
func (n *NetworkManager) Read(ctx context.Context, adapter string) (State, error) {
	if !nmAdapter.MatchString(adapter) || strings.HasPrefix(adapter, "-") {
		return State{}, errors.New("invalid adapter")
	}
	uuid, err := n.active(ctx, adapter)
	if err != nil || !nmUUID.MatchString(uuid) {
		return State{}, errors.New("active connection unavailable")
	}
	method, err := n.query(ctx, "-g", "ipv4.method", "connection", "show", "uuid", uuid)
	if err != nil || method != "auto" {
		return State{}, errors.New("unsupported IPv4 method")
	}
	ignore, err := n.query(ctx, "-g", "ipv4.ignore-auto-dns", "connection", "show", "uuid", uuid)
	if err != nil || (ignore != "yes" && ignore != "no") {
		return State{}, errors.New("DNS mode unavailable")
	}
	raw, err := n.query(ctx, "-g", "ipv4.dns", "connection", "show", "uuid", uuid)
	if err != nil {
		return State{}, err
	}
	var servers []string
	if raw != "" {
		for _, v := range strings.Split(raw, ",") {
			servers = append(servers, strings.TrimSpace(v))
		}
	}
	s := State{Adapter: adapter, Connection: uuid, Automatic: ignore == "no", Servers: servers}
	if !validState(s) {
		return State{}, errors.New("unsupported DNS configuration")
	}
	// Ensure the same profile remained active while reading its settings.
	now, err := n.active(ctx, adapter)
	if err != nil || now != uuid {
		return State{}, ErrConflict
	}
	return s, nil
}
func (n *NetworkManager) Write(ctx context.Context, s State) error {
	if !validState(s) || (!nmAdapter.MatchString(s.Adapter) || strings.HasPrefix(s.Adapter, "-")) || !nmUUID.MatchString(s.Connection) {
		return errors.New("invalid NetworkManager state")
	}
	current, err := n.Read(ctx, s.Adapter)
	if err != nil {
		return err
	}
	if current.Connection != s.Connection {
		return ErrConflict
	}
	ignore := "yes"
	if s.Automatic {
		ignore = "no"
	}
	// No --ask, privilege escalation, activation, disconnect or shell.
	if _, err = n.query(ctx, "connection", "modify", "uuid", s.Connection, "ipv4.ignore-auto-dns", ignore, "ipv4.dns", strings.Join(s.Servers, ",")); err != nil {
		return err
	}
	// Reapply updates the live connection without disconnecting. A failure is reported.
	_, err = n.query(ctx, "device", "reapply", s.Adapter)
	return err
}
