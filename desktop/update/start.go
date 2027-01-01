package update

import (
	"bufio"
	"context"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

// A candidate receives no arbitrary command line, URL or secret. Only the
// parent holds the other ends of its two anonymous pipes. On Unix we also
// pass the already locked application descriptor through the handover.
func StartProcess(lock *os.File) Starter {
	return func(ctx context.Context, t Target, commit func() error) error {
		cmd := exec.Command(t.Path, "-update-child")
		cmd.Dir = filepath.Dir(t.Path)
		if lock != nil {
			cmd.ExtraFiles = []*os.File{lock}
		}
		input, err := cmd.StdinPipe()
		if err != nil {
			return ErrStart
		}
		defer input.Close()
		output, err := cmd.StdoutPipe()
		if err != nil {
			return ErrStart
		}
		defer output.Close()
		if cmd.Start() != nil {
			return ErrStart
		}
		done := false
		defer func() {
			if !done {
				_ = cmd.Process.Kill()
				_ = cmd.Wait()
			}
		}()
		lines := make(chan string, 2)
		go func() {
			defer close(lines)
			s := bufio.NewScanner(io.LimitReader(output, 256))
			for i := 0; i < 2 && s.Scan(); i++ {
				lines <- s.Text()
			}
		}()
		deadline, cancel := context.WithTimeout(ctx, 60*time.Second)
		defer cancel()
		wait := func(phase string) error {
			select {
			case msg, ok := <-lines:
				if !ok || msg != phase+" "+t.Version {
					return ErrStart
				}
				return nil
			case <-deadline.Done():
				if ctx.Err() != nil {
					return ctx.Err()
				}
				return ErrStart
			}
		}
		if err = wait("TGF_READY"); err != nil {
			return err
		}
		if err = commit(); err != nil {
			return err
		}
		if _, err = fmt.Fprintln(input, "ACTIVATE"); err != nil {
			return ErrStart
		}
		if err = wait("TGF_ACTIVE"); err != nil {
			return err
		}
		done = true
		// Reap while the previous window finishes closing. A non-child after
		// process exit will be reaped by the OS.
		go func() { _ = cmd.Wait() }()
		return nil
	}
}

// A call returns only after the parent has committed the new pointer.
func Confirm(reader io.Reader, writer io.Writer, current string) error {
	if _, err := fmt.Fprintln(writer, "TGF_READY "+current); err != nil {
		return ErrStart
	}
	r := bufio.NewReader(io.LimitReader(reader, 32))
	s, err := r.ReadString('\n')
	if err != nil || strings.TrimSpace(s) != "ACTIVATE" {
		return ErrStart
	}
	if _, err = fmt.Fprintln(writer, "TGF_ACTIVE "+current); err != nil {
		return ErrStart
	}
	return nil
}
