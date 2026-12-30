package packages

import (
	"context"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"strings"
	"testing"
	"time"
)

type fakeInfo struct{ mode fs.FileMode }

func TestMediaInfoInstalledName(t *testing.T) {
	for platform, canonical := range map[string]string{"darwin": "media-info", "linux": "mediainfo"} {
		t.Run(platform, func(t *testing.T) {
			status, _ := fixture(t, platform)
			(*status)[canonical] = "26.12"
			items, err := Catalog(context.Background())
			if err != nil {
				t.Fatal(err)
			}
			for _, it := range items {
				if it.ID != "mediainfo" {
					continue
				}
				if it.Package != canonical || !it.Installed || it.Version != "26.12" {
					t.Fatalf("missing installed MediaInfo: %+v", it)
				}
				return
			}
			t.Fatal("MediaInfo not listed")
		})
	}
}

func (f fakeInfo) Name() string       { return "mock" }
func (f fakeInfo) Size() int64        { return 1 }
func (f fakeInfo) Mode() fs.FileMode  { return f.mode }
func (f fakeInfo) ModTime() time.Time { return time.Time{} }
func (f fakeInfo) IsDir() bool        { return false }
func (f fakeInfo) Sys() any           { return nil }
func fixture(t *testing.T, platform string) (*map[string]string, *[]string) {
	t.Helper()
	oldOS, oldRun, oldLook, oldStat, oldUID, oldEnv := packageOS, packageRun, packageLookPath, packageStat, packageEUID, packageGetenv
	t.Cleanup(func() {
		packageOS, packageRun, packageLookPath, packageStat, packageEUID, packageGetenv = oldOS, oldRun, oldLook, oldStat, oldUID, oldEnv
	})
	packageOS = platform
	packageEUID = func() int { return 1000 }
	packageGetenv = func(string) string { return "" }
	packageStat = func(string) (os.FileInfo, error) { return fakeInfo{0755}, nil }
	packageLookPath = func(name string) (string, error) {
		if name == "brew" {
			return "/opt/homebrew/bin/brew", nil
		}
		return "", errors.New("unexpected lookup")
	}
	installed := map[string]string{}
	calls := []string{}
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		if err := ctx.Err(); err != nil {
			return "", err
		}
		calls = append(calls, exe+" "+strings.Join(args, " "))
		if exe == "/usr/bin/dpkg-query" {
			var b strings.Builder
			for k, v := range installed {
				fmt.Fprintf(&b, "%s\tii \t%s\n", k, v)
			}
			return b.String(), nil
		}
		if exe == "/opt/homebrew/bin/brew" {
			if len(args) == 3 && args[0] == "list" {
				var b strings.Builder
				for k, v := range installed {
					fmt.Fprintf(&b, "%s %s\n", k, v)
				}
				return b.String(), nil
			}
			if len(args) > 0 && (args[0] == "uses" || args[0] == "deps" || args[0] == "outdated") {
				return "", nil
			}
			if len(args) != 3 {
				return "", errors.New("unexpected brew arguments")
			}
			pkg := strings.TrimPrefix(args[2], "homebrew/core/")
			switch args[0] {
			case "install":
				installed[pkg] = "1.0"
			case "upgrade":
				installed[pkg] = "2.0"
			case "uninstall":
				delete(installed, pkg)
			default:
				return "", errors.New("unexpected brew action")
			}
			return "", nil
		}
		if exe == "/usr/bin/pkexec" || exe == "/usr/bin/sudo" || exe == "/usr/bin/apt-get" || exe == "/usr/bin/dpkg" {
			joined := strings.Join(args, " ")
			if strings.Contains(joined, "--remove sl") {
				delete(installed, "sl")
			} else if strings.Contains(joined, "--only-upgrade") {
				installed["sl"] = "2.0"
			} else if strings.Contains(joined, "install sl") {
				installed["sl"] = "1.0"
			} else {
				return "", errors.New("unexpected apt action")
			}
			return "", nil
		}
		return "", errors.New("unexpected executable")
	}
	return &installed, &calls
}
func findItem(t *testing.T, items []Item, id string) Item {
	t.Helper()
	for _, v := range items {
		if v.ID == id {
			return v
		}
	}
	t.Fatalf("missing %s", id)
	return Item{}
}
func TestAptCatalogAndChanges(t *testing.T) {
	installed, calls := fixture(t, "linux")
	ctx := context.Background()
	catalog, err := Catalog(ctx)
	if err != nil || len(catalog) < 24 {
		t.Fatalf("catalog: %d %v", len(catalog), err)
	}
	sl := findItem(t, catalog, "sl")
	if sl.Manager != "apt" || sl.Package != "sl" || sl.Installed || sl.Version != "" {
		t.Fatal(sl)
	}
	if err = Change(ctx, "sl", "install"); err != nil {
		t.Fatal(err)
	}
	if (*installed)["sl"] != "1.0" {
		t.Fatal("not installed")
	}
	catalog, err = Catalog(ctx)
	if err != nil {
		t.Fatal(err)
	}
	sl = findItem(t, catalog, "sl")
	if !sl.Installed || sl.Version != "1.0" {
		t.Fatal(sl)
	}
	if err = Change(ctx, "sl", "update"); err != nil || (*installed)["sl"] != "2.0" {
		t.Fatalf("update %v", err)
	}
	if err = Change(ctx, "sl", "remove"); err != nil {
		t.Fatal(err)
	}
	if _, ok := (*installed)["sl"]; ok {
		t.Fatal("still installed")
	}
	joined := strings.Join(*calls, "\n")
	for _, part := range []string{"/usr/bin/pkexec /usr/bin/apt-get -y --no-remove --no-install-recommends install sl", "--only-upgrade install sl", "/usr/bin/pkexec /usr/bin/dpkg --remove sl"} {
		if !strings.Contains(joined, part) {
			t.Fatalf("missing %q in %s", part, joined)
		}
	}
	before := len(*calls)
	if Change(ctx, "sl;reboot", "install") == nil || Change(ctx, "sl", "destroy") == nil || len(*calls) != before {
		t.Fatal("untrusted request reached a command")
	}
}
func TestCIPrivilege(t *testing.T) {
	_, calls := fixture(t, "linux")
	packageGetenv = func(k string) string {
		switch k {
		case "TGF_PACKAGES_CI":
			return "1"
		case "CI", "GITHUB_ACTIONS":
			return "true"
		}
		return ""
	}
	if err := Change(context.Background(), "sl", "install"); err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(strings.Join(*calls, "\n"), "/usr/bin/sudo -n /usr/bin/apt-get") {
		t.Fatal("CI did not use noninteractive sudo")
	}
}
func TestBrewCatalogAndChanges(t *testing.T) {
	installed, calls := fixture(t, "darwin")
	ctx := context.Background()
	if err := Change(ctx, "sl", "install"); err != nil {
		t.Fatal(err)
	}
	if err := Change(ctx, "sl", "update"); err != nil {
		t.Fatal(err)
	}
	catalog, err := Catalog(ctx)
	if err != nil {
		t.Fatal(err)
	}
	sl := findItem(t, catalog, "sl")
	if !sl.Installed || sl.Version != "2.0" || sl.Manager != "brew" {
		t.Fatal(sl)
	}
	if err := Change(ctx, "sl", "remove"); err != nil {
		t.Fatal(err)
	}
	if len(*installed) != 0 {
		t.Fatal("unexpected installed state")
	}
	joined := strings.Join(*calls, "\n")
	for _, v := range []string{"deps --formula --full-name homebrew/core/sl", "outdated --formula --quiet", "uses --installed --recursive homebrew/core/sl", "install --formula homebrew/core/sl", "uninstall --formula homebrew/core/sl"} {
		if !strings.Contains(joined, v) {
			t.Fatalf("missing %s", v)
		}
	}
}
func TestBrewFallback(t *testing.T) {
	_, _ = fixture(t, "darwin")
	packageLookPath = func(string) (string, error) { return "", errors.New("no PATH") }
	packageStat = func(p string) (os.FileInfo, error) {
		if p == "/usr/local/bin/brew" {
			return fakeInfo{0755}, nil
		}
		return nil, os.ErrNotExist
	}
	managerName, exe, err := manager()
	if err != nil || managerName != "brew" || exe != "/usr/local/bin/brew" {
		t.Fatalf("fallback %s %s %v", managerName, exe, err)
	}
}
func TestSharedDependencyPolicy(t *testing.T) {
	installed, _ := fixture(t, "darwin")
	(*installed)["libexample"] = "1.0"
	original := packageRun
	outdated := false
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		switch args[0] {
		case "deps":
			return "libexample\n", nil
		case "outdated":
			if outdated {
				return "libexample\n", nil
			}
		case "uses":
			if args[len(args)-1] == "homebrew/core/libexample" {
				return "shared-app", nil
			}
		}
		return original(ctx, exe, env, args...)
	}
	if err := Change(context.Background(), "sl", "install"); err != nil {
		t.Fatal(err)
	}
	outdated = true
	if err := Change(context.Background(), "sl", "update"); err == nil || !strings.Contains(err.Error(), "outdated") {
		t.Fatal("outdated library accepted", err)
	}
}
func TestBrewCascadeAndUnchanged(t *testing.T) {
	installed, calls := fixture(t, "darwin")
	(*installed)["sl"] = "1.0"
	original := packageRun
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		if len(args) > 0 && args[0] == "uses" {
			return "other-app\n", nil
		}
		return original(ctx, exe, env, args...)
	}
	if err := Change(context.Background(), "sl", "update"); err == nil {
		t.Fatal("dependent upgrade accepted")
	}
	if strings.Contains(strings.Join(*calls, "\n"), "upgrade --formula") {
		t.Fatal("upgrade executed")
	}
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		if len(args) > 0 && args[0] == "upgrade" {
			return "", nil
		}
		return original(ctx, exe, env, args...)
	}
	if err := Change(context.Background(), "sl", "update"); !errors.Is(err, ErrUnchanged) {
		t.Fatalf("expected ErrUnchanged, got %v", err)
	}
}
func TestInventoryFailureIsNotAbsent(t *testing.T) {
	_, calls := fixture(t, "linux")
	packageRun = func(context.Context, string, []string, ...string) (string, error) {
		return "", errors.New("database failure")
	}
	if _, err := Catalog(context.Background()); err == nil {
		t.Fatal("failure reported as empty inventory")
	}
	if err := Change(context.Background(), "sl", "install"); err == nil || len(*calls) != 0 {
		t.Fatal("action continued after failed inventory")
	}
}

