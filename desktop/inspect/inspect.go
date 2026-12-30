package inspect

import (
	"context"
	"net"
	"runtime"
	"strings"
	"time"
)

type Adapter struct {
	Name      string `json:"name"`
	MTU       int    `json:"mtu"`
	SpeedMbps int    `json:"speedMbps"`
	Up        bool   `json:"up"`
	Kind      string `json:"kind"`
}
type Advice struct {
	DE    string `json:"de"`
	EN    string `json:"en"`
	Level string `json:"level"`
}
type Report struct {
	OS           string    `json:"os"`
	Desktop      string    `json:"desktop"`
	CPU          string    `json:"cpu"`
	GPU          string    `json:"gpu"`
	Architecture string    `json:"architecture"`
	Threads      int       `json:"threads"`
	MemoryMiB    uint64    `json:"memoryMiB"`
	AvailableMiB uint64    `json:"availableMiB"`
	FreeMiB      uint64    `json:"freeMiB"`
	DiskMiB      uint64    `json:"diskMiB"`
	UptimeSec    uint64    `json:"uptimeSec"`
	Adapters     []Adapter `json:"adapters"`
	Advice       []Advice  `json:"advice"`
}

func Scan(ctx context.Context) Report {
	ctx, cancel := context.WithTimeout(ctx, 4*time.Second)
	defer cancel()
	r := Report{OS: runtime.GOOS, Architecture: runtime.GOARCH, Threads: runtime.NumCPU(), Adapters: []Adapter{}, Advice: []Advice{}}
	collect(ctx, &r)
	if ctx.Err() == nil {
		if interfaces, err := net.Interfaces(); err == nil {
			for _, n := range interfaces {
				if n.Flags&net.FlagLoopback != 0 {
					continue
				}
				r.Adapters = append(r.Adapters, Adapter{Name: n.Name, MTU: n.MTU, Up: n.Flags&net.FlagUp != 0, Kind: adapterKind(n.Name), SpeedMbps: adapterSpeed(n.Name)})
			}
		}
	}
	addAdvice(&r)
	return r
}
func adapterKind(name string) string {
	n := strings.ToLower(name)
	switch {
	case strings.HasPrefix(n, "wl") || strings.HasPrefix(n, "wifi"):
		return "wifi"
	case strings.HasPrefix(n, "en") || strings.HasPrefix(n, "eth"):
		return "ethernet"
	case strings.HasPrefix(n, "utun") || strings.HasPrefix(n, "tun") || strings.HasPrefix(n, "wg") || strings.HasPrefix(n, "veth") || strings.HasPrefix(n, "docker") || strings.HasPrefix(n, "br-"):
		return "virtual"
	default:
		return "unknown"
	}
}
func addAdvice(r *Report) {
	if r.MemoryMiB > 0 && r.AvailableMiB > 0 && r.AvailableMiB < r.MemoryMiB/10 {
		r.Advice = append(r.Advice, Advice{DE: "Wenig verfügbarer Arbeitsspeicher. Große Anwendungen und Auslagerung prüfen.", EN: "Available memory is low. Check large applications and swapping.", Level: "warn"})
	}
	if r.DiskMiB > 0 && r.FreeMiB > 0 && r.FreeMiB < r.DiskMiB/10 {
		r.Advice = append(r.Advice, Advice{DE: "Wenig freier Speicher auf dem Systemlaufwerk. Belegung vor Updates prüfen.", EN: "The system volume has little free space. Check usage before updates.", Level: "warn"})
	}
	active := false
	for _, a := range r.Adapters {
		if a.Up && a.Kind != "virtual" {
			active = true
			break
		}
	}
	if len(r.Adapters) > 0 && !active {
		r.Advice = append(r.Advice, Advice{DE: "Kein aktiver physischer Adapter erkannt. Verbindung und Adapterstatus prüfen.", EN: "No active physical adapter detected. Check the connection and adapter status.", Level: "info"})
	}
	r.Advice = append(r.Advice, Advice{DE: "Linkdaten sind Momentaufnahmen. Wirkung von Änderungen einzeln und unter gleichen Bedingungen messen.", EN: "Link information is a snapshot. Measure changes individually under comparable conditions.", Level: "info"})
}
