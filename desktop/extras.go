package main

import (
	"context"
	"errors"
	"path/filepath"
	"runtime"
	"tgf5/desktop/community"
	"tgf5/desktop/packages"
	"tgf5/desktop/tuning"
)

var (
	errCommunity = errors.New("community")
	errShare     = errors.New("share")
	errPackages  = errors.New("packages")
	errPackage   = errors.New("packageAction")
)

func boardName(platform, kind string) string {
	switch kind {
	case "cpu", "memory", "disk", "dns", "profile":
	default:
		return ""
	}
	switch platform {
	case "linux":
		return "lnx_" + kind
	case "darwin":
		return "mac_" + kind
	}
	return ""
}

// Use the local measurement matching the reviewed timestamp. The interface cannot
// set its own score or sample count. Community reports remain self-reported.
func (a *app) submission(ctx context.Context, platform string, in request) (community.Submission, error) {
	s := community.Submission{Kind: boardName(platform, in.Kind), Alias: in.Alias, Runs: 1, ProfileShared: in.ProfileShared, ProfileName: in.ProfileName, TweakIDs: in.IDs}
	if !in.Confirmed || s.Kind == "" || (!in.ProfileShared && (len(in.IDs) > 0 || in.ProfileName != "")) {
		return s, tuning.ErrSelection
	}
	if in.ProfileShared {
		if len(in.IDs) == 0 || in.ProfileName == "" {
			return s, tuning.ErrSelection
		}
		if _, err := a.engine.Preview(ctx, in.IDs); err != nil {
			return s, err
		}
	}
	if in.Kind == "profile" {
		if !s.ProfileShared || in.Provider != "" {
			return s, tuning.ErrSelection
		}
		return s, nil
	}
	if (in.Kind == "dns") != (in.Provider != "") {
		return s, tuning.ErrSelection
	}
	records, err := a.runs()
	if err != nil {
		return s, err
	}
	for _, record := range records {
		if record.Kind != in.Kind || !record.Time.Equal(in.Time) {
			continue
		}
		for _, row := range record.Rows {
			if row.Failed != 0 || row.Samples < 1 || row.Value <= 0 {
				continue
			}
			if in.Kind == "dns" {
				if row.Name != in.Provider {
					continue
				}
				s.Provider = row.Name
			}
			s.Score = row.Value
			s.Runs = row.Samples
			return s, nil
		}
	}
	return s, tuning.ErrSelection
}

func (a *app) extras(ctx context.Context, path string, in request) (any, error) {
	dir := filepath.Dir(a.engine.Path)
	switch path {
	case "/api/packages":
		items, err := packages.Catalog(ctx)
		if err != nil {
			return nil, errPackages
		}
		return items, nil
	case "/api/package":
		if !in.Confirmed {
			return nil, tuning.ErrSelection
		}
		err := packages.Change(ctx, in.ID, in.Action)
		if errors.Is(err, packages.ErrUnchanged) {
			return map[string]bool{"changed": false}, nil
		}
		if err != nil {
			return nil, errPackage
		}
		return map[string]bool{"changed": true}, nil
	case "/api/board":
		name := boardName(runtime.GOOS, in.Kind)
		if name == "" {
			return nil, tuning.ErrSelection
		}
		rows, err := community.Boards(ctx, name, in.Period)
		if err != nil {
			return nil, errCommunity
		}
		return rows, nil
	case "/api/share":
		body, err := a.submission(ctx, runtime.GOOS, in)
		if err != nil {
			return nil, err
		}
		id, err := community.Share(ctx, dir, body)
		if err != nil {
			return nil, errShare
		}
		return map[string]string{"id": id}, nil
	case "/api/mine":
		receipts, err := community.Mine(dir)
		if err != nil {
			return nil, tuning.ErrStore
		}
		return receipts, nil
	case "/api/remove":
		if !in.Confirmed || in.ID == "" {
			return nil, tuning.ErrSelection
		}
		if community.Remove(ctx, dir, in.ID) != nil {
			return nil, errCommunity
		}
		return true, nil
	}
	return nil, tuning.ErrSelection
}
