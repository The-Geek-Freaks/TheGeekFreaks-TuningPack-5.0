// Package packages provides explicit, allowlisted desktop package actions.
package packages

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path"
	"regexp"
	"runtime"
	"strings"
	"time"
)

type Item struct {
	ID        string `json:"id"`
	Name      string `json:"name"`
	Category  string `json:"category"`
	Manager   string `json:"manager"`
	Package   string `json:"package"`
	Installed bool   `json:"installed"`
	Version   string `json:"version"`
}

// ErrUnchanged reports an update without a confirmed version change.
var ErrUnchanged = errors.New("package version is unchanged; update was not confirmed")

type definition struct{ id, name, category, apt, brew string }

// Fixed identifiers only: no caller-supplied command, option or package name.
var definitions = []definition{
	{"jq", "jq", "Developer", "jq", "jq"}, {"tree", "Tree", "Developer", "tree", "tree"}, {"sl", "SL", "Utilities", "sl", "sl"},
	{"git", "Git", "Developer", "git", "git"}, {"curl", "curl", "Network", "curl", "curl"}, {"wget", "Wget", "Network", "wget", "wget"},
	{"ripgrep", "ripgrep", "Developer", "ripgrep", "ripgrep"}, {"fd", "fd", "Developer", "fd-find", "fd"}, {"bat", "bat", "Developer", "bat", "bat"},
	{"fzf", "fzf", "Developer", "fzf", "fzf"}, {"tmux", "tmux", "Developer", "tmux", "tmux"}, {"htop", "htop", "Utilities", "htop", "htop"},
	{"btop", "btop", "Utilities", "btop", "btop"}, {"ncdu", "ncdu", "Utilities", "ncdu", "ncdu"}, {"rsync", "rsync", "Utilities", "rsync", "rsync"},
	{"ffmpeg", "FFmpeg", "Media", "ffmpeg", "ffmpeg"}, {"imagemagick", "ImageMagick", "Media", "imagemagick", "imagemagick"},
	{"yt-dlp", "yt-dlp", "Media", "yt-dlp", "yt-dlp"}, {"shellcheck", "ShellCheck", "Developer", "shellcheck", "shellcheck"},
	{"neovim", "Neovim", "Developer", "neovim", "neovim"}, {"vim", "Vim", "Developer", "vim", "vim"}, {"nano", "nano", "Developer", "nano", "nano"},
	{"make", "Make", "Developer", "make", "make"}, {"cmake", "CMake", "Developer", "cmake", "cmake"}, {"zstd", "Zstandard", "Utilities", "zstd", "zstd"},
	{"pandoc", "Pandoc", "Utilities", "pandoc", "pandoc"}, {"flac", "FLAC", "Media", "flac", "flac"},
	{"opus-tools", "Opus Tools", "Media", "opus-tools", "opus-tools"}, {"poppler", "Poppler", "Utilities", "poppler-utils", "poppler"},
	{"mtr", "MTR", "Network", "mtr-tiny", "mtr"}, {"iperf3", "iperf3", "Network", "iperf3", "iperf3"}, {"mediainfo", "MediaInfo", "Media", "mediainfo", "media-info"},
}
var packageOS = runtime.GOOS
var packageLookPath = exec.LookPath
var packageStat = os.Stat
var packageEUID = os.Geteuid
var packageGetenv = os.Getenv

type boundedOutput struct{ bytes.Buffer }

func (b *boundedOutput) Write(p []byte) (int, error) {
	if b.Len()+len(p) > 4*1024*1024 {
		return 0, errors.New("package manager output exceeds limit")
	}
	return b.Buffer.Write(p)
}

// packageRun is replaced by tests. It never invokes a shell.
var packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
	ctx, cancel := context.WithTimeout(ctx, 20*time.Minute)
	defer cancel()
	c := exec.CommandContext(ctx, exe, args...)
	c.Env = append(os.Environ(), env...)
	var out, stderr boundedOutput
	c.Stdout = &out
	c.Stderr = &stderr
	if err := c.Run(); err != nil {
		return "", err
	}
	return out.String(), nil
}

