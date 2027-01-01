//go:build darwin || linux

package main

import (
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"net"
	"net/http"
	"os"
	"os/signal"
	"path/filepath"
	"runtime"
	"syscall"
	"time"

	"tgf5/desktop/inspect"
	"tgf5/desktop/measure"
	"tgf5/desktop/tuning"
	"tgf5/desktop/update"
)

func main() {
	if err := start(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
func start() error {
	version := flag.Bool("version", false, "Print the application version")
	report := flag.Bool("report", false, "Print the local hardware report as JSON")
	list := flag.Bool("list", false, "Print settings and availability as JSON")
	bench := flag.String("measure", "", "Run one test: cpu, memory, disk, dns (public DNS queries)")
	headless := flag.Bool("no-browser", false, "Run only the local API and print its private session URL")
	windowCheck := flag.Bool("window-check", false, "Check the packaged window and its connection, then exit")
	candidate := flag.Bool("update-child", false, "Internal update handover")
	flag.Parse()
	if *candidate && (flag.NFlag() != 1 || flag.NArg() != 0) {
		return update.ErrStart
	}
	m, err := update.New()
	if err != nil {
		return err
	}
	if !*candidate && !*windowCheck && os.Geteuid() != 0 {
		target, e := m.Resolve(context.Background())
		if e != nil {
			fmt.Fprintln(os.Stderr, "TGF: unable to verify the installed update, running the original package.")
		}
		if e == nil && target.Path != "" {
			if err = syscall.Exec(target.Path, append([]string{target.Path}, os.Args[1:]...), os.Environ()); err != nil {
				fmt.Fprintln(os.Stderr, "TGF: unable to start the installed update, running the original package.")
			}
		}
	}
	if *version {
		fmt.Println("TGF Tuning Pack "+update.Version, runtime.GOOS, runtime.GOARCH)
		return nil
	}
	if os.Geteuid() == 0 {
		return errors.New("Start TGF as your desktop user. Do not use sudo.")
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	enc := json.NewEncoder(os.Stdout)
	enc.SetIndent("", "  ")
	engine := tuning.Engine{All: settings()}
	switch {
	case *report:
		return enc.Encode(inspect.Scan(ctx))
	case *list:
		scan, cancel := context.WithTimeout(ctx, 40*time.Second)
		defer cancel()
		return enc.Encode(engine.Catalog(scan))
	case *bench != "":
		rows, err := measure.Run(ctx, *bench)
		if err != nil {
			return err
		}
		return enc.Encode(rows)
	}
	base, err := os.UserConfigDir()
	if err != nil {
		return err
	}
	dir := filepath.Join(base, "TGF5")
	if err = os.MkdirAll(dir, 0700); err != nil {
		return err
	}
	stat, err := os.Lstat(dir)
	if err != nil || !stat.IsDir() || stat.Mode().Perm()&0077 != 0 {
		return errors.New("TGF5 needs a private config directory: " + dir)
	}
	lockFile := filepath.Join(dir, "session.lock")
	var lock *os.File
	if *candidate {
		lock = os.NewFile(3, "session.lock")
		if lock == nil {
			return update.ErrStart
		}
		syscall.CloseOnExec(3)
		a, e := lock.Stat()
		b, e2 := os.Lstat(lockFile)
		if e != nil || e2 != nil || !b.Mode().IsRegular() || !os.SameFile(a, b) {
			lock.Close()
			return update.ErrStart
		}
	} else {
		lock, err = os.OpenFile(lockFile, os.O_CREATE|os.O_RDWR, 0600)
		if err != nil {
			return err
		}
	}
	defer lock.Close()
	if syscall.Flock(int(lock.Fd()), syscall.LOCK_EX|syscall.LOCK_NB) != nil {
		return errors.New("TGF Tuning Pack is already running. Check the application window.")
	}
	engine.Path = filepath.Join(dir, "undo.json")
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return err
	}
	defer ln.Close()
	a := &app{engine: engine, host: ln.Addr().String(), token: random(), exit: stop, touched: make(chan struct{}, 1)}
	a.updates = desktopUpdates(ctx, m, dir, lock, !*headless && !*windowCheck && !*candidate, *candidate)
	defer func() { stop(); a.updates.wg.Wait() }()
	srv := &http.Server{Handler: a, ReadHeaderTimeout: 4 * time.Second, ReadTimeout: 10 * time.Second, WriteTimeout: 21 * time.Minute, IdleTimeout: 60 * time.Second, MaxHeaderBytes: 8192}
	done := make(chan error, 1)
	go func() { done <- srv.Serve(ln) }()
	url := "http://" + a.host + "/#" + a.token
	windowClosed := make(chan error, 1)
	var windowError error
	var ready chan struct{}
	if *candidate {
		ready = make(chan struct{}, 1)
	}
	if *headless {
		fmt.Println(url)
	} else {
		go func() { windowClosed <- nativeWindow(ctx, url, *windowCheck, ready) }()
	}
	idle := time.NewTimer(30 * time.Minute)
	defer idle.Stop()
	for {
		select {
		case <-ready:
			if err := update.Confirm(os.Stdin, os.Stdout, update.Version); err != nil {
				windowError = err
				stop()
				continue
			}
			ready = nil
			a.updates.mu.Lock()
			a.updates.pending = false
			a.updates.mu.Unlock()
		case <-a.updates.handover:
			stop()
		case windowError = <-windowClosed:
			stop()
		case <-a.touched:
			idle.Reset(30 * time.Minute)
		case <-idle.C:
			stop()
		case <-ctx.Done():
			closing, cancel := context.WithTimeout(context.Background(), 21*time.Minute)
			defer cancel()
			return errors.Join(windowError, srv.Shutdown(closing))
		case err := <-done:
			return err
		}
	}
}
