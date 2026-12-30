//go:build linux

package inspect

import (
	"bufio"
	"context"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
)

func collect(ctx context.Context, r *Report) {
	r.Desktop = os.Getenv("XDG_CURRENT_DESKTOP")
	if r.Desktop == "" {
		r.Desktop = os.Getenv("XDG_SESSION_TYPE")
	}
	if f, e := os.Open("/proc/cpuinfo"); e == nil {
		defer f.Close()
		sc := bufio.NewScanner(f)
		for sc.Scan() {
			parts := strings.SplitN(sc.Text(), ":", 2)
			if len(parts) == 2 && strings.TrimSpace(parts[0]) == "model name" {
				r.CPU = strings.TrimSpace(parts[1])
				break
			}
		}
	}
	if b, e := os.ReadFile("/proc/meminfo"); e == nil {
		total, avail := parseMeminfo(string(b))
		r.MemoryMiB = total
		r.AvailableMiB = avail
	}
	if b, e := os.ReadFile("/proc/uptime"); e == nil {
		fields := strings.Fields(string(b))
		if len(fields) > 0 {
			if n, e := strconv.ParseFloat(fields[0], 64); e == nil && n > 0 {
				r.UptimeSec = uint64(n)
			}
		}
	}
	var disk syscall.Statfs_t
	if syscall.Statfs("/", &disk) == nil {
		r.DiskMiB = disk.Blocks * uint64(disk.Bsize) / 1048576
		r.FreeMiB = disk.Bavail * uint64(disk.Bsize) / 1048576
	}
	if ctx.Err() != nil {
		return
	}
	if path, e := exec.LookPath("lspci"); e == nil {
		if b, e := exec.CommandContext(ctx, path, "-mm").Output(); e == nil {
			r.GPU = parseLspci(string(b))
		}
	}
}
func parseMeminfo(s string) (uint64, uint64) {
	var total, available uint64
	for _, line := range strings.Split(s, "\n") {
		f := strings.Fields(line)
		if len(f) < 2 {
			continue
		}
		n, e := strconv.ParseUint(f[1], 10, 64)
		if e != nil {
			continue
		}
		switch f[0] {
		case "MemTotal:":
			total = n / 1024
		case "MemAvailable:":
			available = n / 1024
		}
	}
	return total, available
}

func adapterSpeed(name string) int {
	if name == "" || filepath.Base(name) != name || name == "." || name == ".." {
		return 0
	}
	b, e := os.ReadFile(filepath.Join("/sys/class/net", name, "speed"))
	if e != nil {
		return 0
	}
	return parseSpeed(string(b))
}
func parseSpeed(s string) int {
	n, e := strconv.Atoi(strings.TrimSpace(s))
	if e != nil || n < 1 || n > 10000000 {
		return 0
	}
	return n
}
func parseLspci(s string) string {
	for _, line := range strings.Split(s, "\n") {
		if strings.Contains(line, "\"VGA compatible controller\"") || strings.Contains(line, "\"3D controller\"") || strings.Contains(line, "\"Display controller\"") {
			parts := strings.Split(line, "\"")
			if len(parts) >= 6 {
				return strings.TrimSpace(parts[3] + " " + parts[5])
			}
		}
	}
	return ""
}
