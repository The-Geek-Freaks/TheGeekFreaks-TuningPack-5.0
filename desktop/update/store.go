package update

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"regexp"
	"runtime"
	"time"
)

// All paths in receipts are generated locally. A receipt can choose a slot,
// never a command, working directory or application URL.
type receipt struct {
	Slot  string `json:"slot"`
	Proof string `json:"proof"`
}
type record struct {
	Active   receipt `json:"active"`
	Previous receipt `json:"previous"`
}
type Target struct {
	Path    string `json:"path"`
	Version string `json:"version"`
}

var slotPattern = regexp.MustCompile(`^slot-[0-9a-f]{24}$`)

func (m *Manager) ensure() error {
	dir := m.base
	// Refuse redirected application, update and platform folders.
	for _, name := range []string{filepath.Dir(filepath.Dir(dir)), filepath.Dir(dir), dir} {
		info, err := os.Lstat(name)
		if os.IsNotExist(err) {
			if err = os.Mkdir(name, 0700); err != nil && !os.IsExist(err) {
				return ErrStorage
			}
			info, err = os.Lstat(name)
		}
		if err != nil || !info.IsDir() || (runtime.GOOS != "windows" && info.Mode().Perm()&0077 != 0) {
			return ErrStorage
		}
	}
	return nil
}
func (m *Manager) read(name string, v any) error {
	p := filepath.Join(m.base, name)
	info, err := os.Lstat(p)
	if err != nil {
		return err
	}
	if !info.Mode().IsRegular() || info.Size() > 2*maxNote+1024 {
		return ErrStorage
	}
	b, err := os.ReadFile(p)
	if err != nil || json.Unmarshal(b, v) != nil {
		return ErrStorage
	}
	return nil
}

func (m *Manager) save(name string, v any) error {
	if err := m.ensure(); err != nil {
		return err
	}
	f, err := os.CreateTemp(m.base, ".save-")
	if err != nil {
		return ErrStorage
	}
	defer os.Remove(f.Name())
	err = json.NewEncoder(f).Encode(v)
	if err == nil {
		err = f.Sync()
	}
	if e := f.Close(); err != nil || e != nil {
		return ErrStorage
	}
	if err = os.Rename(f.Name(), filepath.Join(m.base, name)); err != nil {
		return ErrStorage
	}
	return nil
}

// Suppression is bounded even when the clock is moved back. Manual checks
// never consult the reminder.
type reminder struct {
	Last  int64  `json:"last"`
	Later string `json:"later"`
	Until int64  `json:"until"`
}

func (m *Manager) Later(id string) error {
	if !hashPattern.MatchString(id) {
		return ErrProof
	}
	now := time.Now()
	return m.save("check.json", reminder{Last: now.Unix(), Later: id, Until: now.Add(24 * time.Hour).Unix()})
}
func (m *Manager) Auto(ctx context.Context) (Offer, error) {
	now := time.Now()
	var r reminder
	_ = m.read("check.json", &r)
	since := now.Sub(time.Unix(r.Last, 0))
	if since >= 0 && since < 12*time.Hour {
		return Offer{Current: m.current}, nil
	}
	o, err := m.Check(ctx)
	if err != nil {
		return Offer{}, err
	}
	r.Last = now.Unix()
	if err = m.save("check.json", r); err != nil {
		return Offer{}, err
	}
	if until := time.Unix(r.Until, 0).Sub(now); o.ID == r.Later && until > 0 && until <= 24*time.Hour {
		o.Available = false
	}
	return o, nil
}
func (m *Manager) target(ctx context.Context, r receipt) (Target, error) {
	var empty Target
	if !slotPattern.MatchString(r.Slot) {
		return empty, ErrProof
	}
	manifest, err := verify(r.Proof, m.key)
	if err != nil {
		return empty, err
	}
	if cmp, err := Compare(manifest.Version, m.current); err != nil || cmp <= 0 {
		return empty, ErrChanged
	}
	name, err := packageName(manifest.Version, m.platform, m.arch)
	if err != nil {
		return empty, err
	}
	d := filepath.Join(m.base, r.Slot)
	info, err := os.Lstat(d)
	if err != nil || !info.IsDir() {
		return empty, ErrPackage
	}
	for _, a := range manifest.Assets {
		if a.Name == name {
			if err = m.packageTree(ctx, d, updatePlan{manifest: manifest, asset: a}, false); err != nil {
				return empty, err
			}
			return Target{Path: filepath.Join(d, "files", filepath.FromSlash(m.entry(manifest.Version))), Version: manifest.Version}, nil
		}
	}
	return empty, ErrPackage
}

