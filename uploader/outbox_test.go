package main

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
	"time"
)

// A server that can be told to misbehave.
type fakeServer struct {
	*httptest.Server
	db     map[string]int64
	poison string // a batch holding this id is refused with 400
	lose   string // this id is swallowed: accepted, but not in the receipt
	status int
	raw    string // answered as it is
	calls  int
	bodies []uploadBody
}

func newFake(t *testing.T) *fakeServer {
	f := &fakeServer{db: map[string]int64{}}
	f.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		f.calls++
		if f.status != 0 {
			w.WriteHeader(f.status)
			_, _ = w.Write([]byte(`{"error":"no","app":{"latest":"99.0.0"}}`))
			return
		}
		if f.raw != "" {
			_, _ = w.Write([]byte(f.raw))
			return
		}
		var b uploadBody
		raw, _ := io.ReadAll(r.Body)
		_ = json.Unmarshal(raw, &b)
		f.bodies = append(f.bodies, b)
		stored := map[string]int64{}
		for _, x := range b.Reports {
			if x.ID == f.poison {
				w.WriteHeader(400)
				_, _ = w.Write([]byte(`{"error":"cannot read it"}`))
				return
			}
		}
		for _, x := range b.Reports {
			if x.ID != f.lose {
				f.db[x.ID], stored[x.ID] = x.Count, x.Count
			}
		}
		out, _ := json.Marshal(map[string]any{"ok": true, "accepted": len(b.Reports), "stored": stored,
			"fixed": map[string]string{"a1b2c3d4e5f60718": "2.13.0", "evil\"]=x": "1", "a1b2c3d4e5f60719": "evil\"} x("}})
		_, _ = w.Write(out)
	}))
	t.Cleanup(f.Close)
	return f
}

func appWith(t *testing.T, f *fakeServer, game string) (*App, string, string, []Report) {
	root, data := t.TempDir(), t.TempDir()
	sv := filepath.Join(root, game, "WTF", "Account", "ACCOUNT1", "SavedVariables")
	_ = os.MkdirAll(sv, 0o755)
	fixture, _ := os.ReadFile(filepath.Join("testdata", "Vortex_UI.lua"))
	file := filepath.Join(sv, "Vortex_UI.lua")
	_ = os.WriteFile(file, fixture, 0o644)
	db, err := ReadBugsDB(file)
	if err != nil {
		t.Fatal(err)
	}
	app, err := NewApp(data, NewLogger(data, nil), []string{filepath.Join(root, game)}, f.URL, "k", false)
	if err != nil {
		t.Fatal(err)
	}
	return app, file, data, db.Reports
}

func again(a *App) Summary { a.holdUntil = time.Time{}; return a.Cycle(false) }

// Offline, the list cleared in the game, the app restarted: the reports still arrive.
func TestNothingIsLostOffline(t *testing.T) {
	f := newFake(t)
	f.status = 503
	app, file, data, rs := appWith(t, f, "_forever_")
	if s := app.Cycle(true); s.Err == nil || len(f.db) != 0 {
		t.Fatalf("%+v", s)
	}
	if err := os.Remove(file); err != nil {
		t.Fatal(err)
	}
	f.status = 0
	app, err := NewApp(data, NewLogger(data, nil), app.extraWow, f.URL, "k", false)
	if err != nil {
		t.Fatal(err)
	}
	if s := again(app); s.Err != nil || s.Confirmed != len(rs) || len(f.db) != len(rs) {
		t.Fatalf("%+v, server has %d of %d", s, len(f.db), len(rs))
	}
	if _, err := os.Stat(filepath.Join(data, "outbox.json")); !os.IsNotExist(err) {
		t.Fatal("an empty outbox leaves no file behind")
	}
}

// One report the server cannot take must not hold up the others.
func TestOneBadReportBlocksNothing(t *testing.T) {
	f := newFake(t)
	app, _, _, rs := appWith(t, f, "_retail_")
	f.poison = rs[2].ID
	if s := app.Cycle(true); s.Err != nil || s.Rejected != 1 || len(f.db) != len(rs)-1 {
		t.Fatalf("%+v, server has %d", s, len(f.db))
	}
	n := f.calls
	if again(app); f.calls != n {
		t.Fatal("this version does not ask again for the refused one")
	}
	app.out.Items[rs[2].ID].By = "0.0.1" // as if an older version of the app had been refused
	f.poison = ""
	if s := again(app); s.Confirmed != 1 || len(f.db) != len(rs) {
		t.Fatalf("a newer app tries again: %+v", s)
	}
}

// Only what the receipt names counts as delivered.
func TestReceipt(t *testing.T) {
	f := newFake(t)
	app, _, _, rs := appWith(t, f, "_retail_")
	f.lose = rs[0].ID
	if s := app.Cycle(true); s.Err == nil || s.Confirmed != len(rs)-1 {
		t.Fatalf("%+v", s)
	}
	if w, _ := app.out.Len(); w != 1 {
		t.Fatalf("%d waiting", w)
	}
	f.lose = ""
	if s := again(app); s.Err != nil || s.Confirmed != 1 || len(f.db) != len(rs) {
		t.Fatalf("%+v", s)
	}
}

// A hotel's sign-in page answers 200 to everything: that is no delivery.
func TestForeignAnswerIsNoDelivery(t *testing.T) {
	f := newFake(t)
	f.raw = "<html>Welcome to the hotel</html>"
	app, _, _, rs := appWith(t, f, "_retail_")
	if s := app.Cycle(true); s.Err == nil || s.Confirmed != 0 {
		t.Fatalf("%+v", s)
	}
	if w, _ := app.out.Len(); w != len(rs) {
		t.Fatalf("%d of %d kept", w, len(rs))
	}
}

// A refused key keeps everything and says that a newer app is needed.
func TestRefusedKeyKeepsReports(t *testing.T) {
	f := newFake(t)
	f.status = 403
	app, _, _, rs := appWith(t, f, "_retail_")
	if s := app.Cycle(true); s.Err == nil || app.Update() != "99.0.0" {
		t.Fatalf("%+v, update %q", s, app.Update())
	}
	if w, _ := app.out.Len(); w != len(rs) {
		t.Fatalf("%d of %d kept", w, len(rs))
	}
}

func TestNewer(t *testing.T) {
	for _, c := range []struct {
		a, b string
		want bool
	}{{"1.10.0", "1.9.2", true}, {"1.4.0", "1.4.0", false}, {"1.3.9", "1.4.0", false}, {"", "1.4.0", false}, {"x.y.z", "1.0.0", false}} {
		if newer(c.a, c.b) != c.want {
			t.Error(c)
		}
	}
}
