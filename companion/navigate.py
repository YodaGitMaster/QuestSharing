"""Quest Sharing Windows steering companion; standard library only, starts disarmed."""
import argparse
import math
import os
import time
from dataclasses import dataclass


@dataclass(frozen=True)
class Frame:
    sequence: int
    flags: int
    error: float
    distance: float


def decode_colors(colors):
    """Decode BetaTelemetry protocol v1; reject altered, partial or unrelated pixels."""
    if len(colors) != 5 or tuple(colors[0]) != (33, 212, 99) or tuple(colors[1]) != (221, 51, 173):
        return None
    data = [value for color in colors[2:] for value in color]
    if len(data) != 9 or any(type(v) is not int or not 0 <= v <= 255 for v in data):
        return None
    checksum = 0
    for value in data[:8]:
        checksum ^= value
    if checksum != data[8] or data[0] != 1 or data[3] & ~7:
        return None
    angle = data[4] + 256 * data[5]
    return Frame(data[1] + 256 * data[2], data[3], angle / 65535 * math.tau - math.pi,
                 (data[6] + 256 * data[7]) / 10)


class Controller:
    """Pure feedback policy, also exercised by the offline movement simulation."""
    def __init__(self):
        self.armed = False
        self.sequence = None
        self.changed_at = None
        self.live_frames = 0
        self.progress_at = None
        self.turn_at = None
        self.turn_error = None

    def stop(self, reason):
        self.armed = False
        self.progress_at = None
        self.turn_at = self.turn_error = None
        return set(), reason

    def step(self, packet, now, focused=True, toggle=False, stop=False):
        if stop:
            return self.stop("Stopped")
        if not focused:
            self.live_frames = 0
            return self.stop("Focus WoW; controller disarmed")
        if packet is None:
            self.live_frames = 0
            return self.stop("Waiting for the Beta data strip; controller disarmed")
        if not (math.isfinite(packet.error) and math.isfinite(packet.distance)):
            return self.stop("Invalid direction data; controller disarmed")
        if self.changed_at is None or now - self.changed_at > 0.75:
            self.live_frames = 0
        if self.sequence != packet.sequence:
            delta = (packet.sequence - self.sequence) % 65536 if self.sequence is not None else 1
            if delta > 32767:
                self.sequence = packet.sequence
                self.live_frames = 0
                return self.stop("Telemetry restarted; controller disarmed")
            self.sequence = packet.sequence
            self.changed_at = now
            self.live_frames += 1
        if self.changed_at is None or now - self.changed_at > 0.75:
            return self.stop("Telemetry stopped updating; controller disarmed")
        if not packet.flags & 1 or packet.flags & 2:
            return self.stop("No usable walking guidance, or game paused; controller disarmed")
        if toggle:
            if self.armed:
                return self.stop("Stopped; press F8 to start again")
            if self.live_frames < 2:
                return set(), "Waiting for live telemetry before starting"
            self.armed = True
        if not self.armed:
            return set(), "Ready: focus WoW and press F8 to start; F9 or Escape exits"
        if packet.distance <= 2.5:
            self.progress_at = None
            self.turn_at = self.turn_error = None
            return set(), "At the next turn; waiting for SPF to advance"
        keys = set()
        if packet.error > 0.12:
            keys.add("LEFT")
        elif packet.error < -0.12:
            keys.add("RIGHT")
        if abs(packet.error) < 0.65:
            keys.add("W")
        if keys & {"LEFT", "RIGHT"}:
            if self.turn_at is None or self.turn_error is None or abs(packet.error - self.turn_error) > 0.015:
                self.turn_at, self.turn_error = now, packet.error
            elif now - self.turn_at > 6:
                return self.stop("No heading progress for 6 seconds; stopped, check turn-key bindings")
        else:
            self.turn_at = self.turn_error = None
        if "W" in keys:
            if self.progress_at is None or packet.flags & 4:
                self.progress_at = now
            elif now - self.progress_at > 6:
                return self.stop("No position progress for 6 seconds; stopped, press F8 to retry")
        else:
            self.progress_at = None
        return keys, "Steering with W and arrow keys; F9 or Escape exits"


