//go:build !windows

package main

import "io/fs"

func reparse(fi fs.FileInfo) bool { return fi.Mode()&fs.ModeSymlink != 0 }
func initConsole()                {}
