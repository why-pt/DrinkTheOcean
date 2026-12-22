package main

import (
	"bytes"
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

type fixture struct {
	pk   ed25519.PublicKey
	sk   ed25519.PrivateKey
	m    release
	data map[string][]byte
	now  time.Time
}

func makeFix(t *testing.T, seq int64) fixture {
	t.Helper()
	p, k, e := ed25519.GenerateKey(rand.Reader)
	if e != nil {
		t.Fatal(e)
	}
	f := fixture{p, k, release{Format: 1, Product: identity, Sequence: seq, Version: "v0.2.0-preview.9", Expires: "2030-01-02T03:04:05Z"}, map[string][]byte{}, time.Date(2029, 1, 1, 0, 0, 0, 0, time.UTC)}
	for _, a := range []struct{ name, body string }{{gameEXE, "test exe: not executable"}, {gamePCK, "test pack: independent bytes"}} {
		h := sha256.Sum256([]byte(a.body))
		key := hex.EncodeToString(h[:])
		f.m.Files = append(f.m.Files, asset{a.name, int64(len(a.body)), key})
		f.data[key] = []byte(a.body)
	}
	return f
}
func (f fixture) encode(t *testing.T) []byte {
	t.Helper()
	p, e := json.Marshal(f.m)
	if e != nil {
		t.Fatal(e)
	}
	b, e := json.Marshal(envelope{p, ed25519.Sign(f.sk, p)})
	if e != nil {
		t.Fatal(e)
	}
	return b
}
func (f fixture) server(t *testing.T, corrupt string) (source, func()) {
	t.Helper()
	s := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/latest.json" {
			w.Write(f.encode(t))
			return
		}
		v, ok := f.data[strings.TrimPrefix(r.URL.Path, "/objects/sha256/")]
		if !ok {
			http.NotFound(w, r)
			return
		}
		if strings.HasSuffix(r.URL.Path, f.m.Files[1].SHA) {
			switch corrupt {
			case "bad":
				v = []byte(strings.Repeat("X", len(v)))
			case "short":
				v = v[:len(v)-1]
			case "over":
				v = append([]byte("X"), v...)
			case "503":
				w.WriteHeader(503)
				return
			}
		}
		w.Write(v)
	}))
	src, e := newSource(s.URL, s.Client())
	if e != nil {
		t.Fatal(e)
	}
	return src, s.Close
}
func expectedError(t *testing.T, e error) {
	t.Helper()
	if e == nil {
		t.Fatal("expected rejection")
	}
}
func TestInstallAndKeepOlder(t *testing.T) {
	f := makeFix(t, 5)
	src, close := f.server(t, "")
	defer close()
	path := t.TempDir()
	v, e := os.OpenRoot(path)
	if e != nil {
		t.Fatal(e)
	}
	defer v.Close()
	raw, e := src.latest()
	if e != nil {
		t.Fatal(e)
	}
	if _, changed, e := install(v, raw, f.pk, 4, src, f.now); !changed || e != nil {
		t.Fatalf("first: changed=%v err=%v", changed, e)
	}
	if _, changed, e := install(v, raw, f.pk, 4, src, f.now); changed || e != nil {
		t.Fatalf("same: changed=%v err=%v", changed, e)
	}
	old := folder(5)
	f.m.Sequence = 6
	f.m.Version = "v0.2.0-preview.10"
	if _, changed, e := install(v, f.encode(t), f.pk, 4, src, f.now); !changed || e != nil {
		t.Fatalf("upgrade: changed=%v err=%v", changed, e)
	}
	nums, e := sequences(v)
	if e != nil || len(nums) != 2 || nums[0] != 6 || nums[1] != 5 {
		t.Fatal(nums, e)
	}
	r, e := openPlainDir(v, old)
	if e != nil {
		t.Fatal(e)
	}
	defer r.Close()
	if oldMeta, e := inspect(r, f.pk, 5); e != nil || oldMeta.Version != "v0.2.0-preview.9" {
		t.Fatal(oldMeta, e)
	}
	_, _, e = install(v, raw, f.pk, 4, src, f.now)
	expectedError(t, e)
	f.m.Version = "v0.2.0-preview.11"
	_, _, e = install(v, f.encode(t), f.pk, 4, src, f.now)
	expectedError(t, e)
}
func TestRefuseBeforeCommit(t *testing.T) {
	for _, kind := range []string{"bad", "short", "over", "503"} {
		t.Run(kind, func(t *testing.T) {
			f := makeFix(t, 7)
			src, close := f.server(t, kind)
			defer close()
			v, e := os.OpenRoot(t.TempDir())
			if e != nil {
				t.Fatal(e)
			}
			defer v.Close()
			e = v.Mkdir(folder(6), 0700)
			if e != nil {
				t.Fatal(e)
			}
			_, _, e = install(v, f.encode(t), f.pk, 4, src, f.now)
			expectedError(t, e)
			list, e := dirEntries(v)
			if e != nil || len(list) != 1 || list[0].Name() != folder(6) {
				t.Fatal(list, e)
			}
		})
	}
}
func TestBadMetadata(t *testing.T) {
	f := makeFix(t, 5)
	b := f.encode(t)
	_, e := decodeRelease(b, makeFix(t, 5).pk, f.now, true)
	expectedError(t, e)
	var env envelope
	if e = json.Unmarshal(b, &env); e != nil {
		t.Fatal(e)
	}
	env.Payload = append([]byte(" "), env.Payload...)
	b, _ = json.Marshal(env)
	_, e = decodeRelease(b, f.pk, f.now, true)
	expectedError(t, e)
	for _, c := range []struct {
		name string
		mut  func(*release)
	}{
		{"wrong-game", func(m *release) { m.Product = "other" }}, {"no-pck", func(m *release) { m.Files = m.Files[:1] }}, {"duplicate", func(m *release) { m.Files = append(m.Files, m.Files[0]) }},
		{"traversal", func(m *release) { m.Files[0].Name = "../something.exe" }}, {"backslash", func(m *release) { m.Files[0].Name = `..\evil` }},
		{"windows-stream", func(m *release) { m.Files[0].Name = "DrinkTheOcean.exe:stream" }}, {"large", func(m *release) { m.Files[0].Bytes = maxEXE + 1 }},
		{"empty", func(m *release) { m.Files[0].Bytes = 0 }}, {"hash-url", func(m *release) { m.Files[0].SHA = "https://elsewhere/" }},
		{"version-path", func(m *release) { m.Version = "v../" }}, {"expired", func(m *release) { m.Expires = "2020-01-01T00:00:00Z" }},
	} {
		t.Run(c.name, func(t *testing.T) {
			g := makeFix(t, 5)
			c.mut(&g.m)
			_, e := decodeRelease(g.encode(t), g.pk, g.now, true)
			expectedError(t, e)
		})
	}
}
func TestFilesystem(t *testing.T) {
	f := makeFix(t, 5)
	src, close := f.server(t, "")
	defer close()
	path := t.TempDir()
	v, e := os.OpenRoot(path)
	if e != nil {
		t.Fatal(e)
	}
	defer v.Close()
	_, _, e = install(v, f.encode(t), f.pk, 4, src, f.now)
	if e != nil {
		t.Fatal(e)
	}
	sub, e := openPlainDir(v, folder(5))
	if e != nil {
		t.Fatal(e)
	}
	defer sub.Close()
	if e = syncWrite(sub, "bonus.dll", []byte("x")); e != nil {
		t.Fatal(e)
	}
	_, e = inspect(sub, f.pk, 5)
	expectedError(t, e)
	if e = sub.Remove("bonus.dll"); e != nil {
		t.Fatal(e)
	}
	a := f.m.Files[0]
	changed := bytes.Repeat([]byte("X"), int(a.Bytes))
	if e = sub.WriteFile(a.Name, changed, 0600); e != nil {
		t.Fatal(e)
	}
	_, e = inspect(sub, f.pk, 5)
	expectedError(t, e)
}
func TestRefuseLinks(t *testing.T) {
	path := t.TempDir()
	outside := t.TempDir()
	if e := os.Symlink(outside, filepath.Join(path, "versions")); e != nil {
		t.Skip("test needs symlink permission:", e)
	}
	v, e := os.OpenRoot(path)
	if e != nil {
		t.Fatal(e)
	}
	defer v.Close()
	_, e = openPlainDir(v, "versions")
	expectedError(t, e)
	if e = os.WriteFile(filepath.Join(outside, "old"), []byte("old"), 0600); e != nil {
		t.Fatal(e)
	}
	if e = os.Symlink(filepath.Join(outside, "old"), filepath.Join(path, gameEXE)); e != nil {
		t.Fatal(e)
	}
	_, e = openPlainFile(v, gameEXE)
	expectedError(t, e)
}
func TestTransportPolicy(t *testing.T) {
	for _, raw := range []string{"http://127.0.0.1/feed", "https://u:pw@example.com/feed", "https://h/p?other=q", "https://h/feed/../other"} {
		_, e := newSource(raw, &http.Client{})
		expectedError(t, e)
	}
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { http.Redirect(w, r, "/other", 302) }))
	defer server.Close()
	s, e := newSource(server.URL, server.Client())
	if e != nil {
		t.Fatal(e)
	}
	_, e = s.latest()
	expectedError(t, e)
	if _, e = bounded(io.LimitReader(strings.NewReader("abcd"), 4), 3); e == nil {
		t.Fatal("metadata ceiling not enforced")
	}
}
