# Performance mode hotkeys

Performance mode exposes the `whoiscalebbrown.mic-effects-performance` Quickshell IPC target. Add to `~/.config/hypr/hyprland.conf`:

```ini
bind = , F9, exec, qs -c omarchy ipc call whoiscalebbrown.mic-effects-performance verse
bind = , F10, exec, qs -c omarchy ipc call whoiscalebbrown.mic-effects-performance chorus
bind = , F11, exec, qs -c omarchy ipc call whoiscalebbrown.mic-effects-performance adlibPress
bindr = , F11, exec, qs -c omarchy ipc call whoiscalebbrown.mic-effects-performance adlibRelease
```
