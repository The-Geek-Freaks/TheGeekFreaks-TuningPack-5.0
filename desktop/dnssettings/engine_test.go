package dnssettings

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"testing"
)

type fake struct {
	state State
	fail  bool
}

func (f *fake) Read(_ context.Context, _ string) (State, error) { return f.state, nil }
func (f *fake) Write(_ context.Context, s State) error {
	f.state = s
	if f.fail {
		f.fail = false
		return errors.New("synthetic failure")
	}
	return nil
}
func TestApplyUndoAndFailedWrite(t *testing.T) {
	ctx := context.Background()
	original := State{Adapter: "eth0", Connection: "uuid-1", Automatic: true}
	f := &fake{state: original}
	e := Engine{Backend: f, Path: filepath.Join(t.TempDir(), "receipt.json")}
	r, err := e.Preview(ctx, "eth0", []string{"1.1.1.1", "1.0.0.1"})
	if err != nil {
		t.Fatal(err)
	}
	f.fail = true
	if e.Apply(ctx, r) == nil || !f.state.Automatic {
		t.Fatal("failed write did not roll back")
	}
	if _, err = os.Stat(e.Path); !os.IsNotExist(err) {
		t.Fatal("receipt should be removed after verified rollback")
	}
	if err = e.Apply(ctx, r); err != nil {
		t.Fatal(err)
	}
	f.state.Connection = "uuid-2"
	if !errors.Is(e.Undo(ctx), ErrConflict) {
		t.Fatal("adapter conflict missed")
	}
	f.state = r.After
	if err = e.Undo(ctx); err != nil || !f.state.Automatic {
		t.Fatal("undo failed", err)
	}
}

func TestReceiptNoOverwrite(t *testing.T) {
	p := filepath.Join(t.TempDir(), "receipt.json")
	if err := os.WriteFile(p, []byte("existing"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := saveNew(p, Receipt{}); err == nil {
		t.Fatal("overwrote receipt")
	}
	data, _ := os.ReadFile(p)
	if string(data) != "existing" {
		t.Fatal("receipt changed")
	}
}
