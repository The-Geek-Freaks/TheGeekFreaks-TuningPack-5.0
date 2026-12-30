package tuning

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"time"
)

// The caller holds a process lock for the entire session and serializes requests.
type Engine struct {
	All  []Setting
	Path string
}
type Change struct {
	ID   string `json:"id"`
	From State  `json:"from"`
	To   State  `json:"to"`
}
type Batch struct {
	Time    time.Time `json:"time"`
	Changes []Change  `json:"changes"`
}
type Option struct {
	Setting
	Current   State `json:"current"`
	Available bool  `json:"available"`
}

var (
	ErrSelection = errors.New("selection")
	ErrConflict  = errors.New("conflict")
	ErrRead      = errors.New("read")
	ErrStore     = errors.New("store")
	ErrWrite     = errors.New("write")
)

func (e Engine) setting(id string) (Setting, bool) {
	for _, s := range e.All {
		if s.ID == id {
			return s, true
		}
	}
	return Setting{}, false
}
func (e Engine) Catalog(ctx context.Context) []Option {
	rows := make([]Option, 0, len(e.All))
	for _, s := range e.All {
		v, err := s.Read(ctx)
		rows = append(rows, Option{Setting: s, Current: v, Available: err == nil})
	}
	return rows
}

func (e Engine) History() ([]Batch, error) {
	var batches []Batch
	f, err := os.Open(e.Path)
	if errors.Is(err, os.ErrNotExist) {
		return []Batch{}, nil
	}
	if err != nil {
		return nil, ErrStore
	}
	defer f.Close()
	dec := json.NewDecoder(f)
	dec.DisallowUnknownFields()
	if dec.Decode(&batches) != nil || batches == nil || dec.Decode(new(any)) != io.EOF {
		return nil, ErrStore
	}
	for _, b := range batches {
		seen := map[string]bool{}
		if len(b.Changes) == 0 || b.Time.IsZero() {
			return nil, ErrStore
		}
		for _, c := range b.Changes {
			s, ok := e.setting(c.ID)
			if !ok || seen[c.ID] || s.Target != c.To || c.From == c.To || (!c.From.Present && c.From.Value != "") {
				return nil, ErrStore
			}
			seen[c.ID] = true
		}
	}
	return batches, nil
}

// Save writes a complete replacement on the same filesystem before renaming.
func Save(path string, v any) error {
	dir := filepath.Dir(path)
	f, err := os.CreateTemp(dir, ".tgf-")
	if err != nil {
		return ErrStore
	}
	defer os.Remove(f.Name())
	if err = json.NewEncoder(f).Encode(v); err == nil {
		err = f.Sync()
	}
	if closeErr := f.Close(); err != nil || closeErr != nil {
		return ErrStore
	}
	if os.Rename(f.Name(), path) != nil {
		return ErrStore
	}
	if d, err := os.Open(dir); err == nil {
		defer d.Close()
		_ = d.Sync()
	}
	return nil
}
func (e Engine) Preview(ctx context.Context, ids []string) ([]Change, error) {
	if len(ids) == 0 || len(ids) > len(e.All) {
		return nil, ErrSelection
	}
	seen := map[string]bool{}
	out := []Change{}
	for _, id := range ids {
		s, ok := e.setting(id)
		if !ok || seen[id] {
			return nil, ErrSelection
		}
		seen[id] = true
		old, err := s.Read(ctx)
		if err != nil {
			return nil, fmt.Errorf("%w: %s", ErrRead, id)
		}
		if old != s.Target {
			out = append(out, Change{id, old, s.Target})
		}
	}
	return out, nil
}
func check(ctx context.Context, s Setting, want State) error {
	got, err := s.Read(ctx)
	if err != nil {
		return fmt.Errorf("%w: %s", ErrRead, s.ID)
	}
	if got != want {
		return fmt.Errorf("%w: %s", ErrConflict, s.ID)
	}
	return nil
}
func write(ctx context.Context, s Setting, want State) error {
	if err := s.Write(ctx, want); err != nil {
		return fmt.Errorf("%w: %s", ErrWrite, s.ID)
	}
	return check(ctx, s, want)
}
func (e Engine) Apply(ctx context.Context, plan []Change) error {
	if len(plan) == 0 {
		return ErrSelection
	}
	history, err := e.History()
	if err != nil {
		return err
	}
	seen := map[string]bool{}
	for _, c := range plan {
		s, ok := e.setting(c.ID)
		if !ok || s.Target != c.To || seen[c.ID] || c.From == c.To {
			return ErrSelection
		}
		seen[c.ID] = true
		if err := check(ctx, s, c.From); err != nil {
			return err
		}
	}
	history = append(history, Batch{Time: time.Now().UTC()})
	last := &history[len(history)-1]
	for _, c := range plan {
		s, _ := e.setting(c.ID)
		if err := check(ctx, s, c.From); err != nil {
			return err
		}
		// A crash before Write leaves a harmless entry. Undo recognizes the old state.
		last.Changes = append(last.Changes, c)
		if err := Save(e.Path, history); err != nil {
			return err
		}
		if err := write(ctx, s, c.To); err != nil {
			return err
		}
	}
	return nil
}

func (e Engine) Undo(ctx context.Context, when time.Time) error {
	h, err := e.History()
	if err != nil {
		return err
	}
	i := len(h) - 1
	if i < 0 || !when.Equal(h[i].Time) {
		return ErrSelection
	}
	last := &h[i]
	for _, c := range last.Changes {
		s, _ := e.setting(c.ID)
		v, err := s.Read(ctx)
		if err != nil {
			return fmt.Errorf("%w: %s", ErrRead, c.ID)
		}
		if v != c.From && v != c.To {
			return fmt.Errorf("%w: %s", ErrConflict, c.ID)
		}
	}
	for len(last.Changes) > 0 {
		n := len(last.Changes) - 1
		c := last.Changes[n]
		s, _ := e.setting(c.ID)
		v, err := s.Read(ctx)
		if err != nil {
			return fmt.Errorf("%w: %s", ErrRead, c.ID)
		}
		if v != c.From {
			if v != c.To {
				return fmt.Errorf("%w: %s", ErrConflict, c.ID)
			}
			if err := write(ctx, s, c.From); err != nil {
				return err
			}
		}
		last.Changes = last.Changes[:n]
		if n == 0 {
			h = h[:i]
		}
		if err := Save(e.Path, h); err != nil {
			return err
		}
	}
	return nil
}
