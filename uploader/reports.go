package main

import (
	"fmt"
	"math"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
)

// Report is one entry of VortexUIBugsDB.reports, in the shape the website expects (contract v1).
type Report struct {
	ID           string         `json:"id"`
	Hash         string         `json:"hash"`
	Kind         string         `json:"kind"`
	Message      string         `json:"message"`
	Stack        string         `json:"stack"`
	Locals       string         `json:"locals"`
	Count        int64          `json:"count"`
	FirstSeen    int64          `json:"firstSeen"`
	LastSeen     int64          `json:"lastSeen"`
	Session      int64          `json:"session"`
	AddonVersion string         `json:"addonVersion"`
	Interface    int64          `json:"interface"`
	Build        string         `json:"build"`
	Locale       string         `json:"locale"`
	Source       string         `json:"source"`
	Flavor       string         `json:"flavor,omitempty"`
	Module       string         `json:"module,omitempty"`
	Severity     string         `json:"severity,omitempty"`
	Context      map[string]any `json:"context,omitempty"` // what else was going on, or the numbers of a session
	Addons       any            `json:"addons,omitempty"`  // of a session: the other addons; an upload names those of its newest one
}

// BugsDB is what one account's SavedVariables file holds.
type BugsDB struct {
	File      string
	Account   string
	Schema    int64
	InstallID string
	Share     bool     // "Send error reports to the author" in the addon; only an explicit false turns it off
	Reports   []Report // errors and sessions
	Skipped   int      // entries that were not usable reports
}

const savedVariable = "VortexUIBugsDB"

// SavedVariablesFiles lists every account's Vortex_UI.lua under a game folder (_retail_, _forever_).
func SavedVariablesFiles(retail string) []string {
	m, _ := filepath.Glob(filepath.Join(retail, "WTF", "Account", "*", "SavedVariables", "Vortex_UI.lua"))
	sort.Strings(m)
	return m
}

func str(t *Table, k string) string {
	if v, ok := t.Get(k); ok {
		switch x := v.(type) {
		case string:
			return x
		case float64:
			return fmt.Sprint(int64(x))
		}
	}
	return ""
}

func integer(t *Table, k string) int64 {
	if v, ok := t.Get(k); ok {
		switch x := v.(type) {
		case float64:
			if !math.IsNaN(x) && !math.IsInf(x, 0) {
				return int64(x)
			}
		case string:
			var n int64
			if _, err := fmt.Sscan(x, &n); err == nil {
				return n
			}
		}
	}
	return 0
}

// ReadBugsDB parses one SavedVariables file. A file without VortexUIBugsDB (the error catcher never ran on that
// account) is not an error: it returns nil, nil.
func ReadBugsDB(path string) (*BugsDB, error) {
	b, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	vars, err := ParseSavedVariables(string(b))
	if err != nil {
		return nil, fmt.Errorf("%s: %w", path, err)
	}
	root, ok := vars[savedVariable].(*Table)
	if !ok {
		return nil, nil
	}
	db := &BugsDB{File: path, Account: filepath.Base(filepath.Dir(filepath.Dir(path))), Schema: integer(root, "schema"), InstallID: strings.ToLower(str(root, "installId")), Share: true}
	if v, ok := root.Get("share"); ok {
		if b, isBool := v.(bool); isBool && !b {
			db.Share = false
		}
	}
	rv, _ := root.Get("reports")
	rt, _ := rv.(*Table)
	for _, e := range rt.List() {
		t, ok := e.(*Table)
		if !ok {
			db.Skipped++
			continue
		}
		r := Report{
			ID: str(t, "id"), Hash: str(t, "hash"), Kind: str(t, "kind"), Message: str(t, "message"),
			Stack: str(t, "stack"), Locals: str(t, "locals"), Count: integer(t, "count"),
			FirstSeen: integer(t, "firstSeen"), LastSeen: integer(t, "lastSeen"), Session: integer(t, "session"),
			AddonVersion: str(t, "addonVersion"), Interface: integer(t, "interface"), Build: str(t, "build"),
			Locale: str(t, "locale"), Source: str(t, "source"), Flavor: str(t, "flavor"),
			Context: contextOf(t, "context"),
		}
		if r.Context == nil {
			r.Context = map[string]any{}
		}
		if z := str(t, "zone"); z != "" {
			r.Context["zone"] = z
		}
		if v, ok := t.Get("combat"); ok {
			r.Context["combat"] = v == true
		}
		if m := reModule.FindStringSubmatch(r.Message + "\n" + r.Stack); m != nil && r.Source == "Vortex_UI" {
			r.Module = m[1]
		}
		if r.ID == "" || r.Hash == "" || r.Message == "" {
			db.Skipped++
			continue
		}
		if r.Count < 1 {
			r.Count = 1
		}
		db.Reports = append(db.Reports, r)
	}
	perf := true
	if v, ok := root.Get("sharePerf"); ok {
		perf = v != false
	}
	db.Reports = append(db.Reports, readSessions(root, perf)...)
	return db, nil
}

// reModule finds the folder of Vortex UI an error came from: "Skins" of Vortex_UI_Skins, "" for the addon's core.
var reModule = regexp.MustCompile(`AddOns[/\\]Vortex_UI_([A-Za-z]+)[/\\]`)
