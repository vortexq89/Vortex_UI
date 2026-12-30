package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"time"
)

const (
	batchReports = 100
	batchBytes   = 600 << 10
	schema       = 1 // of VortexUIBugsDB
	uploadSchema = 2 // of an upload: errors, sessions and crashes with their context
)

type uploadBody struct {
	Schema    int      `json:"schema"`
	InstallID string   `json:"installId"`
	Uploader  string   `json:"uploader"`
	Reports   []Report `json:"reports"`
	Session   int64    `json:"session,omitempty"`
	Addons    any      `json:"addons,omitempty"`
}

// UploadResult is the server's answer.
type UploadResult struct {
	OK         bool              `json:"ok"`
	Accepted   int               `json:"accepted"`
	Updated    int               `json:"updated"`
	Duplicates int               `json:"duplicates"`
	Error      string            `json:"error"`
	Stored     map[string]int64  `json:"stored"` // the receipt: report id -> the count the server's database holds now
	App        AppNews           `json:"app"`
	Fixed      map[string]string `json:"fixed"` // errors of this account that a version has fixed: hash -> version
	Rejected   []struct {
		ID     string `json:"id"`
		Reason string `json:"reason"`
	} `json:"rejected"`
}

// RetryError says when to try again (429 / 5xx / network).
type RetryError struct {
	After time.Duration
	Told  bool // the server named the time itself
	Err   error
}

func (e *RetryError) Error() string {
	return e.Err.Error()
}

// FatalError is a refusal that retrying will not fix (bad key, bad request).
type FatalError struct {
	Err     error
	Content bool // it is about what was sent, not about this app or its key
}

func (e *FatalError) Error() string { return e.Err.Error() }

type Uploader struct {
	Endpoint string
	Key      string
	Client   *http.Client
}

func NewUploader(endpoint, key string) *Uploader {
	return &Uploader{Endpoint: endpoint, Key: key, Client: &http.Client{Timeout: 45 * time.Second}}
}

// Batches splits reports so no request goes over the server's limits.
func Batches(rs []Report) [][]Report {
	var out [][]Report
	var cur []Report
	size := 0
	for _, r := range rs {
		b, _ := json.Marshal(r)
		if len(cur) > 0 && (len(cur) >= batchReports || size+len(b) > batchBytes) {
			out = append(out, cur)
			cur, size = nil, 0
		}
		cur = append(cur, r)
		size += len(b) + 1
	}
	if len(cur) > 0 {
		out = append(out, cur)
	}
	return out
}

// Send posts one batch for one install.
func (u *Uploader) Send(installID string, rs []Report) (*UploadResult, error) {
	addons, session := addonsOf(rs)
	rs = append([]Report(nil), rs...)
	for i := range rs {
		rs[i].Addons = nil
	}
	body, err := json.Marshal(uploadBody{Schema: uploadSchema, InstallID: installID, Uploader: version, Reports: rs, Session: session, Addons: addons})
	if err != nil {
		return nil, &FatalError{Err: err}
	}
	req, err := http.NewRequest(http.MethodPost, u.Endpoint, bytes.NewReader(body))
	if err != nil {
		return nil, &FatalError{Err: err}
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("X-Phoenix-Key", u.Key)
	req.Header.Set("User-Agent", "VortexUploader/"+version+" (+https://vq8s.com/vortex-ui)")
	res, err := u.Client.Do(req)
	if err != nil {
		return nil, &RetryError{Err: errors.New("no connection to vq8s.com")}
	}
	defer res.Body.Close()
	raw, err := io.ReadAll(io.LimitReader(res.Body, 1<<20))
	if err != nil {
		return nil, &RetryError{Err: errors.New("the server's answer broke off")}
	}
	var out UploadResult
	_ = json.Unmarshal(raw, &out)
	switch {
	case res.StatusCode == http.StatusOK && out.OK:
		return &out, nil
	case res.StatusCode == http.StatusTooManyRequests || res.StatusCode >= 500:
		after, told := time.Duration(0), false
		if s, err := strconv.Atoi(res.Header.Get("Retry-After")); err == nil && s > 0 {
			after, told = time.Duration(s)*time.Second, true
		}
		return nil, &RetryError{After: after, Told: told, Err: fmt.Errorf("server said %d %s", res.StatusCode, msg(out, raw))}
	case res.StatusCode == http.StatusForbidden:
		return &out, &FatalError{Err: errors.New("this version of the app is no longer accepted, get the new one at " + website)}
	case res.StatusCode == http.StatusOK: // 200 without the server's own words: a hotel's sign-in page, a proxy
		return nil, &RetryError{Err: errors.New("something other than vq8s.com answered")}
	default:
		about := res.StatusCode == http.StatusBadRequest || res.StatusCode == http.StatusRequestEntityTooLarge
		return nil, &FatalError{Err: fmt.Errorf("server said %d %s", res.StatusCode, msg(out, raw)), Content: about}
	}
}

func msg(r UploadResult, raw []byte) string {
	if r.Error != "" {
		return r.Error
	}
	if len(raw) > 200 {
		raw = raw[:200]
	}
	return string(raw)
}
