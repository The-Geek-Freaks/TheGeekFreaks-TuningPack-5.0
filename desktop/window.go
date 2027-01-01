//go:build darwin || linux

package main

import (
	"bufio"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
)

// pack.sh records the hash after the native window has been compiled and, on
// macOS, ad-hoc signed. The session URL goes through an anonymous pipe only.
var viewDigest string

func nativeWindow(ctx context.Context, address string, check bool, ready chan<- struct{}) error {
	exe, err := os.Executable()
	if err != nil {
		return err
	}
	window := filepath.Join(filepath.Dir(exe), "tgf5-view")
	info, err := os.Lstat(window)
	if err != nil || !info.Mode().IsRegular() || info.Mode().Perm()&0111 == 0 || info.Size() > 16<<20 || len(viewDigest) != 64 {
		return errors.New("TGF window missing. Extract the complete release or build the package with desktop/pack.sh")
	}
	file, err := os.Open(window)
	if err != nil {
		return err
	}
	sum := sha256.New()
	_, err = io.Copy(sum, io.LimitReader(file, 16<<20+1))
	file.Close()
	if err != nil || hex.EncodeToString(sum.Sum(nil)) != viewDigest {
		return errors.New("TGF window does not match this build")
	}
	cmd := exec.CommandContext(ctx, window)
	if check {
		cmd.Args = append(cmd.Args, "--check")
	}
	cmd.Stdin = strings.NewReader(address + "\n")
	if ready == nil {
		cmd.Stdout = os.Stdout
	} else {
		pipe, e := cmd.StdoutPipe()
		if e != nil {
			return e
		}
		if e = cmd.Start(); e != nil {
			return e
		}
		scanner := bufio.NewScanner(pipe)
		for scanner.Scan() {
			if scanner.Text() == "TGF_WINDOW_READY" {
				select {
				case ready <- struct{}{}:
				default:
				}
			}
		}
		if e = cmd.Wait(); e != nil && ctx.Err() == nil {
			return e
		}
		return nil
	}
	cmd.Stderr = os.Stderr
	if err := cmd.Run(); err != nil && ctx.Err() == nil {
		if runtime.GOOS == "linux" {
			return fmt.Errorf("TGF window failed. Check GTK 3, WebKitGTK 4.1 and your graphical session: %w", err)
		}
		return fmt.Errorf("TGF window failed: %w", err)
	}
	return nil
}
