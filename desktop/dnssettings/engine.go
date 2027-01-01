// Package dnssettings implements adapter-bound DNS changes with durable rollback records.
package dnssettings

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/netip"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"time"
)

var ErrConflict = errors.New("DNS state changed; inspect the connection")

type State struct {
	Adapter    string   `json:"adapter"`
	Connection string   `json:"connection"`
	Automatic  bool     `json:"automatic"`
	Servers    []string `json:"servers"`
}
type Backend interface {
	Read(context.Context, string) (State, error)
	Write(context.Context, State) error
}
type Receipt struct {
	Before  State     `json:"before"`
	After   State     `json:"after"`
	Created time.Time `json:"created"`
}
type Engine struct {
	Backend Backend
	Path    string
}

func validState(s State) bool {
	if s.Adapter == "" || len(s.Adapter) > 128 || s.Connection == "" || len(s.Connection) > 256 || strings.ContainsAny(s.Adapter+s.Connection, "\x00\r\n") || len(s.Servers) > 8 {
		return false
	}
	for _, v := range s.Servers {
		a, err := netip.ParseAddr(v)
		if err != nil || !a.IsValid() || a.IsUnspecified() || a.IsMulticast() || a.IsLoopback() {
			return false
		}
	}
	return true
}
func validReceipt(r Receipt) bool {
	return !r.Created.IsZero() && validState(r.Before) && validState(r.After) && r.Before.Adapter == r.After.Adapter && r.Before.Connection == r.After.Connection && !r.After.Automatic && len(r.After.Servers) == 2 && r.After.Servers[0] != r.After.Servers[1]
}
func (e Engine) Preview(ctx context.Context, adapter string, servers []string) (Receipt, error) {
	if adapter == "" || len(servers) != 2 {
		return Receipt{}, errors.New("invalid selection")
	}
	old, err := e.Backend.Read(ctx, adapter)
	if err != nil {
		return Receipt{}, err
	}
	if old.Adapter != adapter || old.Connection == "" {
		return Receipt{}, ErrConflict
	}
	target := State{Adapter: old.Adapter, Connection: old.Connection, Servers: append([]string(nil), servers...)}
	r := Receipt{Before: old, After: target, Created: time.Now().UTC()}
	if !validReceipt(r) {
		return Receipt{}, errors.New("invalid DNS state or target")
	}
	return r, nil
}

// Save by exclusive hard-link publication; never replace an existing receipt.
func saveNew(path string, r Receipt) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0700); err != nil {
		return err
	}
	f, err := os.CreateTemp(dir, ".dns-receipt-")
	if err != nil {
		return err
	}
	name := f.Name()
	defer os.Remove(name)
	if err = f.Chmod(0600); err == nil {
		err = json.NewEncoder(f).Encode(r)
	}
	if err == nil {
		err = f.Sync()
	}
	closeErr := f.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	if err = os.Link(name, path); err != nil {
		return err
	}
	d, err := os.Open(dir)
	if err != nil {
		return err
	}
	defer d.Close()
	_ = d.Sync()
	return nil
}
func (e Engine) Apply(ctx context.Context, r Receipt) error {
	if !validReceipt(r) {
		return errors.New("invalid receipt")
	}
	if _, err := os.Lstat(e.Path); err == nil {
		return errors.New("restore existing receipt first")
	} else if !errors.Is(err, os.ErrNotExist) {
		return err
	}
	current, err := e.Backend.Read(ctx, r.Before.Adapter)
	if err != nil {
		return err
	}
	if !reflect.DeepEqual(current, r.Before) {
		return ErrConflict
	}
	if err = saveNew(e.Path, r); err != nil {
		return err
	}
	if err = e.Backend.Write(ctx, r.After); err != nil {
		return e.recover(ctx, r, err)
	}
	current, err = e.Backend.Read(ctx, r.Before.Adapter)
	if err != nil || !reflect.DeepEqual(current, r.After) {
		return e.recover(ctx, r, errors.New("DNS write not confirmed"))
	}
	return nil
}
func (e Engine) recover(ctx context.Context, r Receipt, cause error) error {
	// A failed command may still have changed state. Never overwrite an unrelated edit.
	current, err := e.Backend.Read(ctx, r.Before.Adapter)
	if err != nil {
		return fmt.Errorf("%w; recovery state unknown: %v", cause, err)
	}
	if reflect.DeepEqual(current, r.Before) {
		_ = os.Remove(e.Path)
		return cause
	}
	if !reflect.DeepEqual(current, r.After) {
		return fmt.Errorf("%w; recovery conflict", cause)
	}
	if err = e.Backend.Write(ctx, r.Before); err != nil {
		return fmt.Errorf("%w; recovery failed: %v", cause, err)
	}
	current, err = e.Backend.Read(ctx, r.Before.Adapter)
	if err != nil || !reflect.DeepEqual(current, r.Before) {
		return fmt.Errorf("%w; recovery not confirmed", cause)
	}
	if err = os.Remove(e.Path); err != nil {
		return fmt.Errorf("%w; receipt retained: %v", cause, err)
	}
	return cause
}
func (e Engine) Undo(ctx context.Context) error {
	data, err := os.ReadFile(e.Path)
	if err != nil {
		return err
	}
	var r Receipt
	if json.Unmarshal(data, &r) != nil || !validReceipt(r) {
		return errors.New("invalid receipt")
	}
	current, err := e.Backend.Read(ctx, r.Before.Adapter)
	if err != nil {
		return err
	}
	// A previous attempt may already have restored the original state before
	// its confirmation or cleanup failed. Remove only the matching receipt.
	if reflect.DeepEqual(current, r.Before) {
		return os.Remove(e.Path)
	}
	if !reflect.DeepEqual(current, r.After) {
		return ErrConflict
	}
	if err = e.Backend.Write(ctx, r.Before); err != nil {
		return err
	}
	current, err = e.Backend.Read(ctx, r.Before.Adapter)
	if err != nil || !reflect.DeepEqual(current, r.Before) {
		return errors.New("restore not confirmed")
	}
	return os.Remove(e.Path)
}
