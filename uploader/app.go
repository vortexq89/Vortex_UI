package main

import (
	"errors"
	"fmt"
	"os"
	"regexp"
	"sync"
	"time"
)

var installIDPattern = regexp.MustCompile(`^[0-9a-f]{16,64}$`)

// App is one uploader: config, state, and the scan -> upload cycle shared by --once and the background loop.
type App struct {
	mu        sync.Mutex
	cfg       Config
	cfgPath   string
	dataDir   string
	log       *Logger
	state     *State
	up        *Uploader
	extraWow  []string
	dryRun    bool
	retail    []string
	retailAt  time.Time
	done      map[string]time.Time // file -> mtime whose reports are all delivered
	holdUntil time.Time            // server asked us to wait (429 / 5xx / offline)
	status    string
	sims      *SimService // nil with --no-sim / --dry-run
	out       *Outbox
	seenIn    map[string]map[string]bool // game folder -> its accounts that send reports
	badReads  map[string]int             // file -> how often in a row it could not be read
	accounts  map[string]string          // file -> its install id, "" when it sends nothing
	optedOut  map[string]bool
	misses    int       // uploads in a row that did not get through
	update    string    // a newer version of this app
	asked     time.Time // when we last looked for one
}

// Summary of one cycle.
type Summary struct {
	Folders, Files, Reports, Pending, Accepted, Updated, Duplicates, Rejected, OptedOut, Confirmed, Unread int
	Err                                                                                                    error
}

func (s Summary) String() string {
	out := fmt.Sprintf("%d WoW folder(s), %d file(s), %d report(s), %d new or grown -> accepted %d, updated %d, already there %d, rejected %d",
		s.Folders, s.Files, s.Reports, s.Pending, s.Accepted, s.Updated, s.Duplicates, s.Rejected)
	if s.OptedOut > 0 {
		out += fmt.Sprintf(", %d account(s) opted out", s.OptedOut)
	}
	return out
}

func NewApp(dataDir string, log *Logger, extraWow []string, endpoint, key string, dry bool) (*App, error) {
	cfg, path, err := LoadConfig(dataDir)
	if err != nil {
		return nil, err
	}
	if endpoint != "" {
		cfg.Endpoint = endpoint
	}
	if key != "" {
		cfg.IngestKey = key
	}
	if err := CheckEndpoint(cfg.Endpoint); err != nil {
		return nil, err
	}
	WriteTemplate(dataDir)
	return &App{cfg: cfg, cfgPath: path, dataDir: dataDir, log: log, state: LoadState(dataDir), out: LoadOutbox(dataDir), up: NewUploader(cfg.Endpoint, cfg.IngestKey),
		extraWow: append(extraWow, cfg.WowPaths...), dryRun: dry, done: map[string]time.Time{}, seenIn: map[string]map[string]bool{}, badReads: map[string]int{}, accounts: map[string]string{}, optedOut: map[string]bool{}, status: "Starting"}, nil
}

func (a *App) Status() string     { a.mu.Lock(); defer a.mu.Unlock(); return a.status }
func (a *App) setStatus(s string) { a.mu.Lock(); a.status = s; a.mu.Unlock() }

func (a *App) folders(force bool) []string {
	if force || a.retail == nil || time.Since(a.retailAt) > 10*time.Minute {
		prev := len(a.retail)
		a.retail = DetectGames(a.extraWow)
		a.retailAt = time.Now()
		if force || len(a.retail) != prev {
			if len(a.retail) == 0 {
				a.log.Printf("no World of Warcraft _retail_ or _forever_ folder found (add \"wowPaths\" to config.json or pass --wow)")
			}
			for _, r := range a.retail {
				a.log.Printf("watching %s", r)
			}
		}
	}
	return a.retail
}

// fatalHold is how long background mode waits after an error a retry cannot fix (Upload now still forces a try).
const fatalHold = 30 * time.Minute

