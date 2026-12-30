package community

import (
	"bytes"
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

const endpoint = "https://thegeekfreaks.de/wp-json/tgf5/v1"

var client = &http.Client{Timeout: 15 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return errors.New("redirect blocked") }}
var idPattern = regexp.MustCompile(`^[a-f0-9]{32}$`)
var tweakPattern = regexp.MustCompile(`^(linux|kde|mac)\.[a-z0-9.-]{1,100}$`)
var aliasPattern = regexp.MustCompile(`^[A-Za-z0-9 _-]{2,24}$`)
var profilePattern = regexp.MustCompile(`^[A-Za-z0-9 _-]{1,60}$`)
var alphanumeric = regexp.MustCompile(`[A-Za-z0-9]`)

type Submission struct {
	Kind          string   `json:"kind"`
	Alias         string   `json:"alias"`
	Score         float64  `json:"score"`
	ProfileName   string   `json:"profileName"`
	ProfileShared bool     `json:"profileShared"`
	TweakIDs      []string `json:"tweakIds"`
	Runs          int      `json:"runs"`
	Provider      string   `json:"provider"`
}
type Row struct {
	ID            string   `json:"id"`
	Kind          string   `json:"kind"`
	Alias         string   `json:"alias"`
	Date          string   `json:"date"`
	Rank          int      `json:"rank"`
	Score         float64  `json:"score"`
	ProfileName   string   `json:"profileName"`
	ProfileShared bool     `json:"profileShared"`
	TweakIDs      []string `json:"tweakIds"`
	CPUClass      string   `json:"cpuClass"`
	GPUClass      string   `json:"gpuClass"`
	WindowsBuild  string   `json:"windowsBuild"`
	Runs          int      `json:"runs"`
	Provider      string   `json:"provider"`
}
type Receipt struct {
	ID    string `json:"id"`
	Alias string `json:"alias"`
	Kind  string `json:"kind"`
	Date  string `json:"date"`
}
type savedReceipt struct {
	Receipt
	Token string `json:"token"`
}

