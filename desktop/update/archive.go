package update

import (
	"archive/tar"
	"archive/zip"
	"bytes"
	"compress/gzip"
	"context"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"io"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"runtime"
	"strings"
	"unicode"
)

const maxExpanded = 384 << 20

func (m *Manager) entry(version string) string {
	switch m.platform {
	case "windows":
		return "TGF-Tuning-Pack-" + version + "/TGF5.exe"
	case "linux":
		return "TGF-Tuning-Pack-" + version + "-Linux-" + m.arch + "/tgf5"
	default:
		return "TGF Tuning Pack " + version + ".app/Contents/MacOS/tgf5"
	}
}
func (m *Manager) required(version string) (map[string]bool, string) {
	exe := m.entry(version)
	dir := path.Dir(exe) + "/"
	need := map[string]bool{exe: true}
	source := dir + "README.md"
	switch m.platform {
	case "windows":
		source = dir + "src/build-source.txt"
		for _, n := range []string{"src/launcher.ps1", "src/modules.json", "src/gui/Shell.xaml", "src/core/TGF5.Update.exe", "src/core/TGF5.Native.dll", "src/core/TGF5.GpuBench.exe", "src/core/TGF5.RenderBench.exe"} {
			need[dir+n] = true
		}
	case "darwin":
		source = "README.md"
		need[path.Dir(path.Dir(exe))+"/Info.plist"] = true
		need[path.Dir(path.Dir(exe))+"/_CodeSignature/CodeResources"] = true
		need[dir+"tgf5-view"] = true
	case "linux":
		need[dir+"tgf5-view"] = true
	}
	need[source] = true
	return need, source
}

func safeName(n string) bool {
	if n == "." || !fs.ValidPath(n) || len(n) > 216 || strings.ContainsAny(n, "\\:<>\"|?*") || strings.IndexFunc(n, unicode.IsControl) >= 0 {
		return false
	}
	parts := strings.Split(n, "/")
	if len(parts) > 24 {
		return false
	}
	for _, part := range parts {
		if strings.TrimRight(part, ". ") != part {
			return false
		}
		stem, _, _ := strings.Cut(strings.ToUpper(part), ".")
		if stem == "CON" || stem == "PRN" || stem == "NUL" || stem == "AUX" ||
			(len(stem) == 4 && (strings.HasPrefix(stem, "COM") || strings.HasPrefix(stem, "LPT")) && stem[3] >= '0' && stem[3] <= '9') {
			return false
		}
	}
	return true
}

type unpacker struct {
	manager     *Manager
	plan        updatePlan
	root        *os.Root
	create      bool
	size        int64
	names       map[string]bool
	files, need map[string]bool
	source      string
	ctx         context.Context
}

func (u *unpacker) folder(n string) error {
	dir := ""
	for _, element := range strings.Split(n, "/") {
		dir = filepath.Join(dir, element)
		info, err := u.root.Lstat(dir)
		if os.IsNotExist(err) && u.create {
			if u.root.Mkdir(dir, 0700) != nil {
				return ErrStorage
			}
			info, err = u.root.Lstat(dir)
		}
		if err != nil || !info.IsDir() {
			return ErrPackage
		}
	}
	return nil
}

// readFile handles both extraction and later offline verification. Re-read the
// *signed archive*, never trust a separate writable file list on a restart.
func (u *unpacker) readFile(name string, mode fs.FileMode, size int64, r io.Reader) error {
	if err := u.ctx.Err(); err != nil {
		return err
	}
	n := strings.TrimSuffix(name, "/")
	low := strings.ToLower(n)
	if !safeName(n) || u.names[low] || len(u.names) >= 4096 || size < 0 || size > 64<<20 || u.size+size > maxExpanded {
		return ErrPackage
	}
	u.names[low] = true
	platform, version := u.manager.platform, u.plan.manifest.Version
	exe := u.manager.entry(version)
	base, _, _ := strings.Cut(exe, "/")
	if n != base && !strings.HasPrefix(n, base+"/") &&
		!(platform == "darwin" && (n == "LICENSE" || n == "NOTICE" || n == "README.md" || n == "vm" || n == "vm/README.md" || n == "vm/versions-5.0.csv")) {
		return ErrPackage
	}
	if mode.IsDir() {
		if size != 0 {
			return ErrPackage
		}
		return u.folder(n)
	}
	if !mode.IsRegular() || n != name {
		return ErrPackage
	}
	u.size += size
	if parent := path.Dir(n); parent != "." {
		if err := u.folder(parent); err != nil {
			return err
		}
	}
	data, err := io.ReadAll(io.LimitReader(r, size+1))
	if err != nil || int64(len(data)) != size {
		return ErrPackage
	}
	if u.need[n] && size == 0 {
		return ErrPackage
	}
	if n == u.source {
		commit := u.plan.manifest.Commit
		if platform == "windows" {
			if strings.TrimSpace(string(data)) != commit {
				return ErrPackage
			}
		} else if !bytes.HasSuffix(bytes.TrimSpace(data), []byte("Source commit · "+commit)) {
			return ErrPackage
		}
	}
	perm := fs.FileMode(0600)
	if n == exe || (platform != "windows" && n == exe+"-view") {
		if !u.manager.executableHeader(data) {
			return ErrPackage
		}
		perm = 0700
	}
	dest := filepath.FromSlash(n)
	if u.create {
		f, err := u.root.OpenFile(dest, os.O_EXCL|os.O_CREATE|os.O_WRONLY, perm)
		if err != nil {
			return ErrStorage
		}
		_, err = f.Write(data)
		if e := f.Close(); err != nil || e != nil {
			return ErrStorage
		}
	} else {
		info, err := u.root.Lstat(dest)
		if err != nil || !info.Mode().IsRegular() || info.Size() != size || (runtime.GOOS != "windows" && perm == 0700 && info.Mode().Perm()&0100 == 0) {
			return ErrPackage
		}
		f, err := u.root.Open(dest)
		if err != nil {
			return ErrPackage
		}
		h := sha256.New()
		count, err := io.Copy(h, io.LimitReader(f, size+1))
		f.Close()
		got := sha256.Sum256(data)
		if err != nil || count != size || !bytes.Equal(got[:], h.Sum(nil)) {
			return ErrPackage
		}
	}
	delete(u.need, n)
	u.files[n] = true
	return nil
}

