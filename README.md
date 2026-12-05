# Memento Mori Wallpaper

A zero-overhead, native Windows Memento Mori life-grid wallpaper generator.

Renders a minimal dark weekly life calendar (`expectedYears x 52` weeks) as a crisp PNG using Windows' built-in `System.Drawing` API and updates your desktop wallpaper automatically on a weekly schedule via Windows Task Scheduler—no third-party wallpaper engine or background process required.

## Features

- **Native & lightweight:** Pure PowerShell + GDI+ (`System.Drawing`), 0% idle RAM/CPU.
- **Minimal dark design:** Muted past weeks, glowing current week, faintly outlined future weeks, decade markers, and an optional week counter caption.
- **Silent weekly updates:** Runs hidden via `run-hidden.vbs` on your chosen day/time (default: Monday `00:00`).
- **Missed-run catch-up:** Uses Task Scheduler's `StartWhenAvailable` so if your PC was off or asleep, the wallpaper updates as soon as you boot or wake. Runs on battery too.

## Setup

1. Clone this repository.
2. Run the installer from PowerShell:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```

3. Edit `C:\Users\<You>\MementoMori\config.json` with your birth date and target lifespan:

   ```json
   {
     "birthDate": "2000-01-01",
     "expectedYears": 85,
     "orientation": "landscape",
     "showCaption": true,
     "showDecadeLabels": true,
     "width": 1920,
     "height": 1080
   }
   ```

   Set `width` and `height` to `0` to auto-detect your primary monitor's native resolution.

4. Double-click `run-hidden.vbs` (or run `update-wallpaper.ps1`) to regenerate immediately.

## Uninstall

```powershell
Unregister-ScheduledTask -TaskName MementoMoriWallpaper -Confirm:$false
Remove-Item -Recurse -Force "$env:USERPROFILE\MementoMori"
```