// Resolve revalidates the signed payload offline on every forwarded launch.
// A corrupt newest slot must not prevent starting a known good older build.
func (m *Manager) Resolve(ctx context.Context) (Target, error) {
	var state record
	if err := m.read("active.json", &state); os.IsNotExist(err) {
		return Target{}, nil
	} else if err != nil {
		return Target{}, ErrStorage
	}
	if err := m.ensure(); err != nil {
		return Target{}, err
	}
	t, err := m.target(ctx, state.Active)
	if err == nil || errors.Is(err, ErrChanged) {
		return t, nil
	}
	if state.Previous.Slot != "" {
		if prev, e := m.target(ctx, state.Previous); e == nil {
			return prev, nil
		}
	}
	return Target{}, err
}

// Start waits for an application-level readiness acknowledgement and then
// calls commit. The installer restores the old pointer if the final
// activation handshake fails. A pending candidate may not mutate user data.
type Starter func(context.Context, Target, func() error) error

func (m *Manager) Install(ctx context.Context, id string, report Progress, start Starter) error {
	if !hashPattern.MatchString(id) || start == nil {
		return ErrChanged
	}
	p, err := m.inspect(ctx)
	if err != nil {
		return err
	}
	if !p.offer.Available || p.offer.ID != id {
		return ErrChanged
	}
	if err = m.ensure(); err != nil {
		return err
	}
	var old record
	err = m.read("active.json", &old)
	hadOld := err == nil
	if err != nil && !os.IsNotExist(err) {
		return ErrStorage
	}
	if hadOld {
		if installed, e := verify(old.Active.Proof, m.key); e == nil {
			if cmp, _ := Compare(p.manifest.Version, installed.Version); cmp < 0 {
				return ErrChanged
			}
		}
	}
	var b [12]byte
	rand.Read(b[:])
	slot := "slot-" + hex.EncodeToString(b[:])
	dir := filepath.Join(m.base, slot)
	if os.Mkdir(dir, 0700) != nil {
		return ErrStorage
	}
	keep := false
	defer func() {
		if !keep {
			_ = os.RemoveAll(dir)
		}
	}()
	if err = m.download(ctx, p, filepath.Join(dir, "download"), report); err != nil {
		return err
	}
	if report != nil {
		report("verify", p.asset.Size, p.asset.Size)
	}
	if err = m.packageTree(ctx, dir, p, true); err != nil {
		return err
	}
	next := record{Active: receipt{slot, p.proof}, Previous: old.Active}
	t, err := m.target(ctx, next.Active)
	if err != nil {
		return err
	}
	if err = ctx.Err(); err != nil {
		return err
	}
	if report != nil {
		report("start", p.asset.Size, p.asset.Size)
	}
	committed := false
	commit := func() error {
		if committed {
			return ErrBusy
		}
		if err := ctx.Err(); err != nil {
			return err
		}
		var check record
		e := m.read("active.json", &check)
		if (hadOld && (e != nil || check != old)) || (!hadOld && !os.IsNotExist(e)) {
			return ErrChanged
		}
		if e = m.save("active.json", next); e != nil {
			return e
		}
		committed = true
		return nil
	}
	err = start(ctx, t, commit)
	if !committed {
		if err == nil {
			return ErrStart
		}
		return err
	}
	if err != nil {
		if hadOld {
			err = m.save("active.json", old)
		} else {
			err = os.Remove(filepath.Join(m.base, "active.json"))
		}
		if err != nil {
			keep = true
			return ErrStorage
		}
		return ErrStart
	}
	keep = true
	return nil
}
