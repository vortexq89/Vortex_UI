package main

import (
	"encoding/json"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"
)

// AppNews is what the server says about this app: the newest version. It never carries a link; "get the new version"
// opens the website this app was built with.
type AppNews struct {
	Latest string `json:"latest"`
}

const website = "https://vq8s.com/vortex-ui"

// newer compares versions like 1.10.0 and 1.9.2 by their numbers.
func newer(a, b string) bool {
	x, y := strings.Split(a, "."), strings.Split(b, ".")
	if len(x) != 3 {
		return false
	}
	for i := range x {
		n, err := strconv.Atoi(x[i])
		if err != nil {
			return false
		}
		m := 0
		if i < len(y) {
			m, _ = strconv.Atoi(y[i])
		}
		if n != m {
			return n > m
		}
	}
	return false
}

func (a *App) heard(n AppNews) {
	a.mu.Lock()
	defer a.mu.Unlock()
	if newer(n.Latest, version) && a.update != n.Latest {
		a.update = n.Latest
		a.log.Printf("version %s of the Vortex app is out: %s", n.Latest, website)
	}
}

// Update is the newer version, or "".
func (a *App) Update() string { a.mu.Lock(); defer a.mu.Unlock(); return a.update }

// AskNews looks for a newer version once a day: a plain read of the public status page, nothing about the player is in it.
func (a *App) AskNews() {
	if a.dryRun || a.cfg.Disabled || time.Since(a.asked) < 24*time.Hour || !strings.HasSuffix(a.cfg.Endpoint, "/ingest") {
		return
	}
	a.asked = time.Now()
	res, err := (&http.Client{Timeout: 20 * time.Second}).Get(strings.TrimSuffix(a.cfg.Endpoint, "/ingest") + "/status")
	if err != nil {
		return
	}
	defer res.Body.Close()
	var out struct {
		App AppNews `json:"app"`
	}
	b, _ := io.ReadAll(io.LimitReader(res.Body, 64<<10))
	if res.StatusCode == http.StatusOK && json.Unmarshal(b, &out) == nil {
		a.heard(out.App)
	}
}