func validKind(s string) bool {
	for _, osname := range []string{"lnx", "mac"} {
		for _, kind := range []string{"cpu", "memory", "disk", "dns", "profile"} {
			if s == osname+"_"+kind {
				return true
			}
		}
	}
	return false
}
func validate(s Submission) error {
	if !validKind(s.Kind) || (!aliasPattern.MatchString(s.Alias) || strings.TrimSpace(s.Alias) != s.Alias || !alphanumeric.MatchString(s.Alias)) || math.IsNaN(s.Score) || math.IsInf(s.Score, 0) || s.Score < 0 || s.Runs < 1 || s.Runs > 1000 {
		return errors.New("invalid report")
	}
	limit := 10000000.0
	if strings.HasSuffix(s.Kind, "_dns") {
		limit = 60000
	}
	if strings.HasSuffix(s.Kind, "_profile") {
		limit = 0
		if s.Runs != 1 || !s.ProfileShared {
			return errors.New("invalid profile")
		}
	}
	if s.Score > limit || (!strings.HasSuffix(s.Kind, "_profile") && s.Score <= 0) {
		return errors.New("invalid score")
	}
	if strings.HasSuffix(s.Kind, "_dns") {
		allowed := map[string]bool{"System": true, "Cloudflare": true, "Google": true, "Quad9 unfiltered": true, "Cloudflare family": true, "CleanBrowsing family": true}
		if !allowed[s.Provider] {
			return errors.New("invalid provider")
		}
	} else if s.Provider != "" {
		return errors.New("invalid provider")
	}

	if !s.ProfileShared {
		if s.ProfileName != "" || len(s.TweakIDs) != 0 {
			return errors.New("profile consent required")
		}
	} else {
		if (!profilePattern.MatchString(s.ProfileName) || strings.TrimSpace(s.ProfileName) != s.ProfileName || !alphanumeric.MatchString(s.ProfileName)) || len(s.TweakIDs) < 1 || len(s.TweakIDs) > 300 {
			return errors.New("invalid profile")
		}
		seen := map[string]bool{}
		for _, id := range s.TweakIDs {
			if !tweakPattern.MatchString(id) || seen[id] || (strings.HasPrefix(s.Kind, "lnx_") && !strings.HasPrefix(id, "linux.") && !strings.HasPrefix(id, "kde.")) || (strings.HasPrefix(s.Kind, "mac_") && !strings.HasPrefix(id, "mac.")) {
				return errors.New("invalid tweak ID")
			}
			seen[id] = true
		}
	}
	return nil
}
func request(ctx context.Context, method, path string, body any, out any) error {
	var reader io.Reader
	if body != nil {
		b, e := json.Marshal(body)
		if e != nil {
			return e
		}
		if len(b) > 16384 {
			return errors.New("request too large")
		}
		reader = bytes.NewReader(b)
	}
	req, e := http.NewRequestWithContext(ctx, method, endpoint+path, reader)
	if e != nil {
		return e
	}
	req.Header.Set("Accept", "application/json")
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, e := client.Do(req)
	if e != nil {
		return e
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("HTTP %d", resp.StatusCode)
	}
	b, e := io.ReadAll(io.LimitReader(resp.Body, 1048577))
	if e != nil {
		return e
	}
	if len(b) > 1048576 {
		return errors.New("response too large")
	}
	dec := json.NewDecoder(bytes.NewReader(b))
	dec.DisallowUnknownFields()
	if e = dec.Decode(out); e != nil {
		return e
	}
	if dec.Decode(&struct{}{}) != io.EOF {
		return errors.New("extra response data")
	}
	return nil
}
func Boards(ctx context.Context, kind, period string) ([]Row, error) {
	if !validKind(kind) || (period != "week" && period != "month" && period != "all") {
		return nil, errors.New("invalid board")
	}
	var d struct {
		OK   bool  `json:"ok"`
		Rows []Row `json:"rows"`
	}
	if e := request(ctx, "GET", "/boards/"+kind+"?period="+period+"&limit=25", nil, &d); e != nil {
		return nil, e
	}
	if !d.OK || d.Rows == nil || len(d.Rows) > 25 {
		return nil, errors.New("invalid board response")
	}
	for _, r := range d.Rows {
		if !idPattern.MatchString(r.ID) || r.Kind != kind || r.Rank < 1 || r.CPUClass != "" || r.GPUClass != "" || r.WindowsBuild != "" {
			return nil, errors.New("invalid board row")
		}
		if _, e := time.Parse(time.RFC3339, r.Date); e != nil {
			return nil, errors.New("invalid date")
		}
		if e := validate(Submission{Kind: r.Kind, Alias: r.Alias, Score: r.Score, ProfileName: r.ProfileName, ProfileShared: r.ProfileShared, TweakIDs: r.TweakIDs, Runs: r.Runs, Provider: r.Provider}); e != nil {
			return nil, e
		}
	}
	return d.Rows, nil
}
func receiptDir(dir string) (string, error) {
	if !filepath.IsAbs(dir) {
		return "", errors.New("absolute private directory required")
	}
	p := filepath.Join(dir, "community")
	if e := os.MkdirAll(p, 0700); e != nil {
		return "", e
	}
	f, e := os.Lstat(p)
	if e != nil || !f.IsDir() || f.Mode()&os.ModeSymlink != 0 {
		return "", errors.New("invalid receipt directory")
	}
	if f.Mode().Perm()&0077 != 0 {
		return "", errors.New("receipt directory must be private")
	}
	return p, nil
}
func Share(ctx context.Context, dir string, body Submission) (string, error) {
	if e := validate(body); e != nil {
		return "", e
	}
	if body.TweakIDs == nil {
		body.TweakIDs = []string{}
	}
	p, e := receiptDir(dir)
	if e != nil {
		return "", e
	}
	secret := make([]byte, 32)
	if _, e = rand.Read(secret); e != nil {
		return "", e
	}
	token := hex.EncodeToString(secret)
	sum := sha256.Sum256([]byte(token))
	hash := hex.EncodeToString(sum[:])
	sid := sha256.Sum256([]byte("tgf5-id:" + hash))
	id := hex.EncodeToString(sid[:])[:32]
	rec := savedReceipt{Receipt: Receipt{ID: id, Alias: body.Alias, Kind: body.Kind, Date: time.Now().UTC().Format(time.RFC3339)}, Token: token}
	f, e := os.OpenFile(filepath.Join(p, id+".json"), os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0600)
	if e != nil {
		return "", e
	}
	if e = json.NewEncoder(f).Encode(rec); e == nil {
		e = f.Sync()
	}
	closeErr := f.Close()
	if e != nil {
		return id, e
	}
	if closeErr != nil {
		return id, closeErr
	}
	payload := struct {
		Submission
		CPUClass     string `json:"cpuClass"`
		GPUClass     string `json:"gpuClass"`
		WindowsBuild string `json:"windowsBuild"`
		DeleteHash   string `json:"deleteHash"`
	}{body, "", "", "", hash}
	var response struct {
		OK bool   `json:"ok"`
		ID string `json:"id"`
	}
	if e = request(ctx, "POST", "/share", payload, &response); e != nil {
		return id, fmt.Errorf("submission unconfirmed; receipt retained: %w", e)
	}
	if !response.OK || response.ID != id {
		return id, errors.New("invalid response; receipt retained")
	}
	return id, nil
}
func readReceipt(p, id string) (savedReceipt, error) {
	var r savedReceipt
	if !idPattern.MatchString(id) {
		return r, errors.New("invalid ID")
	}
	name := filepath.Join(p, id+".json")
	f, e := os.Lstat(name)
	if e != nil {
		return r, e
	}
	if !f.Mode().IsRegular() || f.Mode().Perm()&0077 != 0 || f.Size() > 4096 {
		return r, errors.New("invalid receipt")
	}
	opened, e := os.Open(name)
	if e != nil {
		return r, e
	}
	defer opened.Close()
	actual, e := opened.Stat()
	if e != nil || !os.SameFile(f, actual) || !actual.Mode().IsRegular() || actual.Mode().Perm()&0077 != 0 || actual.Size() > 4096 {
		return r, errors.New("receipt changed during open")
	}
	b, e := io.ReadAll(io.LimitReader(opened, 4097))
	if e != nil || len(b) > 4096 {
		return r, errors.New("invalid receipt contents")
	}
	e = json.Unmarshal(b, &r)
	if e != nil || r.ID != id || !regexp.MustCompile(`^[a-f0-9]{64}$`).MatchString(r.Token) || !validKind(r.Kind) || (!aliasPattern.MatchString(r.Alias) || strings.TrimSpace(r.Alias) != r.Alias || !alphanumeric.MatchString(r.Alias)) {
		return r, errors.New("invalid receipt")
	}
	return r, nil
}
func Mine(dir string) ([]Receipt, error) {
	p, e := receiptDir(dir)
	if e != nil {
		return nil, e
	}
	files, e := os.ReadDir(p)
	if e != nil {
		return nil, e
	}
	out := []Receipt{}
	for _, f := range files {
		if !strings.HasSuffix(f.Name(), ".json") {
			continue
		}
		id := strings.TrimSuffix(f.Name(), ".json")
		r, e := readReceipt(p, id)
		if e != nil {
			return nil, e
		}
		out = append(out, r.Receipt)
	}
	sort.Slice(out, func(i, j int) bool { return out[i].Date > out[j].Date })
	return out, nil
}
func Remove(ctx context.Context, dir, id string) error {
	p, e := receiptDir(dir)
	if e != nil {
		return e
	}
	rec, e := readReceipt(p, id)
	if e != nil {
		return e
	}
	var result struct {
		OK bool `json:"ok"`
	}
	if e = request(ctx, "POST", "/remove", map[string]string{"id": id, "deleteToken": rec.Token}, &result); e != nil {
		return fmt.Errorf("removal unconfirmed; receipt retained: %w", e)
	}
	if !result.OK {
		return errors.New("removal unconfirmed; receipt retained")
	}
	return os.Remove(filepath.Join(p, id+".json"))
}
