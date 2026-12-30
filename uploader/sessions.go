package main

import (
	"encoding/json"
	"math"
	"strconv"
)

// Sessions travel the same road as errors (outbox, receipt, retry): a session is a report of the kind "heartbeat" whose
// numbers are its context.

// plainValue turns parsed Lua into what JSON knows: a table with only the keys 1..n is a list, any other an object.
func plainValue(v any, depth int) any {
	switch x := v.(type) {
	case *Table:
		if x == nil || depth > 8 {
			return nil
		}
		if onlyIndexed(x) {
			out := []any{}
			for _, e := range x.List() {
				out = append(out, plainValue(e, depth+1))
			}
			return out
		}
		out := map[string]any{}
		for k, e := range x.Hash {
			out[k] = plainValue(e, depth+1)
		}
		for i, e := range x.List() {
			out[strconv.Itoa(i+1)] = plainValue(e, depth+1)
		}
		return out
	case float64:
		if math.IsNaN(x) || math.IsInf(x, 0) {
			return nil
		}
		return x
	default:
		return v
	}
}

func onlyIndexed(t *Table) bool {
	for k := range t.Hash {
		if _, err := strconv.Atoi(k); err != nil {
			return false
		}
	}
	return true
}

func contextOf(t *Table, k string) map[string]any {
	v, _ := t.Get(k)
	m, _ := plainValue(v, 0).(map[string]any)
	return m
}

// readSessions makes one heartbeat of every session record.
func readSessions(root *Table, perf bool) []Report {
	v, _ := root.Get("sessions")
	list, _ := v.(*Table)
	var out []Report
	for _, e := range list.List() {
		t, ok := e.(*Table)
		if !ok || str(t, "id") == "" {
			continue
		}
		c, _ := plainValue(t, 0).(map[string]any)
		if !perf {
			delete(c, "perf") // switched off since it was written
		}
		for _, k := range []string{"id", "addonVersion", "interface", "build", "locale", "flavor", "time", "session"} {
			delete(c, k)
		}
		others := c["addons"]
		delete(c, "addons")
		at := integer(t, "time")
		out = append(out, Report{ID: str(t, "id"), Hash: "heartbeat", Kind: "heartbeat", Message: "session", Count: 1,
			FirstSeen: at - integer(t, "length"), LastSeen: at, Session: integer(t, "session"), AddonVersion: str(t, "addonVersion"),
			Interface: integer(t, "interface"), Build: str(t, "build"), Locale: str(t, "locale"), Source: "Vortex_UI",
			Flavor: str(t, "flavor"), Context: c, Addons: others})
	}
	return out
}

// values scrubs every text in a context.
func (s *Scrubber) values(v any) any {
	switch x := v.(type) {
	case string:
		return s.text(x)
	case []any:
		out := make([]any, len(x))
		for i, e := range x {
			out[i] = s.values(e)
		}
		return out
	case map[string]any:
		out := make(map[string]any, len(x))
		for k, e := range x {
			out[k] = s.values(e)
		}
		return out
	}
	return v
}

// addonsOf is the list of loaded addons of the newest session in a batch, for the website's "Addons & conflicts".
func addonsOf(rs []Report) (addons any, session int64) {
	for _, r := range rs {
		if r.Addons != nil && r.Session >= session {
			addons, session = r.Addons, r.Session
		}
	}
	return
}

// size of a context as it is stored; the server keeps none above 16 KB.
func contextSize(c map[string]any) int { b, _ := json.Marshal(c); return len(b) }

const contextMax = 15000

// fit leaves the largest lists out of a context until the server takes it whole.
func fit(c map[string]any) map[string]any {
	if contextSize(c) <= contextMax {
		return c
	}
	out := make(map[string]any, len(c))
	for k, v := range c {
		out[k] = v
	}
	if p, ok := out["perf"].(map[string]any); ok {
		q := make(map[string]any, len(p))
		for k, v := range p {
			q[k] = v
		}
		out["perf"] = q
		for _, k := range []string{"long", "steps"} {
			if contextSize(out) > contextMax {
				delete(q, k)
			}
		}
	}
	for _, k := range []string{"addons", "trail", "perf"} {
		if contextSize(out) > contextMax {
			delete(out, k)
		}
	}
	return out
}
