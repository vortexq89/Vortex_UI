package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

const sessionLua = `VortexUIBugsDB = {
	["schema"] = 1, ["installId"] = "7f3a9c2e5b1d4e60", ["session"] = 9, ["share"] = true, ["sharePerf"] = PERF,
	["reports"] = {
		{ ["id"] = "7f3a9c2e5b1d4e60-9-1", ["hash"] = "a1b2c3d4e5f60718", ["kind"] = "error", ["count"] = 1, ["session"] = 9,
			["message"] = "Interface/AddOns/Vortex_UI_Skins/Dress.lua:9: broke", ["stack"] = "", ["locals"] = "", ["source"] = "Vortex_UI",
			["zone"] = "Dornogal", ["combat"] = true, ["flavor"] = "forever",
			["context"] = { ["class"] = "MONK", ["trail"] = { "X.lua:42: login or reload", "9 s: said Sometester" } } },
	},
	["sessions"] = {
		{ ["id"] = "7f3a9c2e5b1d4e60-9-0", ["session"] = 9, ["time"] = 1798600000, ["length"] = 600, ["addonVersion"] = "2.12.0",
			["flavor"] = "forever", ["build"] = "1.60.1.71619", ["interface"] = 16001, ["errors"] = 1, ["others"] = 0,
			["modules"] = { "Bugs", "Skins" }, ["addons"] = { { ["name"] = "Details", ["version"] = "1.2", ["loaded"] = true } },
			["perf"] = { ["frames"] = 100, ["over"] = { [1] = 5, [2] = 1 }, ["cpu"] = { ["Vortex_UI"] = 0.02 } } },
	},
}`

func sessionApp(t *testing.T, f *fakeServer, perf string) (*App, string, string) {
	root, data := t.TempDir(), t.TempDir()
	game := filepath.Join(root, "_forever_")
	acc := filepath.Join(game, "WTF", "Account", "ACC")
	_ = os.MkdirAll(filepath.Join(acc, "SavedVariables"), 0o755)
	_ = os.MkdirAll(filepath.Join(acc, "Somerealm", "Sometester"), 0o755)
	_ = os.MkdirAll(filepath.Join(acc, "42", "Sometester"), 0o755)
	_ = os.MkdirAll(filepath.Join(game, "Errors"), 0o755)
	_ = os.MkdirAll(filepath.Join(game, "Interface", "AddOns", "Vortex_UI", "Sim"), 0o755)
	sv := filepath.Join(acc, "SavedVariables", "Vortex_UI.lua")
	_ = os.WriteFile(sv, []byte(strings.Replace(sessionLua, "PERF", perf, 1)), 0o644)
	_ = os.WriteFile(filepath.Join(game, "Interface", "AddOns", "Vortex_UI", "Sim", "Delivery.lua"), []byte("VortexUIDelivery = nil\n"), 0o644)
	app, err := NewApp(data, NewLogger(data, nil), []string{game}, f.URL, "k", false)
	if err != nil {
		t.Fatal(err)
	}
	return app, game, sv
}

func TestSessionsTravelWithTheirNumbers(t *testing.T) {
	f := newFake(t)
	app, game, _ := sessionApp(t, f, "true")
	if s := app.Cycle(true); s.Err != nil || s.Confirmed != 2 {
		t.Fatalf("%+v", s)
	}
	b := f.bodies[0]
	raw, _ := json.Marshal(b)
	for _, want := range []string{`"kind":"heartbeat"`, `"over":[5,1]`, `"cpu":{"Vortex_UI":0.02}`, `"module":"Skins"`, `"zone":"Dornogal"`, `"combat":true`,
		`"trail":["X.lua:42: login or reload","9 s: said \u003cplayer\u003e"]`, `"modules":["Bugs","Skins"]`} {
		if !strings.Contains(string(raw), want) {
			t.Errorf("missing %s in %s", want, raw)
		}
	}
	if b.Schema != 2 || b.Session != 9 || b.Addons == nil || strings.Contains(string(raw), "Sometester") {
		t.Fatalf("%s", raw)
	}
	// the answer the game reads: valid Lua, with what a version has fixed
	d, _ := os.ReadFile(filepath.Join(game, "Interface", "AddOns", "Vortex_UI", "Sim", "Delivery.lua"))
	vars, err := ParseSavedVariables(string(d))
	if err != nil || !strings.Contains(string(d), `["a1b2c3d4e5f60718"] = "2.13.0"`) || strings.Contains(string(d), "evil") {
		t.Fatalf("%v\n%s", err, d)
	}
	all, _ := vars["VortexUIDelivery"].(*Table).Get("installs")
	mine, _ := all.(*Table).Get("7f3a9c2e5b1d4e60")
	if integer(mine.(*Table), "sent") != 2 || integer(mine.(*Table), "waiting") != 0 {
		t.Fatalf("%s", d)
	}
}

func TestPerformanceSwitchedOff(t *testing.T) {
	f := newFake(t)
	app, _, _ := sessionApp(t, f, "false")
	app.Cycle(true)
	if raw, _ := json.Marshal(f.bodies); strings.Contains(string(raw), `"perf"`) || !strings.Contains(string(raw), `"modules"`) {
		t.Fatalf("%s", raw)
	}
}

