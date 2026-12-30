package main

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
)

// When the game itself crashes, the addon loses what it had caught since the last save. The game then writes a text file into
// its Errors folder that names the addon and the line of Lua it was in. Only the lines named here are read out of it: never the
// memory dump beside it, nor the character, the realm, addresses of servers, settings or the PC in the rest of the file.

const crashDays = 14

var (
	reCrashName = regexp.MustCompile(`^(\d{4})-(\d\d)-(\d\d)_(\d\d)\.(\d\d)\.(\d\d)_Crash_\d+\.txt$`)
	reException = regexp.MustCompile(`(?m)^Exception:\s+(0x[0-9A-Fa-f]+(?: \([A-Z_]+\))?)`)
	reTag       = regexp.MustCompile(`(?m)^<([A-Za-z.]+)> ([^\r\n]*)`)
	reFrame     = regexp.MustCompile(`^#\d+ (.+)$`)
	reLineNo    = regexp.MustCompile(`:\d+`)
	reGameBuild = regexp.MustCompile(`^(\d+)\.(\d+)\.(\d+)\.\d+$`)
	reAddonLine = regexp.MustCompile(`^([A-Za-z0-9_.!\-]{1,64}) (\S{1,32})$`)
)

// ParseCrash reads one crash file; ok is false when Vortex UI was not loaded or the file is something else.
func ParseCrash(name, text string) (r Report, ok bool) {
	m := reCrashName.FindStringSubmatch(name)
	ex := reException.FindStringSubmatch(text)
	if m == nil || ex == nil {
		return r, false
	}
	at, err := time.ParseInLocation("2006-01-02 15:04:05", fmt.Sprintf("%s-%s-%s %s:%s:%s", m[1], m[2], m[3], m[4], m[5], m[6]), time.Local)
	if err != nil {
		return r, false
	}
	c := map[string]any{"exception": ex[1]}
	version, current := "", ""
	var addons []any
	for _, t := range reTag.FindAllStringSubmatch(text, -1) {
		v := strings.TrimSpace(t[2])
		switch t[1] {
		case "Version":
			r.Build = v
		case "Locale.Text":
			r.Locale = v
		case "Addons.Current":
			current = v
		case "Addons.Current.Function":
			c["function"] = v
		case "TimeInWorld.Grouping":
			c["timeInWorld"] = v
		case "UIReloads", "LuaErrors":
			if n, err := strconv.Atoi(v); err == nil {
				c[map[string]string{"UIReloads": "reloads", "LuaErrors": "luaErrors"}[t[1]]] = n
			}
		case "LoadingScreen.Enabled":
			c["loadingScreen"] = v == "Yes"
		case "Set.Addons.All.Loaded":
			a := reAddonLine.FindStringSubmatch(v)
			if a == nil {
				continue
			}
			if a[1] == "Vortex_UI" {
				version = a[2]
			}
			if !strings.HasPrefix(a[1], "Vortex_UI") && len(addons) < 150 {
				addons = append(addons, map[string]any{"name": a[1], "version": a[2], "loaded": true})
			}
		}
	}
	if version == "" {
		return r, false
	}
	c["addons"] = addons
	var stack []string
	if _, lua, found := strings.Cut(text, "Lua Stack"); found {
		for _, l := range strings.Split(lua, "\n") {
			l = strings.TrimSpace(l)
			if strings.HasPrefix(l, "<Config>") || len(stack) >= 40 {
				break
			}
			if f := reFrame.FindStringSubmatch(l); f != nil {
				stack = append(stack, f[1])
			}
		}
	}
	r.Stack = strings.Join(stack, "\n")
	if current == "" || current == "(null)" {
		current = "World of Warcraft"
	}
	r.Source = current
	if strings.HasPrefix(current, "Vortex_UI") || strings.Contains(r.Stack, "AddOns/Vortex_UI") {
		r.Source = "Vortex_UI"
	}
	fn, _ := c["function"].(string)
	r.Message = "The game crashed: " + ex[1] + " in " + current
	if fn != "" && fn != "(null)" {
		r.Message += ", " + fn
	}
	head := stack
	if len(head) > 4 {
		head = head[:4]
	}
	sum := sha256.Sum256([]byte(ex[1] + "\n" + current + "\n" + fn + "\n" + reLineNo.ReplaceAllString(strings.Join(head, "\n"), "")))
	r.Hash = "crash-" + hex.EncodeToString(sum[:8])
	if b := reGameBuild.FindStringSubmatch(r.Build); b != nil {
		major, _ := strconv.ParseInt(b[1], 10, 64)
		minor, _ := strconv.ParseInt(b[2], 10, 64)
		patch, _ := strconv.ParseInt(b[3], 10, 64)
		r.Interface = major*10000 + minor*100 + patch
	}
	r.Session, _ = strconv.ParseInt(m[1]+m[2]+m[3], 10, 64)
	r.ID = fmt.Sprintf("%d-%s%s%s", r.Session, m[4], m[5], m[6])
	r.Kind, r.Severity, r.Count, r.AddonVersion, r.FirstSeen, r.LastSeen, r.Context = "crash", "S0", 1, version, at.Unix(), at.Unix(), c
	return r, true
}

// Crashes reads the crash files of the last two weeks of one game folder.
func Crashes(game string) []Report {
	files, _ := filepath.Glob(filepath.Join(game, "Errors", "*_Crash_*.txt"))
	sort.Strings(files)
	var out []Report
	for _, f := range files {
		st, err := os.Stat(f)
		if err != nil || time.Since(st.ModTime()) > crashDays*24*time.Hour || st.Size() > 4<<20 {
			continue
		}
		b, err := os.ReadFile(f)
		if err != nil {
			continue
		}
		if r, ok := ParseCrash(filepath.Base(f), string(b)); ok {
			r.Flavor = strings.Trim(strings.ToLower(filepath.Base(game)), "_")
			out = append(out, r)
		}
	}
	return out
}
