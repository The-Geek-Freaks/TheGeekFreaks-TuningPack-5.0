package tuning

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"testing"
)

func simulated(t *testing.T) (Engine, map[string]State) {
	t.Helper()
	states := map[string]State{"a": {Present: true, Value: "1"}}
	e := Engine{Path: filepath.Join(t.TempDir(), "journal.json")}
	for _, id := range []string{"a", "b"} {
		e.All = append(e.All, Setting{ID: id, Target: State{"2", true}, Read: func(context.Context) (State, error) { return states[id], nil }, Write: func(ctx context.Context, s State) error { states[id] = s; return nil }})
	}
	return e, states
}
func TestJournal(t *testing.T) {
	ctx := context.Background()
	e, states := simulated(t)
	for _, ids := range [][]string{{}, {"unknown"}, {"a", "a"}} {
		if _, err := e.Preview(ctx, ids); !errors.Is(err, ErrSelection) {
			t.Fatal(ids, err)
		}
	}
	plan, err := e.Preview(ctx, []string{"a", "b"})
	if err != nil {
		t.Fatal(err)
	}
	states["b"] = State{"3", true}
	if err = e.Apply(ctx, plan); !errors.Is(err, ErrConflict) || states["a"].Value != "1" {
		t.Fatal("stale preview", err, states)
	}
	states["b"] = State{}
	if err = e.Apply(ctx, plan); err != nil {
		t.Fatal(err)
	}
	h, err := e.History()
	if err != nil || len(h) != 1 {
		t.Fatal(h, err)
	}
	if p, err := e.Preview(ctx, []string{"b"}); err != nil || len(p) != 0 {
		t.Fatal("no-op", p, err)
	}
	states["a"] = State{"other", true}
	if err = e.Undo(ctx, h[0].Time); !errors.Is(err, ErrConflict) || states["b"].Value != "2" {
		t.Fatal("unexpected overwrite", err, states)
	}
	states["a"] = State{"2", true}
	fresh := Engine{All: e.All, Path: e.Path}
	if err = fresh.Undo(ctx, h[0].Time); err != nil || states["a"].Value != "1" || states["b"].Present {
		t.Fatal(err, states)
	}
	if err = e.Undo(ctx, h[0].Time); !errors.Is(err, ErrSelection) {
		t.Fatal(err)
	}
}
func TestFailureLeavesRecovery(t *testing.T) {
	ctx := context.Background()
	e, m := simulated(t)
	p, _ := e.Preview(ctx, []string{"a", "b"})
	e.All[1].Write = func(context.Context, State) error { return errors.New("not writable") }
	if err := e.Apply(ctx, p); !errors.Is(err, ErrWrite) {
		t.Fatal(err)
	}
	h, err := e.History()
	if err != nil || len(h) != 1 || len(h[0].Changes) != 2 {
		t.Fatal(h, err)
	}
	if err := e.Undo(ctx, h[0].Time); err != nil || m["a"].Value != "1" {
		t.Fatal(m, err)
	}
	if err := os.WriteFile(e.Path, []byte("["), 0600); err != nil {
		t.Fatal(err)
	}
	if err := e.Apply(ctx, p); !errors.Is(err, ErrStore) || m["a"].Value != "1" {
		t.Fatal(err, m)
	}
}