func manager() (string, string, error) {
	switch packageOS {
	case "linux":
		info, err := packageStat("/usr/bin/dpkg-query")
		if err != nil || !info.Mode().IsRegular() || info.Mode()&0111 == 0 {
			return "", "", errors.New("dpkg-query is unavailable")
		}
		return "apt", "/usr/bin/dpkg-query", nil
	case "darwin":
		brew, err := packageLookPath("brew")
		if err == nil && path.IsAbs(brew) {
			return "brew", brew, nil
		}
		// GUI-launched macOS apps often have a minimal PATH.
		for _, candidate := range []string{"/opt/homebrew/bin/brew", "/usr/local/bin/brew"} {
			info, statErr := packageStat(candidate)
			if statErr == nil && info.Mode().IsRegular() && info.Mode()&0111 != 0 {
				return "brew", candidate, nil
			}
		}
		return "", "", errors.New("Homebrew is unavailable")
	default:
		return "", "", errors.New("package management is not supported on this platform")
	}
}

var brewEnv = []string{"HOMEBREW_NO_AUTO_UPDATE=1", "HOMEBREW_NO_INSTALL_CLEANUP=1", "HOMEBREW_NO_AUTOREMOVE=1", "HOMEBREW_NO_INSTALL_UPGRADE=1", "HOMEBREW_NO_ANALYTICS=1", "NONINTERACTIVE=1"}

type inventoryItem struct {
	installed bool
	version   string
}

func inventory(ctx context.Context, mgr, exe string) (map[string]inventoryItem, error) {
	var out string
	var err error
	if mgr == "apt" {
		out, err = packageRun(ctx, exe, nil, "-W", "-f=${binary:Package}\\t${db:Status-Abbrev}\\t${Version}\\n")
	} else {
		out, err = packageRun(ctx, exe, brewEnv, "list", "--formula", "--versions")
	}
	if err != nil {
		return nil, fmt.Errorf("package inventory unavailable: %w", err)
	}
	result := make(map[string]inventoryItem)
	for _, line := range strings.Split(out, "\n") {
		line = strings.TrimSuffix(line, "\r")
		if line == "" {
			continue
		}
		if mgr == "apt" {
			parts := strings.Split(line, "\t")
			if len(parts) != 3 || len(parts[1]) != 3 {
				return nil, errors.New("invalid dpkg inventory output")
			}
			name := strings.SplitN(parts[0], ":", 2)[0]
			status := parts[1]
			known := false
			for _, d := range definitions {
				if d.apt == name {
					known = true
					break
				}
			}
			if known && status != "ii " && status != "hi " && status != "rc " && status != "un " && status != "pn " {
				return nil, fmt.Errorf("package %s has an incomplete or ambiguous dpkg state", name)
			}
			if status == "ii " || status == "hi " {
				if previous, ok := result[name]; ok && previous.version != parts[2] {
					return nil, fmt.Errorf("multiple installed versions for %s", name)
				}
				result[name] = inventoryItem{true, parts[2]}
			}
		} else {
			fields := strings.Fields(line)
			if len(fields) < 2 {
				return nil, errors.New("invalid Homebrew inventory output")
			}
			result[fields[0]] = inventoryItem{true, strings.Join(fields[1:], " ")}
		}
	}
	return result, nil
}
func Catalog(ctx context.Context) ([]Item, error) {
	mgr, exe, err := manager()
	if err != nil {
		return nil, err
	}
	installed, err := inventory(ctx, mgr, exe)
	if err != nil {
		return nil, err
	}
	out := make([]Item, 0, len(definitions))
	for _, d := range definitions {
		pkg := d.apt
		if mgr == "brew" {
			pkg = d.brew
		}
		out = append(out, Item{ID: d.id, Name: d.name, Category: d.category, Manager: mgr, Package: pkg, Installed: installed[pkg].installed, Version: installed[pkg].version})
	}
	return out, nil
}

var brewName = regexp.MustCompile(`^[a-z0-9][a-z0-9@+_.-]*$`)

