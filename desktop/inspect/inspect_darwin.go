//go:build darwin

package inspect

import (
	"context"
	"encoding/json"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
	"syscall"
	"time"
)

func sysctl(ctx context.Context, key string) string {
	b, e := exec.CommandContext(ctx, "/usr/sbin/sysctl", "-n", key).Output()
	if e != nil {
		return ""
	}
	return strings.TrimSpace(string(b))
}
func collect(ctx context.Context, r *Report) {
	r.Desktop = "macOS"
	r.CPU = sysctl(ctx, "machdep.cpu.brand_string")
	if n, e := strconv.ParseUint(sysctl(ctx, "hw.memsize"), 10, 64); e == nil {
		r.MemoryMiB = n / 1048576
	}
	if n, e := parseBootTime(sysctl(ctx, "kern.boottime"), time.Now().Unix()); e == nil {
		r.UptimeSec = n
	}
	if ctx.Err() == nil {
		if b, e := exec.CommandContext(ctx, "/usr/sbin/system_profiler", "SPDisplaysDataType", "-json").Output(); e == nil {
			r.GPU = parseMacGPU(b)
		}
	}
	var disk syscall.Statfs_t
	if syscall.Statfs("/", &disk) == nil {
		r.DiskMiB = disk.Blocks * uint64(disk.Bsize) / 1048576
		r.FreeMiB = disk.Bavail * uint64(disk.Bsize) / 1048576
	}
}

func adapterSpeed(name string) int { return 0 }
func parseBootTime(s string, now int64) (uint64, error) {
	m := regexp.MustCompile(`sec\s*=\s*(\d+)`).FindStringSubmatch(s)
	if len(m) != 2 {
		return 0, strconv.ErrSyntax
	}
	n, e := strconv.ParseInt(m[1], 10, 64)
	if e != nil || n <= 0 || n > now {
		return 0, strconv.ErrSyntax
	}
	return uint64(now - n), nil
}
func parseMacGPU(b []byte) string {
	var d struct {
		Displays []struct {
			Model string `json:"sppci_model"`
		} `json:"SPDisplaysDataType"`
	}
	if json.Unmarshal(b, &d) != nil {
		return ""
	}
	for _, x := range d.Displays {
		if s := strings.TrimSpace(x.Model); s != "" {
			return s
		}
	}
	return ""
}