func crashInto(t *testing.T, game string) {
	const name = "2026-12-27_08.26.47_Crash_34368.txt"
	b, err := os.ReadFile(filepath.Join("testdata", "crash.sample"))
	if err != nil {
		t.Fatal(err)
	}
	_ = os.WriteFile(filepath.Join(game, "Errors", name), b, 0o644)
	_ = os.WriteFile(filepath.Join(game, "Errors", strings.Replace(name, ".txt", ".dmp", 1)), []byte("memory"), 0o644)
}

func TestCrashOfTheGame(t *testing.T) {
	f := newFake(t)
	app, game, sv := sessionApp(t, f, "true")
	crashInto(t, game)
	if s := app.Cycle(true); s.Err != nil || s.Confirmed != 3 {
		t.Fatalf("%+v", s)
	}
	var c Report
	for _, r := range f.bodies[0].Reports {
		if r.Kind == "crash" {
			c = r
		}
	}
	if c.ID != "7f3a9c2e5b1d4e60-20261227-082647" || c.Source != "Vortex_UI" || c.AddonVersion != "2.1.0" || c.Interface != 120107 ||
		c.Message != "The game crashed: 0xC00000FD (STACK_OVERFLOW) in Vortex_UI, EditBox:SetFontObject" || !strings.HasPrefix(c.Hash, "crash-") {
		t.Fatalf("%+v", c)
	}
	if n := strings.Count(c.Stack, "\n"); n != 2 || !strings.Contains(c.Stack, "Core/Skin.lua:625") {
		t.Fatalf("stack: %s", c.Stack)
	}
	raw, _ := json.Marshal(c)
	for _, never := range []string{"Sometester", "Somerealm", "37.244", "someone", "Games", "memory", "Monk"} {
		if strings.Contains(string(raw), never) {
			t.Errorf("%s left the PC: %s", never, raw)
		}
	}
	if s := again(app); s.Confirmed != 0 {
		t.Fatal("a crash is sent once")
	}
	// one account that said no: no crash is sent, nobody can say whose it was
	f2 := newFake(t)
	app2, game2, sv2 := sessionApp(t, f2, "true")
	crashInto(t, game2)
	b, _ := os.ReadFile(sv)
	other := filepath.Join(filepath.Dir(filepath.Dir(filepath.Dir(sv2))), "TWO", "SavedVariables")
	_ = os.MkdirAll(other, 0o755)
	no := strings.NewReplacer(`["share"] = true`, `["share"] = false`, "7f3a9c2e5b1d4e60", "7f3a9c2e5b1d4e61").Replace(string(b))
	_ = os.WriteFile(filepath.Join(other, "Vortex_UI.lua"), []byte(no), 0o644)
	for i := 0; i < 2; i++ {
		app2.Cycle(i == 0)
	}
	if raw, _ := json.Marshal(f2.bodies); strings.Contains(string(raw), "crash") {
		t.Fatalf("%s", raw)
	}
}

func TestCrashWithoutVortexIsNotOurs(t *testing.T) {
	b, _ := os.ReadFile("testdata/crash.sample")
	if _, ok := ParseCrash("2026-12-27_08.26.47_Crash_34368.txt", strings.ReplaceAll(string(b), "Loaded> Vortex_UI ", "Unloaded> Vortex_UI ")); ok {
		t.Fatal("Vortex UI was not loaded")
	}
	if _, ok := ParseCrash("notes.txt", string(b)); ok {
		t.Fatal("not a crash file")
	}
}

func TestContextFitsTheServer(t *testing.T) {
	big := map[string]any{"class": "MONK", "perf": map[string]any{"frames": 5.0, "steps": strings.Repeat("x", 14000), "long": strings.Repeat("y", 14000)}}
	c := fit(big)
	if contextSize(c) > contextMax || c["class"] != "MONK" || c["perf"].(map[string]any)["frames"] != 5.0 {
		t.Fatalf("%d", contextSize(c))
	}
}

// A file the game is still writing is read again; a broken one is named in the status, not silently skipped for ever.
func TestUnreadableFile(t *testing.T) {
	f := newFake(t)
	app, _, sv := sessionApp(t, f, "true")
	good, _ := os.ReadFile(sv)
	_ = os.WriteFile(sv, good[:len(good)/2], 0o644)
	st := time.Now().Add(-time.Hour)
	_ = os.Chtimes(sv, st, st)
	app.Cycle(true)
	_ = os.WriteFile(sv, good, 0o644)
	_ = os.Chtimes(sv, st, st) // even with the same time stamp
	if s := again(app); s.Confirmed != 2 {
		t.Fatalf("%+v", s)
	}
	_ = os.WriteFile(sv, []byte("VortexUIBugsDB = {"), 0o644)
	for i := 0; i < 4; i++ {
		again(app)
	}
	if !strings.Contains(app.Status(), "could not be read") {
		t.Fatal(app.Status())
	}
}
