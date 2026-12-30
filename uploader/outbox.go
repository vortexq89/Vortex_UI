package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"sort"
	"sync"
	"time"
)

// Outbox keeps every report that is on its way, scrubbed, on this PC until the server has confirmed it by id. The game's
// file alone is not enough: the player may clear the list in the game, the addon drops its oldest reports, or the game
// writes the file anew while this PC is offline. It lives in the data folder as outbox.json.
type Outbox struct {
	mu    sync.Mutex
	path  string
	Items map[string]*OutItem `json:"items"` // report id -> report
}

type OutItem struct {
	Install string `json:"install"`
	Report  Report `json:"report"`
	Since   int64  `json:"since"`
	Refused string `json:"refused,omitempty"` // why the server would not take it
	By      string `json:"by,omitempty"`      // the version of this app that was refused: a newer one tries again
}

const outboxMax = 5000

func LoadOutbox(dir string) *Outbox {
	o := &Outbox{path: filepath.Join(dir, "outbox.json"), Items: map[string]*OutItem{}}
	if b, err := os.ReadFile(o.path); err == nil {
		_ = json.Unmarshal(b, o)
		if o.Items == nil {
			o.Items = map[string]*OutItem{}
		}
	}
	return o
}

// Put adds reports, or brings the ones already there up to date.
func (o *Outbox) Put(install string, rs []Report) {
	o.mu.Lock()
	defer o.mu.Unlock()
	now := time.Now().Unix()
	for _, r := range rs {
		it := o.Items[r.ID]
		if it == nil {
			it = &OutItem{Install: install, Since: now}
			o.Items[r.ID] = it
		}
		if r.Count >= it.Report.Count {
			it.Report = r
		}
	}
	for len(o.Items) > outboxMax {
		oldest := ""
		for id, it := range o.Items {
			if oldest == "" || it.Since < o.Items[oldest].Since {
				oldest = id
			}
		}
		delete(o.Items, oldest)
	}
}

// Waiting returns what is to be sent, by install, oldest first; what this version was refused stays behind.
func (o *Outbox) Waiting() map[string][]Report {
	o.mu.Lock()
	defer o.mu.Unlock()
	var ids []string
	for id, it := range o.Items {
		if it.By != version {
			ids = append(ids, id)
		}
	}
	sort.Slice(ids, func(a, b int) bool {
		x, y := o.Items[ids[a]], o.Items[ids[b]]
		return x.Since < y.Since || x.Since == y.Since && ids[a] < ids[b]
	})
	out := map[string][]Report{}
	for _, id := range ids {
		it := o.Items[id]
		out[it.Install] = append(out[it.Install], it.Report)
	}
	return out
}

// For counts what still waits for one account.
func (o *Outbox) For(install string) int {
	o.mu.Lock()
	defer o.mu.Unlock()
	n := 0
	for _, it := range o.Items {
		if it.Install == install && it.By != version {
			n++
		}
	}
	return n
}

func (o *Outbox) Len() (waiting, refused int) {
	o.mu.Lock()
	defer o.mu.Unlock()
	for _, it := range o.Items {
		if it.By == version {
			refused++
		} else {
			waiting++
		}
	}
	return
}

// Confirmed takes a report out, unless it has grown since that count was sent.
func (o *Outbox) Confirmed(id string, count int64) {
	o.mu.Lock()
	defer o.mu.Unlock()
	if it := o.Items[id]; it != nil && it.Report.Count <= count {
		delete(o.Items, id)
	}
}

func (o *Outbox) Refuse(id, why string) {
	o.mu.Lock()
	defer o.mu.Unlock()
	if it := o.Items[id]; it != nil {
		it.Refused, it.By = why, version
	}
}

// DropInstall forgets what waits for an account whose player switched reports off.
func (o *Outbox) DropInstall(install string) int {
	o.mu.Lock()
	defer o.mu.Unlock()
	n := 0
	for id, it := range o.Items {
		if it.Install == install {
			delete(o.Items, id)
			n++
		}
	}
	return n
}

func (o *Outbox) Save() error {
	o.mu.Lock()
	defer o.mu.Unlock()
	if len(o.Items) == 0 {
		if err := os.Remove(o.path); err != nil && !os.IsNotExist(err) {
			return err
		}
		return nil
	}
	b, err := json.Marshal(o)
	if err != nil {
		return err
	}
	return writeSafely(o.path, b)
}

// writeSafely replaces a file in one step, after the new one has really reached the disk.
func writeSafely(path string, b []byte) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	tmp := path + ".tmp"
	f, err := os.OpenFile(tmp, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0o600)
	if err != nil {
		return err
	}
	_, err = f.Write(b)
	if err == nil {
		err = f.Sync()
	}
	if e := f.Close(); err == nil {
		err = e
	}
	if err != nil {
		return err
	}
	return os.Rename(tmp, path)
}
