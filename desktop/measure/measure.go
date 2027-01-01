// Package measure provides explicitly invoked, short local measurements.
package measure

import (
	"compress/gzip"
	"context"
	"errors"
	"fmt"
	"io"
	"math"
	"net"
	"os"
	"sort"
	"time"
)

type Result struct {
	Name        string  `json:"name"`
	Value       float64 `json:"value"`
	P95         float64 `json:"p95"`
	Unit        string  `json:"unit"`
	Samples     int     `json:"samples"`
	Failed      int     `json:"failed"`
	LowerBetter bool    `json:"lowerBetter"`
}

type dnsTarget struct {
	name    string
	servers []string
}

var dnsTargets = []dnsTarget{
	{"System", []string{""}},
	{"Cloudflare", []string{"1.1.1.1:53", "1.0.0.1:53"}},
	{"Google", []string{"8.8.8.8:53", "8.8.4.4:53"}},
	{"Quad9 unfiltered", []string{"9.9.9.10:53", "149.112.112.10:53"}},
	{"Cloudflare family", []string{"1.1.1.3:53", "1.0.0.3:53"}},
	{"CleanBrowsing family", []string{"185.228.168.168:53", "185.228.169.168:53"}},
}
var dnsDomains = []string{"example.com.", "cloudflare.com.", "wikipedia.org."}

// Run starts the selected test only when explicitly called. DNS sends plaintext
// queries to the listed resolvers; the system resolver uses OS configuration.
func Run(ctx context.Context, kind string) ([]Result, error) {
	if ctx == nil {
		return nil, errors.New("nil context")
	}
	switch kind {
	case "cpu":
		return cpu(ctx)
	case "memory":
		return memory(ctx)
	case "disk":
		return disk(ctx)
	case "dns":
		return dns(ctx, dnsLookup)
	default:
		return nil, fmt.Errorf("unknown measurement kind %q", kind)
	}
}

func summary(name, unit string, values []float64, failed int, lower bool) Result {
	sorted := append([]float64(nil), values...)
	sort.Float64s(sorted)
	r := Result{Name: name, Unit: unit, Samples: len(sorted), Failed: failed, LowerBetter: lower}
	if len(sorted) == 0 {
		return r
	}
	mid := len(sorted) / 2
	r.Value = sorted[mid]
	if len(sorted)%2 == 0 {
		r.Value = (sorted[mid-1] + sorted[mid]) / 2
	}
	r.P95 = sorted[int(math.Ceil(float64(len(sorted))*.95))-1]
	return r
}

func cpu(ctx context.Context) ([]Result, error) {
	const size = 4 << 20
	data := make([]byte, size)
	for i := range data {
		data[i] = byte((i/17 + i/8192) % 251)
	}
	values := make([]float64, 0, 3)
	for i := 0; i < 3; i++ {
		if err := ctx.Err(); err != nil {
			return nil, err
		}
		start := time.Now()
		writer, err := gzip.NewWriterLevel(io.Discard, gzip.BestSpeed)
		if err != nil {
			return nil, err
		}
		if _, err = writer.Write(data); err != nil {
			return nil, err
		}
		if err = writer.Close(); err != nil {
			return nil, err
		}
		seconds := time.Since(start).Seconds()
		if seconds <= 0 {
			return nil, errors.New("clock resolution insufficient")
		}
		values = append(values, float64(size)/1048576/seconds)
	}
	return []Result{summary("CPU compression", "MiB/s", values, 0, false)}, nil
}

func memory(ctx context.Context) ([]Result, error) {
	const size = 32 << 20
	src := make([]byte, size)
	dst := make([]byte, size)
	for i := 0; i < size; i += 4096 {
		src[i] = byte(i >> 12)
	}
	values := make([]float64, 0, 4)
	for i := 0; i < 4; i++ {
		if err := ctx.Err(); err != nil {
			return nil, err
		}
		start := time.Now()
		copy(dst, src)
		elapsed := time.Since(start).Seconds()
		if elapsed <= 0 {
			return nil, errors.New("clock resolution insufficient")
		}
		values = append(values, float64(size)/1048576/elapsed)
	}
	// Check one byte per page outside the timed section.
	for i := 0; i < size; i += 4096 {
		if dst[i] != src[i] {
			return nil, errors.New("memory copy verification failed")
		}
	}
	return []Result{summary("Memory copy", "MiB/s", values, 0, false)}, nil
}

func disk(ctx context.Context) ([]Result, error) {
	const size = 8 << 20
	f, err := os.CreateTemp("", "tgf5-disk-*")
	if err != nil {
		return nil, err
	}
	defer os.Remove(f.Name())
	defer f.Close()
	data := make([]byte, size)
	for i := range data {
		data[i] = byte((i*37 + i/4096) % 251)
	}
	values := make([]float64, 0, 3)
	for i := 0; i < 3; i++ {
		if err = ctx.Err(); err != nil {
			return nil, err
		}
		if err = f.Truncate(0); err != nil {
			return nil, err
		}
		if _, err = f.Seek(0, 0); err != nil {
			return nil, err
		}
		start := time.Now()
		n, err := f.Write(data)
		if err != nil {
			return nil, err
		}
		if n != len(data) {
			return nil, io.ErrShortWrite
		}
		if err = f.Sync(); err != nil {
			return nil, err
		}
		elapsed := time.Since(start).Seconds()
		if elapsed <= 0 {
			return nil, errors.New("clock resolution insufficient")
		}
		values = append(values, float64(size)/1048576/elapsed)
	}
	if err = f.Close(); err != nil {
		return nil, err
	}
	return []Result{summary("Temporary disk write and sync", "MiB/s", values, 0, false)}, nil
}

type lookupFunc func(context.Context, string, string) error

func dnsLookup(ctx context.Context, server, domain string) error {
	var resolver *net.Resolver
	if server == "" {
		resolver = net.DefaultResolver
	} else {
		resolver = &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, network, _ string) (net.Conn, error) {
			var dialer net.Dialer
			return dialer.DialContext(ctx, network, server)
		}}
	}
	addresses, err := resolver.LookupHost(ctx, domain)
	if err != nil {
		return err
	}
	if len(addresses) == 0 {
		return errors.New("empty DNS answer")
	}
	return nil
}
func dns(ctx context.Context, lookup lookupFunc) ([]Result, error) {
	ctx, cancel := context.WithTimeout(ctx, 40*time.Second)
	defer cancel()
	results := make([]Result, 0, len(dnsTargets))
	for _, target := range dnsTargets {
		values := make([]float64, 0, len(dnsDomains))
		failed := 0
		for _, server := range target.servers {
			for _, domain := range dnsDomains {
				if err := ctx.Err(); err != nil {
					return results, err
				}
				query, cancelQuery := context.WithTimeout(ctx, 850*time.Millisecond)
				start := time.Now()
				err := lookup(query, server, domain)
				elapsed := float64(time.Since(start)) / float64(time.Millisecond)
				cancelQuery()
				if err != nil {
					failed++
				} else {
					values = append(values, elapsed)
				}
			}
		}
		results = append(results, summary(target.name, "ms", values, failed, true))
	}
	return results, nil
}
