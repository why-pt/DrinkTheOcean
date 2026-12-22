package main

import (
	"crypto/sha256"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func offlineFixture(t *testing.T) string {
	t.Helper()
	dir := t.TempDir()
	original := bundledAssets
	t.Cleanup(func() { bundledAssets = original })
	bundledAssets = nil
	for _, name := range []string{gameEXE, gamePCK} {
		payload := []byte("ordinary non-executable QA data for " + name)
		if e := os.WriteFile(filepath.Join(dir, name), payload, 0600); e != nil {
			t.Fatal(e)
		}
		bundledAssets = append(bundledAssets, asset{Name: name, Bytes: int64(len(payload)), SHA: fmt.Sprintf("%x", sha256.Sum256(payload))})
	}
	return dir
}

func TestOfflineVerifyAndSameSizeCorruption(t *testing.T) {
	base := offlineFixture(t)
	for _, cmd := range []string{"verify", "self-test"} {
		if e := run(base, cmd); e != nil {
			t.Fatal(e)
		}
	}
	if _, e := os.Stat(filepath.Join(base, "logs")); !os.IsNotExist(e) {
		t.Fatal("verify must not write a log")
	}
	p := filepath.Join(base, gamePCK)
	data, e := os.ReadFile(p)
	if e != nil {
		t.Fatal(e)
	}
	data[len(data)-1] ^= 1
	if e = os.WriteFile(p, data, 0600); e != nil {
		t.Fatal(e)
	}
	for _, cmd := range []string{"verify", "play", "log", "base", "previous"} {
		if e = run(base, cmd); e == nil || !strings.Contains(e.Error(), gamePCK) {
			t.Fatalf("%s failed to identify damaged PCK: %v", cmd, e)
		}
	}
	if _, e = os.Stat(filepath.Join(base, "logs")); !os.IsNotExist(e) {
		t.Fatal("must not create a log before validation")
	}
	if e = os.Remove(p); e != nil {
		t.Fatal(e)
	}
	if e = run(base, "play"); e == nil {
		t.Fatal("missing pair accepted")
	}
}
func TestOfflineNoFeedOrUnexpectedFolders(t *testing.T) {
	base := offlineFixture(t)
	if err := run(base, "update"); err == nil {
		t.Fatal("test binaries must not have a production feed")
	}
	if _, err := os.Stat(filepath.Join(base, "versions")); !os.IsNotExist(err) {
		t.Fatal("offline update created versions directory")
	}
}
func TestIsolatedUniqueLogs(t *testing.T) {
	base := t.TempDir()
	r, e := os.OpenRoot(base)
	if e != nil {
		t.Fatal(e)
	}
	defer r.Close()
	a, e := newLogPath(base, r)
	if e != nil {
		t.Fatal(e)
	}
	b, e := newLogPath(base, r)
	if e != nil {
		t.Fatal(e)
	}
	if a == b || filepath.Dir(a) != filepath.Join(base, "logs") || filepath.Ext(a) != ".log" {
		t.Fatalf("bad or reused log filename: %q, %q", a, b)
	}
	if fi, e := os.Stat(a); e != nil || !fi.Mode().IsRegular() || fi.Size() != 0 {
		t.Fatal("reserved log not a new regular file", e)
	}
}
