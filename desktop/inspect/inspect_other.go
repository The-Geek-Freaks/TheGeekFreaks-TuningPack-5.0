//go:build !linux && !darwin

package inspect

import "context"

func collect(ctx context.Context, r *Report) {}

func adapterSpeed(name string) int { return 0 }
