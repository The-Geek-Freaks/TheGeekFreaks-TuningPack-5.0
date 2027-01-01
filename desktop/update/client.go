package update

import (
	"context"
	"crypto/ed25519"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

// An offer is bound to the reviewed release, not to an arbitrary URL or path
// supplied by the UI. Re-fetch the release before every installation.
type Offer struct {
	Version   string `json:"version"`
	Current   string `json:"current"`
	Available bool   `json:"available"`
	ID        string `json:"id"`
	Size      int64  `json:"size"`
	DE        string `json:"de"`
	EN        string `json:"en"`
	Commit    string `json:"commit"`
	Asset     string `json:"asset"`
	Digest    string `json:"digest"`
}
type updatePlan struct {
	offer    Offer
	manifest Manifest
	asset    Asset
	proof    string
}

type Manager struct {
	base, platform, arch, current string
	client                        *http.Client
	key                           ed25519.PublicKey
}

func New() (*Manager, error) {
	var dir string
	var err error
	if runtime.GOOS == "windows" {
		dir, err = os.UserCacheDir()
	} else {
		dir, err = os.UserConfigDir()
	}
	if err != nil || !filepath.IsAbs(dir) {
		return nil, ErrStorage
	}
	return newManager(filepath.Join(dir, "TGF5", "updates-v1", runtime.GOOS+"-"+runtime.GOARCH)), nil
}
func newManager(path string) *Manager {
	return &Manager{base: path, platform: runtime.GOOS, arch: runtime.GOARCH, current: Version,
		key: pinnedKey(), client: &http.Client{Timeout: 4 * time.Minute, CheckRedirect: checkRedirect}}
}
func checkRedirect(req *http.Request, via []*http.Request) error {
	u := req.URL
	if len(via) == 0 || len(via) > 3 || via[0].URL.Host != "github.com" || u.Scheme != "https" || u.User != nil || u.Opaque != "" ||
		(u.Host != "release-assets.githubusercontent.com" && u.Host != "objects.githubusercontent.com") {
		return ErrNetwork
	}
	return nil
}

func (m *Manager) fetch(ctx context.Context, url string, jsonAPI bool) (*http.Response, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return nil, ErrNetwork
	}
	req.Header.Set("User-Agent", "TGF-Tuning-Pack/"+m.current)
	req.Header.Set("Accept-Encoding", "identity")
	if jsonAPI {
		req.Header.Set("Accept", "application/vnd.github+json")
		req.Header.Set("X-GitHub-Api-Version", "2022-11-28")
	}
	resp, err := m.client.Do(req)
	if err != nil {
		if ctx.Err() != nil {
			return nil, ctx.Err()
		}
		return nil, ErrNetwork
	}
	if resp.StatusCode != http.StatusOK {
		resp.Body.Close()
		return nil, fmt.Errorf("%w (%d)", ErrNetwork, resp.StatusCode)
	}
	return resp, nil
}

func (m *Manager) inspect(ctx context.Context) (updatePlan, error) {
	limited, cancel := context.WithTimeout(ctx, 18*time.Second)
	defer cancel()
	var plan updatePlan
	resp, err := m.fetch(limited, latest, true)
	if err != nil {
		return plan, err
	}
	defer resp.Body.Close()
	data, err := io.ReadAll(io.LimitReader(resp.Body, (1<<20)+1))
	if err != nil {
		return plan, ErrNetwork
	}
	var release release
	if len(data) > 1<<20 || json.Unmarshal(data, &release) != nil || release.Draft || release.Pre || !strings.HasPrefix(release.Tag, "v") {
		return plan, ErrProof
	}
	version := release.Tag[1:]
	cmp, err := Compare(version, m.current)
	if err != nil {
		return plan, err
	}
	plan.offer = Offer{Current: m.current, Version: version}
	// Versions that predate the signed release protocol cannot be installed.
	if cmp < 0 || (cmp == 0 && !strings.Contains(release.Body, prefix)) {
		return plan, nil
	}
	mn, proof, err := release.authenticated(m.key)
	if err != nil {
		return plan, err
	}
	name, err := packageName(version, m.platform, m.arch)
	if err != nil {
		return plan, err
	}
	for _, a := range mn.Assets {
		if a.Name == name {
			id := sha256.Sum256([]byte(proof))
			return updatePlan{offer: Offer{Version: version, Current: m.current, Available: cmp > 0, ID: hex.EncodeToString(id[:]), Size: a.Size, DE: mn.DE, EN: mn.EN, Commit: mn.Commit, Asset: name, Digest: a.Digest}, manifest: mn, asset: a, proof: proof}, nil
		}
	}
	return plan, ErrPackage
}

func (m *Manager) Check(ctx context.Context) (Offer, error) {
	p, err := m.inspect(ctx)
	return p.offer, err
}

type Progress func(phase string, received, total int64)
type counter struct {
	done, total int64
	progress    Progress
	last        time.Time
}

func (c *counter) Write(b []byte) (int, error) {
	c.done += int64(len(b))
	if c.progress != nil && (c.done == c.total || time.Since(c.last) >= 200*time.Millisecond) {
		c.progress("download", c.done, c.total)
		c.last = time.Now()
	}
	return len(b), nil
}
func (m *Manager) download(ctx context.Context, p updatePlan, path string, progress Progress) error {
	if progress != nil {
		progress("download", 0, p.asset.Size)
	}
	resp, err := m.fetch(ctx, downloadURL(p.manifest.Version, p.asset.Name), false)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.ContentLength >= 0 && resp.ContentLength != p.asset.Size {
		return ErrPackage
	}
	tmp, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return ErrStorage
	}
	h := sha256.New()
	count := &counter{total: p.asset.Size, progress: progress}
	n, err := io.Copy(io.MultiWriter(tmp, h, count), io.LimitReader(resp.Body, p.asset.Size+1))
	if err == nil {
		err = tmp.Sync()
	}
	closeErr := tmp.Close()
	if ctx.Err() != nil {
		return ctx.Err()
	}
	if err != nil || closeErr != nil {
		return ErrStorage
	}
	if n != p.asset.Size || "sha256:"+hex.EncodeToString(h.Sum(nil)) != p.asset.Digest {
		return ErrPackage
	}
	return nil
}

func Code(err error) string {
	switch {
	case err == nil:
		return "ok"
	case errors.Is(err, context.Canceled):
		return "cancelled"
	case errors.Is(err, ErrProof):
		return "proof"
	case errors.Is(err, ErrPackage):
		return "package"
	case errors.Is(err, ErrStart):
		return "start"
	case errors.Is(err, ErrBusy):
		return "busy"
	case errors.Is(err, ErrChanged):
		return "changed"
	case errors.Is(err, ErrNetwork) || errors.Is(err, context.DeadlineExceeded):
		return "network"
	default:
		return "storage"
	}
}