func TestAptIncompleteStateFailsClosed(t *testing.T) {
	_, _ = fixture(t, "linux")
	packageRun = func(context.Context, string, []string, ...string) (string, error) { return "sl\tiU \t1.0\n", nil }
	if _, err := Catalog(context.Background()); err == nil {
		t.Fatal("incomplete state presented as absent")
	}
	if err := Change(context.Background(), "sl", "install"); err == nil {
		t.Fatal("action allowed for incomplete state")
	}
}
func TestBrewOutdatedDependencyBlocked(t *testing.T) {
	installed, calls := fixture(t, "darwin")
	(*installed)["oniguruma"] = "6.0"
	original := packageRun
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		if len(args) > 0 && args[0] == "deps" {
			return "homebrew/core/oniguruma\n", nil
		}
		if len(args) > 0 && args[0] == "outdated" {
			return "oniguruma\n", nil
		}
		return original(ctx, exe, env, args...)
	}
	if err := Change(context.Background(), "jq", "install"); err == nil {
		t.Fatal("outdated dependency accepted")
	}
	if strings.Contains(strings.Join(*calls, "\n"), "install --formula") {
		t.Fatal("install executed")
	}
}

func TestCatalogUnique(t *testing.T) {
	for _, platform := range []string{"linux", "darwin"} {
		t.Run(platform, func(t *testing.T) {
			_, _ = fixture(t, platform)
			items, err := Catalog(context.Background())
			if err != nil {
				t.Fatal(err)
			}
			seen := map[string]bool{}
			for _, it := range items {
				if seen[it.ID] || it.ID == "" || it.Package == "" || it.Name == "" || it.Category == "" {
					t.Fatalf("invalid or duplicate item: %+v", it)
				}
				seen[it.ID] = true
			}
			if len(items) < 24 {
				t.Fatalf("only %d entries", len(items))
			}
		})
	}
}
func TestAlreadyInstalledAndAbsentAreNoMutation(t *testing.T) {
	installed, calls := fixture(t, "linux")
	(*installed)["sl"] = "1.0"
	ctx := context.Background()
	if Change(ctx, "sl", "install") == nil {
		t.Fatal("reinstall accepted")
	}
	delete(*installed, "sl")
	if Change(ctx, "sl", "update") == nil || Change(ctx, "sl", "remove") == nil {
		t.Fatal("missing package accepted")
	}
	for _, call := range *calls {
		if strings.Contains(call, "pkexec") || strings.Contains(call, "sudo") {
			t.Fatal("unexpected mutation", call)
		}
	}
}
func TestFailureAfterMutationIsNotSuccess(t *testing.T) {
	installed, _ := fixture(t, "linux")
	(*installed)["sl"] = "1.0"
	original := packageRun
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		if exe == "/usr/bin/pkexec" {
			delete(*installed, "sl")
			return "", errors.New("simulated failure after mutation")
		}
		return original(ctx, exe, env, args...)
	}
	err := Change(context.Background(), "sl", "remove")
	if err == nil || !strings.Contains(err.Error(), "installed=false") || !strings.Contains(err.Error(), "before retrying") {
		t.Fatalf("ambiguous removal: %v", err)
	}
}
func TestBrewRemovalWithRemainingVersionFails(t *testing.T) {
	installed, _ := fixture(t, "darwin")
	(*installed)["sl"] = "1.0 2.0"
	original := packageRun
	packageRun = func(ctx context.Context, exe string, env []string, args ...string) (string, error) {
		if len(args) > 0 && args[0] == "uninstall" {
			if strings.Join(args, " ") != "uninstall --formula --force homebrew/core/sl" {
				t.Fatal("expected scoped all-versions removal with dependency checks", args)
			}
			(*installed)["sl"] = "1.0"
			return "", nil
		}
		return original(ctx, exe, env, args...)
	}
	err := Change(context.Background(), "sl", "remove")
	if err == nil || !strings.Contains(err.Error(), "some versions may have been removed") {
		t.Fatalf("remaining version: %v", err)
	}
}
