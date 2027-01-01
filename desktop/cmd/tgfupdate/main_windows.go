// Command tgfupdate speaks newline-delimited JSON to the WPF launcher. It
// never accepts a path, executable name, repository or download URL.
package main

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"syscall"
	"unsafe"

	"tgf5/desktop/update"
)

type result struct {
	Code     string         `json:"code"`
	Phase    string         `json:"phase,omitempty"`
	Offer    *update.Offer  `json:"offer,omitempty"`
	Target   *update.Target `json:"target,omitempty"`
	Received int64          `json:"received,omitempty"`
	Total    int64          `json:"total,omitempty"`
}

func elevated() bool {
	t, err := syscall.OpenCurrentProcessToken()
	if err != nil {
		return true
	}
	defer t.Close()
	var flag, n uint32
	err = syscall.GetTokenInformation(t, syscall.TokenElevation, (*byte)(unsafe.Pointer(&flag)), 4, &n)
	return err != nil || n != 4 || flag != 0
}

func exclusive() (*os.File, error) {
	dir, err := os.UserCacheDir()
	if err != nil {
		return nil, update.ErrStorage
	}
	name := filepath.Join(dir, "TGF5", "session-5.lock")
	p, err := syscall.UTF16PtrFromString(name)
	if err != nil {
		return nil, update.ErrStorage
	}
	h, err := syscall.CreateFile(p, syscall.GENERIC_READ|syscall.GENERIC_WRITE, 0, nil, syscall.OPEN_ALWAYS, syscall.FILE_ATTRIBUTE_NORMAL, 0)
	if err != nil {
		return nil, update.ErrBusy
	}
	return os.NewFile(uintptr(h), name), nil
}

func run(args []string, enc *json.Encoder) (result, error) {
	out := result{Code: "ok"}
	m, err := update.New()
	if err != nil {
		return out, err
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	if len(args) == 1 && args[0] == "resolve" {
		if elevated() {
			return out, update.ErrBusy
		}
		t, e := m.Resolve(ctx)
		if e == nil && t.Path != "" {
			out.Target = &t
		}
		return out, e
	}
	if len(args) == 2 && args[0] == "later" {
		return out, m.Later(args[1])
	}
	if len(args) == 1 && (args[0] == "check" || args[0] == "auto") {
		go waitForCancel(cancel)
		var o update.Offer
		if args[0] == "auto" {
			o, err = m.Auto(ctx)
		} else {
			o, err = m.Check(ctx)
		}
		if err == nil {
			out.Offer = &o
		}
		return out, err
	}
	if len(args) == 2 && args[0] == "apply" {
		if elevated() {
			return out, update.ErrBusy
		}
		lease, err := exclusive()
		if err != nil {
			return out, err
		}
		defer lease.Close()
		go waitForCancel(cancel)
		return out, m.Install(ctx, args[1], func(phase string, n, total int64) {
			if enc.Encode(result{Code: "progress", Phase: phase, Received: n, Total: total}) != nil {
				cancel()
			}
		}, update.StartProcess(nil))
	}
	return out, fmt.Errorf("unknown command")
}
func waitForCancel(cancel context.CancelFunc) {
	// The parent cancels by writing a line or closing its anonymous pipe.
	_, _ = bufio.NewReader(os.Stdin).ReadByte()
	cancel()
}
func main() {
	enc := json.NewEncoder(os.Stdout)
	result, err := run(os.Args[1:], enc)
	result.Code = update.Code(err)
	if enc.Encode(result) != nil || err != nil {
		os.Exit(1)
	}
}
