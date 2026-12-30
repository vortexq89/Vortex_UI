package main

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

// The answer for the game: Interface\AddOns\Vortex_UI\Sim\Delivery.lua, a file the addon ships empty and reads at login. It says
// when reports were last confirmed, how many still wait, and which of this account's errors a newer version has fixed.

// Delivered is what the state remembers of one account.
type Delivered struct {
	At    int64             `json:"at"`
	Sent  int64             `json:"sent"`
	Fixed map[string]string `json:"fixed,omitempty"`
}

var (
	reFixHash    = regexp.MustCompile(`^[0-9a-f]{16}$`)
	reFixVersion = regexp.MustCompile(`^[0-9A-Za-z.\-]{1,32}$`)
)

const fixedMax = 200

// Confirm adds what the server just confirmed for one account.
func (s *State) Confirm(install string, n int, fixed map[string]string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.Delivered == nil {
		s.Delivered = map[string]*Delivered{}
	}
	d := s.Delivered[install]
	if d == nil {
		d = &Delivered{}
		s.Delivered[install] = d
	}
	d.At = time.Now().Unix()
	d.Sent += int64(n)
	if fixed != nil {
		d.Fixed = map[string]string{}
		for h, v := range fixed {
			if len(d.Fixed) < fixedMax && reFixHash.MatchString(h) && reFixVersion.MatchString(v) {
				d.Fixed[h] = v
			}
		}
	}
}

// RenderDelivery is the whole file for some accounts.
func (a *App) RenderDelivery(installs []string) string {
	var w luaWriter
	fmt.Fprintf(&w.b, "-- Written by the Vortex app. Data only; it is replaced after every upload.\nVortexUIDelivery = {\n")
	w.kv(1, "app", luaString(version))
	w.b.WriteString("\t[\"installs\"] = {\n")
	sort.Strings(installs)
	a.state.mu.Lock()
	defer a.state.mu.Unlock()
	for _, id := range installs {
		d := a.state.Delivered[id]
		if d == nil {
			continue
		}
		fmt.Fprintf(&w.b, "\t\t[%s] = {\n", luaString(id))
		w.kv(3, "at", luaNumber(float64(d.At)))
		w.kv(3, "sent", luaNumber(float64(d.Sent)))
		w.kv(3, "waiting", luaNumber(float64(a.out.For(id))))
		w.b.WriteString("\t\t\t[\"fixed\"] = {\n")
		var hs []string
		for h := range d.Fixed {
			hs = append(hs, h)
		}
		sort.Strings(hs)
		for _, h := range hs {
			w.kv(4, h, luaString(d.Fixed[h]))
		}
		w.b.WriteString("\t\t\t},\n\t\t},\n")
	}
	w.b.WriteString("\t},\n}\n")
	return w.b.String()
}

// writeDelivery puts the answer into every game folder whose accounts were seen, when it says something new. Only an addon that
// has the file gets one: the app never adds files to an older version.
func (a *App) writeDelivery() {
	if a.dryRun || a.cfg.Disabled {
		return
	}
	for game, ids := range a.seenIn {
		path := filepath.Join(game, "Interface", "AddOns", "Vortex_UI", "Sim", "Delivery.lua")
		old, err := os.ReadFile(path)
		if err != nil {
			continue
		}
		var list []string
		for id := range ids {
			list = append(list, id)
		}
		text := a.RenderDelivery(list)
		if string(old) == text || !strings.Contains(text, "[\"at\"]") {
			continue
		}
		if err := writeSafely(path, []byte(text)); err != nil {
			a.log.Printf("could not write %s: %v", path, err)
		}
	}
}
