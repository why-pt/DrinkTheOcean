//go:build windows

package main

import (
	"io/fs"
	"syscall"
)

func reparse(fi fs.FileInfo) bool {
	d, ok := fi.Sys().(*syscall.Win32FileAttributeData)
	return !ok || d.FileAttributes&syscall.FILE_ATTRIBUTE_REPARSE_POINT != 0 || fi.Mode()&fs.ModeSymlink != 0
}
func initConsole() { syscall.NewLazyDLL("kernel32.dll").NewProc("SetConsoleOutputCP").Call(65001) }