func (m *Manager) executableHeader(b []byte) bool {
	if len(b) < 64 {
		return false
	}
	switch m.platform {
	case "windows":
		off := int64(binary.LittleEndian.Uint32(b[60:]))
		return string(b[:2]) == "MZ" && off+6 <= int64(len(b)) && string(b[off:off+4]) == "PE\x00\x00" && binary.LittleEndian.Uint16(b[off+4:]) == 0x8664
	case "linux":
		machine := binary.LittleEndian.Uint16(b[18:])
		return string(b[:4]) == "\x7fELF" && b[4] == 2 && b[5] == 1 && ((m.arch == "amd64" && machine == 62) || (m.arch == "arm64" && machine == 183))
	case "darwin":
		cpu := binary.LittleEndian.Uint32(b[4:])
		return binary.LittleEndian.Uint32(b) == 0xfeedfacf && ((m.arch == "amd64" && cpu == 0x01000007) || (m.arch == "arm64" && cpu == 0x0100000c))
	}
	return false
}

func (u *unpacker) zip(f *os.File) error {
	z, err := zip.NewReader(f, u.plan.asset.Size)
	if err != nil || len(z.File) > 4096 {
		return ErrPackage
	}
	for _, e := range z.File {
		if e.UncompressedSize64 > 64<<20 {
			return ErrPackage
		}
		rd, err := e.Open()
		if err != nil {
			return ErrPackage
		}
		err = u.readFile(e.Name, e.Mode(), int64(e.UncompressedSize64), rd)
		rd.Close()
		if err != nil {
			return err
		}
	}
	return nil
}
func (u *unpacker) tgz(f *os.File) error {
	if _, err := f.Seek(0, 0); err != nil {
		return ErrPackage
	}
	gz, err := gzip.NewReader(f)
	if err != nil {
		return ErrPackage
	}
	defer gz.Close()
	bounded := io.LimitReader(gz, maxExpanded+8<<20)
	tr := tar.NewReader(bounded)
	for {
		h, err := tr.Next()
		if err == io.EOF {
			break
		}
		if err != nil || (h.Typeflag != tar.TypeReg && h.Typeflag != tar.TypeDir) {
			return ErrPackage
		}
		if err = u.readFile(h.Name, h.FileInfo().Mode(), h.Size, tr); err != nil {
			return err
		}
	}
	if _, err = io.Copy(io.Discard, bounded); err != nil {
		return ErrPackage
	}
	return nil
}

func (m *Manager) packageTree(ctx context.Context, folder string, p updatePlan, create bool) error {
	archive := filepath.Join(folder, "download")
	info, err := os.Lstat(archive)
	if err != nil || !info.Mode().IsRegular() || info.Size() != p.asset.Size {
		return ErrPackage
	}
	f, err := os.Open(archive)
	if err != nil {
		return ErrStorage
	}
	defer f.Close()
	sha := sha256.New()
	n, err := io.Copy(sha, io.LimitReader(f, p.asset.Size+1))
	if err != nil || n != p.asset.Size || "sha256:"+hex.EncodeToString(sha.Sum(nil)) != p.asset.Digest {
		return ErrPackage
	}
	tree := filepath.Join(folder, "files")
	if create && os.Mkdir(tree, 0700) != nil {
		return ErrStorage
	}
	info, err = os.Lstat(tree)
	if err != nil || !info.IsDir() {
		return ErrPackage
	}
	root, err := os.OpenRoot(tree)
	if err != nil {
		return ErrStorage
	}
	defer root.Close()
	need, source := m.required(p.manifest.Version)
	u := &unpacker{manager: m, plan: p, root: root, create: create, names: map[string]bool{}, files: map[string]bool{}, need: need, source: source, ctx: ctx}
	if m.platform == "linux" {
		err = u.tgz(f)
	} else {
		err = u.zip(f)
	}
	if err != nil {
		return err
	}
	if len(u.need) != 0 {
		return ErrPackage
	}
	return filepath.WalkDir(tree, func(name string, d fs.DirEntry, err error) error {
		if err != nil {
			return ErrPackage
		}
		if d.IsDir() {
			return nil
		}
		rel, err := filepath.Rel(tree, name)
		if err != nil || !d.Type().IsRegular() || !u.files[filepath.ToSlash(rel)] {
			return ErrPackage
		}
		return ctx.Err()
	})
}
