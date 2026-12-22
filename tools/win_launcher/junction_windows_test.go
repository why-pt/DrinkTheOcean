//go:build windows

package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

func TestWindowsJunctionRefused(t *testing.T) {
	base, target := t.TempDir(), t.TempDir()
	// Fixed relative link name; temporary paths are provided by the test runner.
	c := exec.Command("cmd.exe", "/d", "/c", "mklink", "/J", "versions", target)
	c.Dir = base
	if out, e := c.CombinedOutput(); e != nil {
		t.Skipf("NTFS junctions unavailable: %v %s", e, out)
	}
	r, e := os.OpenRoot(base)
	if e != nil {
		t.Fatal(e)
	}
	defer r.Close()
	_, e = openPlainDir(r, "versions")
	expectedError(t, e)
	dir, e := os.ReadDir(filepath.Join(base, "versions"))
	if e != nil || len(dir) != 0 {
		t.Fatal(dir, e)
	}
}
