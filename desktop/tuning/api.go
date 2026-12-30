// Package tuning exposes settings supported by the current desktop session.
package tuning

import "context"

type Text struct {
	DE string `json:"de"`
	EN string `json:"en"`
}

// State preserves an absent preference separately from an explicit value.
type State struct {
	Value   string `json:"value"`
	Present bool   `json:"present"`
}

type Setting struct {
	ID     string                               `json:"id"`
	Group  string                               `json:"group"`
	Name   Text                                 `json:"name"`
	Detail Text                                 `json:"detail"`
	Target State                                `json:"target"`
	Read   func(context.Context) (State, error) `json:"-"`
	Write  func(context.Context, State) error   `json:"-"`
}
