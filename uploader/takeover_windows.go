//go:build windows

package main

import (
	"fmt"
	"path/filepath"
	"strings"
	"syscall"
	"time"
	"unsafe"

	"golang.org/x/sys/windows"
)

// takeOver lets a newer version of this app replace an older one that still sits beside the clock: it asks the old one to
// quit (the same as its own Quit), ends it if it does not, and becomes the one instance. A copy of the same or a newer
// version is left alone. True when this copy may run now.
func takeOver(log *Logger) bool {
	win, pid, old := runningApp()
	if pid == 0 || !newer(version, old) {
		return false
	}
	log.Printf("version %s takes over from %s", version, old)
	const wmClose = 0x0010
	windows.NewLazySystemDLL("user32.dll").NewProc("PostMessageW").Call(uintptr(win), wmClose, 0, 0)
	if p, err := windows.OpenProcess(windows.SYNCHRONIZE|windows.PROCESS_TERMINATE, false, pid); err == nil {
		if r, _ := windows.WaitForSingleObject(p, 5000); r != windows.WAIT_OBJECT_0 {
			_ = windows.TerminateProcess(p, 0)
			_, _ = windows.WaitForSingleObject(p, 2000)
		}
		windows.CloseHandle(p)
	} else {
		time.Sleep(3 * time.Second)
	}
	return singleInstance()
}

// runningApp finds the tray window of another copy of this app, under its present or its old name.
func runningApp() (win windows.HWND, pid uint32, ver string) {
	cb := syscall.NewCallback(func(h windows.HWND, _ uintptr) uintptr {
		var class [64]uint16
		if _, err := windows.GetClassName(h, &class[0], int32(len(class))); err != nil || windows.UTF16ToString(class[:]) != "SystrayClass" {
			return 1
		}
		var id uint32
		if _, err := windows.GetWindowThreadProcessId(h, &id); err != nil || id == windows.GetCurrentProcessId() {
			return 1
		}
		path := imageOf(id)
		base := strings.ToLower(filepath.Base(path))
		if !strings.HasPrefix(base, "vortexuploader") && !strings.HasPrefix(base, "phoenixuploader") {
			return 1
		}
		win, pid, ver = h, id, fileVersion(path)
		return 0
	})
	_ = windows.EnumWindows(cb, nil)
	return
}

func imageOf(pid uint32) string {
	p, err := windows.OpenProcess(windows.PROCESS_QUERY_LIMITED_INFORMATION, false, pid)
	if err != nil {
		return ""
	}
	defer windows.CloseHandle(p)
	buf := make([]uint16, 1024)
	n := uint32(len(buf))
	if windows.QueryFullProcessImageName(p, 0, &buf[0], &n) != nil {
		return ""
	}
	return windows.UTF16ToString(buf[:n])
}

// fileVersion reads "1.3.0" from an exe's version resource; "0.0.0" when it has none.
func fileVersion(path string) string {
	size, err := windows.GetFileVersionInfoSize(path, nil)
	if err != nil || size == 0 {
		return "0.0.0"
	}
	buf := make([]byte, size)
	if windows.GetFileVersionInfo(path, 0, size, unsafe.Pointer(&buf[0])) != nil {
		return "0.0.0"
	}
	var fixed *windows.VS_FIXEDFILEINFO
	var n uint32
	if windows.VerQueryValue(unsafe.Pointer(&buf[0]), `\`, unsafe.Pointer(&fixed), &n) != nil || fixed == nil {
		return "0.0.0"
	}
	return fmt.Sprintf("%d.%d.%d", fixed.FileVersionMS>>16, fixed.FileVersionMS&0xffff, fixed.FileVersionLS>>16)
}