// Cycle scans every account's Vortex_UI.lua and sends what is new. force = ignore the "unchanged since" cache.
func (a *App) Cycle(force bool) Summary {
	var s Summary
	if !force && time.Now().Before(a.holdUntil) {
		return s
	}
	folders := a.folders(force)
	s.Folders = len(folders)
	for _, r := range folders {
		newest, newestFile, quiet := "", "", false // the account played last, and whether one of them sends nothing
		var newestAt time.Time
		for _, f := range SavedVariablesFiles(r) {
			s.Files++
			st, err := os.Stat(f)
			if err != nil {
				continue
			}
			if !force && a.done[f].Equal(st.ModTime()) {
				if id := a.accounts[f]; id == "" {
					quiet = quiet || a.optedOut[f]
				} else if st.ModTime().After(newestAt) {
					newest, newestFile, newestAt = id, f, st.ModTime()
				}
				continue
			}
			ok := a.file(r, f, &s)
			if ok {
				a.done[f] = st.ModTime()
			}
			if id := a.accounts[f]; id == "" {
				quiet = quiet || a.optedOut[f]
			} else if st.ModTime().After(newestAt) {
				newest, newestFile, newestAt = id, f, st.ModTime()
			}
		}
		if newest != "" && !quiet { // a crash file does not say whose it is: with one account that said no, none is sent
			a.crashes(r, newest, newestFile, &s)
		}
	}
	a.saveOutbox() // on the disk before anything goes out
	if !a.dryRun && !a.cfg.Disabled {
		a.deliver(&s)
		a.saveOutbox()
		a.writeDelivery()
	}
	if err := a.state.Save(); err != nil {
		a.log.Printf("could not save state: %v", err)
	}
	waiting, refused := a.out.Len()
	switch {
	case s.Err != nil && waiting > 0:
		a.setStatus(fmt.Sprintf("%d report(s) kept until they get through: %v", waiting, s.Err))
	case s.Err != nil:
		a.setStatus("Waiting: " + s.Err.Error())
	case s.Unread > 0:
		a.setStatus(fmt.Sprintf("%d file(s) of the game could not be read, see the log", s.Unread))
	case refused > 0:
		a.setStatus(fmt.Sprintf("Delivered, %d kept for a newer version of this app", refused))
	case s.Confirmed > 0:
		a.setStatus(fmt.Sprintf("%d report(s) delivered and confirmed at %s", s.Confirmed, time.Now().Format("15:04")))
	case a.Status() == "Starting":
		a.setStatus("Up to date")
	}
	return s
}

func (a *App) saveOutbox() {
	if a.dryRun {
		return
	}
	if err := a.out.Save(); err != nil {
		a.log.Printf("could not save the outbox: %v", err)
	}
}

// deliver sends what waits in the outbox. A report leaves it only when the server's receipt names it.
func (a *App) deliver(s *Summary) {
	for install, rs := range a.out.Waiting() {
		if a.cfg.IngestKey == "" {
			s.Err = &FatalError{Err: errors.New("no ingest key configured (config.json \"ingestKey\")")}
		}
		for _, b := range Batches(rs) {
			if s.Err == nil {
				s.Err = a.send(install, b, s)
			}
		}
	}
	if s.Err == nil {
		a.misses = 0
		return
	}
	a.log.Printf("upload failed: %v", s.Err)
	a.misses++
	hold := fatalHold // e.g. a refused key: no point asking every minute
	var re *RetryError
	if errors.As(s.Err, &re) {
		if hold = re.After; !re.Told { // the server did not say when: 1, 2, 4 ... 30 minutes
			hold = min(time.Minute<<min(a.misses-1, 5), fatalHold)
		}
	}
	a.holdUntil = time.Now().Add(hold)
}

// send delivers one batch. A batch the server will not take is cut in half until the report it stumbles over stands alone;
// that one is put aside, so it cannot hold up the others.
func (a *App) send(install string, b []Report, s *Summary) error {
	res, err := a.up.Send(install, b)
	var fe *FatalError
	if errors.As(err, &fe) && fe.Content {
		if len(b) == 1 {
			a.out.Refuse(b[0].ID, fe.Error())
			s.Rejected++
			a.log.Printf("  put aside %s: %v", b[0].ID, err)
			return nil
		}
		if err := a.send(install, b[:len(b)/2], s); err != nil {
			return err
		}
		return a.send(install, b[len(b)/2:], s)
	}
	if res != nil {
		a.heard(res.App)
	}
	if err != nil {
		return err
	}
	refused := map[string]bool{}
	for _, rj := range res.Rejected {
		refused[rj.ID] = true
		a.out.Refuse(rj.ID, rj.Reason)
		a.log.Printf("  server rejected %s: %s", rj.ID, rj.Reason)
	}
	var sure []Report
	for _, r := range b {
		if !refused[r.ID] && (res.Stored == nil || res.Stored[r.ID] >= r.Count) {
			sure = append(sure, r)
			a.out.Confirmed(r.ID, r.Count)
		}
	}
	a.state.MarkSent(sure)
	a.state.Confirm(install, len(sure), res.Fixed)
	s.Accepted += res.Accepted
	s.Updated += res.Updated
	s.Duplicates += res.Duplicates
	s.Rejected += len(res.Rejected)
	s.Confirmed += len(sure)
	a.log.Printf("  sent %d: accepted %d, updated %d, already there %d, rejected %d, confirmed %d", len(b), res.Accepted, res.Updated,
		res.Duplicates, len(res.Rejected), len(sure))
	if missing := len(b) - len(sure) - len(res.Rejected); missing > 0 {
		return &RetryError{Err: fmt.Errorf("the server confirmed %d of %d reports", len(sure), len(b))}
	}
	return nil
}