class Windows:
    SCANS = {"W": (0x11, False), "LEFT": (0x4B, True), "RIGHT": (0x4D, True)}

    def __init__(self, dry_run=False):
        import ctypes as ct
        from ctypes import wintypes as wt
        self.ct, self.wt = ct, wt
        self.user = ct.WinDLL("user32", use_last_error=True)
        self.gdi = ct.WinDLL("gdi32", use_last_error=True)
        self.kernel = ct.WinDLL("kernel32", use_last_error=True)
        self.held, self.dry_run, self.old_keys = set(), dry_run, set()

        class Mouse(ct.Structure):
            _fields_ = [("dx", wt.LONG), ("dy", wt.LONG), ("mouseData", wt.DWORD),
                        ("dwFlags", wt.DWORD), ("time", wt.DWORD), ("extra", ct.c_size_t)]

        class Keyboard(ct.Structure):
            _fields_ = [("vk", wt.WORD), ("scan", wt.WORD), ("flags", wt.DWORD),
                        ("time", wt.DWORD), ("extra", ct.c_size_t)]

        class Body(ct.Union):
            _fields_ = [("mouse", Mouse), ("keyboard", Keyboard)]

        class Input(ct.Structure):
            _fields_ = [("kind", wt.DWORD), ("body", Body)]

        self.Input, self.Keyboard = Input, Keyboard
        assert ct.sizeof(Input) in (28, 40), "Unexpected Windows INPUT layout"
        self.user.SendInput.argtypes = (wt.UINT, ct.POINTER(Input), ct.c_int)
        self.user.SendInput.restype = wt.UINT
        self.user.GetForegroundWindow.restype = wt.HWND
        self.user.GetWindowThreadProcessId.argtypes = (wt.HWND, ct.POINTER(wt.DWORD))
        self.user.ClientToScreen.argtypes = (wt.HWND, ct.POINTER(wt.POINT))
        self.user.GetDC.argtypes = (wt.HWND,)
        self.user.GetDC.restype = wt.HDC
        self.user.ReleaseDC.argtypes = (wt.HWND, wt.HDC)
        self.gdi.GetPixel.argtypes = (wt.HDC, ct.c_int, ct.c_int)
        self.gdi.GetPixel.restype = wt.DWORD
        self.kernel.OpenProcess.argtypes = (wt.DWORD, wt.BOOL, wt.DWORD)
        self.kernel.OpenProcess.restype = wt.HANDLE
        self.kernel.QueryFullProcessImageNameW.argtypes = (wt.HANDLE, wt.DWORD, wt.LPWSTR, ct.POINTER(wt.DWORD))
        self.kernel.CloseHandle.argtypes = (wt.HANDLE,)
        self.user.GetAsyncKeyState.argtypes = (ct.c_int,)
        self.user.GetAsyncKeyState.restype = wt.SHORT
        try:
            self.user.SetProcessDpiAwarenessContext.argtypes = (ct.c_void_p,)
            if not self.user.SetProcessDpiAwarenessContext(ct.c_void_p(-4)):
                self.user.SetProcessDPIAware()
        except AttributeError:
            self.user.SetProcessDPIAware()
        # Console close/Ctrl+C can terminate Python before its main finally block runs.
        callback_type = ct.WINFUNCTYPE(wt.BOOL, wt.DWORD)

        def console_close(_event):
            try:
                self.apply(set())
            except Exception:
                pass
            return False

        self.close_callback = callback_type(console_close)
        self.kernel.SetConsoleCtrlHandler.argtypes = (callback_type, wt.BOOL)
        self.kernel.SetConsoleCtrlHandler(self.close_callback, True)

    def hotkeys(self):
        keys = {key for key in (0x77, 0x78, 0x1B, 0x0D, 0x10, 0x11, 0x12)
                if self.user.GetAsyncKeyState(key) & 0x8000}
        toggle = 0x77 in keys and 0x77 not in self.old_keys  # F8, rising edge only
        exit_now = bool(keys & {0x78, 0x1B})  # F9 or Escape
        interrupt = bool(keys & {0x0D, 0x10, 0x11, 0x12})  # chat or modifier keys
        self.old_keys = keys
        return toggle, exit_now, interrupt

    def window(self):
        ct, wt = self.ct, self.wt
        hwnd = self.user.GetForegroundWindow()
        if not hwnd:
            return None
        pid = wt.DWORD()
        self.user.GetWindowThreadProcessId(hwnd, ct.byref(pid))
        process = self.kernel.OpenProcess(0x1000, False, pid.value)
        if not process:
            return None
        try:
            size = wt.DWORD(32768)
            path = ct.create_unicode_buffer(size.value)
            if not self.kernel.QueryFullProcessImageNameW(process, 0, path, ct.byref(size)):
                return None
            name = os.path.basename(path.value).lower()
            return hwnd if name in {"wow.exe", "wowclassic.exe", "wowf.exe"} else None
        finally:
            self.kernel.CloseHandle(process)

    def read(self, hwnd):
        point = self.wt.POINT(0, 0)
        if not self.user.ClientToScreen(hwnd, self.ct.byref(point)):
            return None
        dc = self.user.GetDC(None)
        if not dc:
            return None
        try:
            colors = []
            for i in range(5):
                rgb = self.gdi.GetPixel(dc, point.x + 12 + i * 8, point.y + 12)
                if rgb == 0xFFFFFFFF:
                    return None
                colors.append((rgb & 255, (rgb >> 8) & 255, (rgb >> 16) & 255))
            return decode_colors(colors)
        finally:
            self.user.ReleaseDC(None, dc)

    def send(self, name, down):
        scan, extended = self.SCANS[name]
        item = self.Input()
        item.kind = 1
        item.body.keyboard = self.Keyboard(0, scan, 0x8 | (0x1 if extended else 0) | (0 if down else 0x2), 0, 0)
        if not self.dry_run and self.user.SendInput(1, self.ct.byref(item), self.ct.sizeof(item)) != 1:
            raise RuntimeError("Windows blocked keyboard input; run WoW and the companion at the same privilege level.")

    def apply(self, keys):
        for name in sorted(self.held - keys):
            self.send(name, False)
            self.held.discard(name)
        for name in sorted(keys - self.held):
            self.send(name, True)
            self.held.add(name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="read telemetry and print desired keys without pressing them")
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("Run this companion on the Windows PC running WoW.")
    backend, policy = Windows(args.dry_run), Controller()
    print("Quest Sharing Windows navigation — starts DISARMED.", flush=True)
    print("Enable both Beta switches, set a waypoint, focus WoW, then F8. F9/Escape exits.", flush=True)
    if args.dry_run:
        print("DRY RUN: no keyboard input will be sent.", flush=True)
    previous = None
    try:
        while True:
            toggle, exit_now, interrupt = backend.hotkeys()
            if exit_now:
                break
            hwnd = backend.window()
            packet = backend.read(hwnd) if hwnd else None
            keys, message = policy.step(packet, time.monotonic(), focused=bool(hwnd), toggle=toggle, stop=interrupt)
            if keys and backend.user.GetForegroundWindow() != hwnd:
                keys, message = policy.stop("Focus changed; controller disarmed")
            backend.apply(keys)
            notice = (message, tuple(sorted(keys)))
            if notice != previous:
                print(message + (" [" + ", ".join(sorted(keys)) + "]" if args.dry_run else ""), flush=True)
                previous = notice
            time.sleep(0.05)
    except KeyboardInterrupt:
        pass
    finally:
        backend.apply(set())
        print("Stopped; movement keys released.", flush=True)


if __name__ == "__main__":
    main()