func brewCoreName(v string) (string, error) {
	if strings.HasPrefix(v, "homebrew/core/") {
		v = strings.TrimPrefix(v, "homebrew/core/")
	}
	if !brewName.MatchString(v) {
		return "", errors.New("unsupported Homebrew dependency identity")
	}
	return v, nil
}
func requireNoBrewCascade(ctx context.Context, brew, pkg string, installed map[string]inventoryItem) error {
	// Refuse changes that would also upgrade an installed dependency. Other
	// users of an up-to-date library do not block installing an unrelated tool.
	deps, err := packageRun(ctx, brew, brewEnv, "deps", "--formula", "--full-name", "homebrew/core/"+pkg)
	if err != nil {
		return fmt.Errorf("cannot check dependencies: %w", err)
	}
	outdated, err := packageRun(ctx, brew, brewEnv, "outdated", "--formula", "--quiet")
	if err != nil {
		return fmt.Errorf("cannot check outdated dependencies: %w", err)
	}
	old := map[string]bool{}
	for _, raw := range strings.Fields(outdated) {
		name, e := brewCoreName(raw)
		if e != nil {
			return e
		}
		old[name] = true
	}
	for _, raw := range strings.Fields(deps) {
		name, e := brewCoreName(raw)
		if e != nil {
			return e
		}
		if name != pkg && installed[name].installed && old[name] {
			return errors.New("an installed dependency is outdated; action blocked to avoid cascading upgrades")
		}
	}
	out, e := packageRun(ctx, brew, brewEnv, "uses", "--installed", "--recursive", "homebrew/core/"+pkg)
	if e != nil {
		return fmt.Errorf("cannot check installed dependents: %w", e)
	}
	if strings.TrimSpace(out) != "" {
		return errors.New("installed dependents may be upgraded; action blocked")
	}
	return nil
}
func privileged(exe string, args []string) (string, []string, error) {
	if packageEUID() == 0 {
		return exe, args, nil
	}
	if packageGetenv("TGF_PACKAGES_CI") == "1" && packageGetenv("CI") == "true" && packageGetenv("GITHUB_ACTIONS") == "true" {
		return "/usr/bin/sudo", append([]string{"-n", exe}, args...), nil
	}
	return "/usr/bin/pkexec", append([]string{exe}, args...), nil
}
func Change(ctx context.Context, id, action string) error {
	if action != "install" && action != "update" && action != "remove" {
		return errors.New("unsupported package action")
	}
	var d *definition
	for i := range definitions {
		if definitions[i].id == id {
			d = &definitions[i]
			break
		}
	}
	if d == nil {
		return errors.New("unknown package ID")
	}
	mgr, exe, err := manager()
	if err != nil {
		return err
	}
	name := d.apt
	if mgr == "brew" {
		name = d.brew
	}
	before, err := inventory(ctx, mgr, exe)
	if err != nil {
		return err
	}
	old := before[name]
	if action == "install" && old.installed {
		return errors.New("package is already installed")
	}
	if action != "install" && !old.installed {
		return errors.New("package is not installed")
	}
	command := exe
	var args, env []string
	if mgr == "apt" {
		// dpkg refuses to remove a package needed by another installed package; it
		// never performs apt's automatic dependent removal. No --force options.
		binary := "/usr/bin/apt-get"
		if action == "remove" {
			binary = "/usr/bin/dpkg"
			args = []string{"--remove", name}
		} else {
			args = []string{"-y", "--no-remove", "--no-install-recommends"}
			if action == "update" {
				args = append(args, "--only-upgrade")
			}
			args = append(args, "install", name)
		}
		command, args, err = privileged(binary, args)
		if err != nil {
			return err
		}
	} else {
		env = brewEnv
		if action != "remove" {
			if err = requireNoBrewCascade(ctx, exe, name, before); err != nil {
				return err
			}
		}
		verb := action
		if action == "update" {
			verb = "upgrade"
		}
		if action == "remove" {
			verb = "uninstall"
		}
		args = []string{verb, "--formula", "homebrew/core/" + name}
		if action == "remove" && len(strings.Fields(old.version)) > 1 {
			// Homebrew may keep older kegs after upgrade. Remove all versions of
			// the named formula only; Homebrew's dependency check stays active.
			args = []string{"uninstall", "--formula", "--force", "homebrew/core/" + name}
		}
	}
	output, runErr := packageRun(ctx, command, env, args...)
	after, readErr := inventory(ctx, mgr, exe)
	if runErr != nil {
		if readErr != nil {
			return fmt.Errorf("package action failed and state is unknown: %w", runErr)
		}
		return fmt.Errorf("package action failed; installed=%t; inspect state before retrying: %w", after[name].installed, runErr)
	}
	if readErr != nil {
		return fmt.Errorf("package action completed but state could not be verified: %w", readErr)
	}
	current := after[name]
	if action == "remove" && current.installed {
		return errors.New("package still appears installed; some versions may have been removed; inspect state before retrying")
	}
	if action != "remove" && !current.installed {
		return errors.New("package is not present after the operation")
	}
	if action == "update" && current.version == old.version {
		return ErrUnchanged
	}
	_ = output // Avoid exposing package-manager output containing local paths.
	return nil
}