// file reads one SavedVariables file and puts what is new into the outbox; true when nothing in it is left to pick up.
func (a *App) file(game, path string, s *Summary) bool {
	db, err := ReadBugsDB(path)
	if err != nil {
		// WoW may be half-way through writing it: look again for a while, then only when it changes
		a.badReads[path]++
		if a.badReads[path] <= 3 {
			return false
		}
		a.log.Printf("skipping %s: %v", path, err)
		s.Unread++
		return true
	}
	a.badReads[path], a.accounts[path], a.optedOut[path] = 0, "", false
	if db == nil {
		return true
	}
	if db.Schema != schema {
		a.log.Printf("skipping %s: VortexUIBugsDB schema %d (this uploader speaks %d - update it)", path, db.Schema, schema)
		return true
	}
	if !installIDPattern.MatchString(db.InstallID) {
		a.log.Printf("skipping %s: no valid installId yet", path)
		return true
	}
	s.Reports += len(db.Reports)
	if !db.Share {
		// The player turned "Send error reports to the author" off. What was caught meanwhile is marked as handled
		// so that switching it back on later sends only reports that are new from then on.
		if p := a.state.Pending(db.Reports); len(p) > 0 && !a.dryRun { // --dry-run changes nothing
			a.state.MarkSkipped(p)
		}
		if n := a.out.DropInstall(db.InstallID); n > 0 {
			a.log.Printf("forgot %d report(s) that waited for this account", n)
		}
		s.OptedOut++
		a.optedOut[path] = true
		a.log.Printf("skipping %s (account %s): \"Send error reports to the author\" is off in Vortex UI", path, db.Account)
		return true
	}
	a.accounts[path] = db.InstallID
	if a.seenIn[game] == nil {
		a.seenIn[game] = map[string]bool{}
	}
	a.seenIn[game][db.InstallID] = true
	pending := a.state.Pending(db.Reports)
	s.Pending += len(pending)
	if len(pending) == 0 {
		return true
	}
	a.log.Printf("%s (account %s): %d of %d report(s) to send", path, db.Account, len(pending), len(db.Reports))
	if a.dryRun {
		for _, r := range pending {
			a.log.Printf("  would send %s  [%s] %s  x%d", r.ID, r.Kind, firstLine(r.Message), r.Count)
		}
		return false
	}
	if a.cfg.Disabled {
		a.log.Printf("uploading is disabled in config.json")
		return false
	}
	scrub := NewScrubber(path)
	for i := range pending {
		pending[i] = scrub.Report(pending[i])
	}
	a.out.Put(db.InstallID, pending)
	return true
}

// crashes puts new crash files of one game into the outbox, under the account that played last.
func (a *App) crashes(game, install, file string, s *Summary) {
	list := Crashes(game)
	for i := range list {
		list[i].ID = install + "-" + list[i].ID
	}
	pending := a.state.Pending(list)
	s.Pending += len(pending)
	scrub := NewScrubber(file)
	for i, r := range pending {
		a.log.Printf("crash of the game found: %s", firstLine(r.Message))
		pending[i] = scrub.Report(r)
	}
	if !a.dryRun && !a.cfg.Disabled {
		a.out.Put(install, pending)
	}
}

func firstLine(s string) string {
	for i, c := range s {
		if c == '\n' {
			s = s[:i]
			break
		}
	}
	if len(s) > 110 {
		s = s[:110] + "…"
	}
	return s
}

// Loop runs until stop is closed: a cycle every ScanSeconds, or at once when kick fires.
func (a *App) Loop(stop <-chan struct{}, kick <-chan struct{}) {
	a.log.Printf("Vortex Uploader %s running in the background (every %ds, endpoint %s)", version, a.cfg.ScanSeconds, a.cfg.Endpoint)
	if a.cfgPath != "" {
		a.log.Printf("config: %s", a.cfgPath)
	}
	t := time.NewTicker(time.Duration(a.cfg.ScanSeconds) * time.Second)
	defer t.Stop()
	// Sim requests are a time stamp check every few seconds, so a /reload is answered quickly.
	simTick := time.NewTicker(simScanEvery)
	defer simTick.Stop()
	if a.sims != nil {
		go a.sims.Worker(stop)
	}
	a.report(a.Cycle(true))
	a.AskNews()
	a.scanSims(true)
	for {
		select {
		case <-stop:
			a.sims.Cancel()
			a.log.Printf("stopped")
			return
		case <-kick:
			a.holdUntil = time.Time{}
			a.report(a.Cycle(true))
			a.scanSims(true)
		case <-t.C:
			a.report(a.Cycle(false))
			a.AskNews()
		case <-simTick.C:
			a.scanSims(false)
		}
	}
}

const simScanEvery = 5 * time.Second

func (a *App) scanSims(force bool) {
	if a.sims != nil {
		a.sims.Enqueue(a.sims.Scan(retailOnly(a.folders(false)), force))
	}
}

// RunSimsOnce answers every open sim request now (--once); returns how many ran.
func (a *App) RunSimsOnce() int {
	if a.sims == nil {
		return 0
	}
	n := 0
	for _, q := range a.sims.Scan(retailOnly(a.folders(false)), true) {
		res := a.sims.Run(q)
		a.log.Printf("sim %s: %s %s", q.ID, res.State, res.Error)
		n++
	}
	return n
}

func (a *App) report(s Summary) {
	if s.Pending > 0 || s.Confirmed > 0 || s.Err != nil {
		a.log.Printf("%s", s)
	}
}
