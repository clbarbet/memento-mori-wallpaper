param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot "config.json"),
    [switch]$NoSetWallpaper
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

# Native Windows API to set wallpaper
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Wallpaper {
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
    public const int SPI_SETDESKWALLPAPER = 20;
    public const int SPIF_UPDATEINIFILE = 0x01;
    public const int SPIF_SENDWININICHANGE = 0x02;
}
"@

function New-RoundedRectPath {
    param([float]$X, [float]$Y, [float]$W, [float]$H, [float]$R)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $R * 2
    if ($d -le 0) {
        $path.AddRectangle([System.Drawing.RectangleF]::new($X, $Y, $W, $H))
        return $path
    }
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc($X + $W - $d, $Y, $d, $d, 270, 90)
    $path.AddArc($X + $W - $d, $Y + $H - $d, $d, $d, 0, 90)
    $path.AddArc($X, $Y + $H - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Color-Hex([string]$hex, [int]$alpha = 255) {
    $hex = $hex.TrimStart('#')
    $r = [Convert]::ToInt32($hex.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($hex.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($hex.Substring(4, 2), 16)
    return [System.Drawing.Color]::FromArgb($alpha, $r, $g, $b)
}

# Load config
$cfg = Get-Content -Raw -Path $ConfigPath | ConvertFrom-Json
$birthDate = [DateTime]::ParseExact($cfg.birthDate, "yyyy-MM-dd", [Globalization.CultureInfo]::InvariantCulture)
$expectedYears = [int]$cfg.expectedYears
$width = [int]$cfg.width
$height = [int]$cfg.height
$showCaption = [bool]$cfg.showCaption
$showDecadeLabels = [bool]$cfg.showDecadeLabels

# Auto-detect native resolution if config sets 0
if ($width -le 0 -or $height -le 0) {
    $vc = Get-CimInstance Win32_VideoController | Where-Object { $_.CurrentHorizontalResolution -gt 0 } | Select-Object -First 1
    if ($vc) {
        $width = [int]$vc.CurrentHorizontalResolution
        $height = [int]$vc.CurrentVerticalResolution
    } else {
        $width = 1920; $height = 1080
    }
}

$weeksPerYear = 52
$totalWeeks = $expectedYears * $weeksPerYear
$today = [DateTime]::Today
$daysLived = ($today - $birthDate).TotalDays
$currentWeekIndex = [Math]::Floor($daysLived / 7.0)
if ($currentWeekIndex -lt 0) { $currentWeekIndex = 0 }
if ($currentWeekIndex -ge $totalWeeks) { $currentWeekIndex = $totalWeeks - 1 }

$weeksLived = $currentWeekIndex + 1
$weeksLeft = [Math]::Max(0, $totalWeeks - $weeksLived)
$pctLived = [Math]::Round(($weeksLived / [double]$totalWeeks) * 100.0, 1)

# Colors (minimal dark matte)
$bgColor       = Color-Hex "#0C0C0E"
$pastColor     = Color-Hex "#5A5A64"
$currentColor  = Color-Hex "#F5F5F7"
$currentGlow   = Color-Hex "#F5F5F7" 55
$futureFill    = Color-Hex "#151519"
$futureStroke  = Color-Hex "#282830"
$labelColor    = Color-Hex "#484852"
$captionColor  = Color-Hex "#7A7A86"
$captionAccent = Color-Hex "#D4D4DC"

# Layout: 85 columns (years) x 52 rows (weeks per year) -> natural ~1.63 aspect ratio for 16:9
$cols = $expectedYears
$rows = $weeksPerYear

# Margins (leave a bit extra at bottom for Windows taskbar + caption)
$padX = [Math]::Round($width * 0.085)
$padTop = [Math]::Round($height * 0.095)
$padBottom = [Math]::Round($height * 0.145)

$availW = $width - (2 * $padX)
$availH = $height - $padTop - $padBottom

# Decade visual breathing room: add subtle extra gap every 10 years
$decadeGaps = [Math]::Floor(($cols - 1) / 10)
$decadeGapRatio = 0.55  # in cell-pitch units

# Compute uniform pitch so cells are perfect squares
$pitchW = $availW / ($cols + $decadeGaps * $decadeGapRatio)
$pitchH = $availH / $rows
$pitch = [Math]::Min($pitchW, $pitchH)

$cellSize = [float]([Math]::Max(3.0, $pitch * 0.68))
$cornerR  = [float]([Math]::Min(2.2, $cellSize * 0.28))
$decadeExtraPx = [float]($pitch * $decadeGapRatio)

$gridW = ($cols - 1) * $pitch + $decadeGaps * $decadeExtraPx + $cellSize
$gridH = ($rows - 1) * $pitch + $cellSize

$originX = [float](($width - $gridW) / 2.0)
$originY = [float]($padTop + ($availH - $gridH) / 2.0)

# Create bitmap
$bmp = New-Object System.Drawing.Bitmap($width, $height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

$g.Clear($bgColor)

$pastBrush    = New-Object System.Drawing.SolidBrush($pastColor)
$currentBrush = New-Object System.Drawing.SolidBrush($currentColor)
$glowBrush    = New-Object System.Drawing.SolidBrush($currentGlow)
$futureBrush  = New-Object System.Drawing.SolidBrush($futureFill)
$futurePen    = New-Object System.Drawing.Pen($futureStroke, 1.0)

for ($y = 0; $y -lt $cols; $y++) {
    $decadesPassed = [Math]::Floor($y / 10)
    $xPos = [float]($originX + $y * $pitch + $decadesPassed * $decadeExtraPx)

    for ($w = 0; $w -lt $rows; $w++) {
        $idx = $y * $rows + $w
        $yPos = [float]($originY + $w * $pitch)

        if ($idx -lt $currentWeekIndex) {
            $p = New-RoundedRectPath $xPos $yPos $cellSize $cellSize $cornerR
            $g.FillPath($pastBrush, $p)
            $p.Dispose()
        } elseif ($idx -eq $currentWeekIndex) {
            # Soft glow halo + bright square
            $halo = 3.0
            $gp = New-RoundedRectPath ($xPos - $halo) ($yPos - $halo) ($cellSize + 2 * $halo) ($cellSize + 2 * $halo) ($cornerR + 2.0)
            $g.FillPath($glowBrush, $gp)
            $gp.Dispose()

            $p = New-RoundedRectPath $xPos $yPos $cellSize $cellSize $cornerR
            $g.FillPath($currentBrush, $p)
            $p.Dispose()
        } else {
            $p = New-RoundedRectPath $xPos $yPos $cellSize $cellSize $cornerR
            $g.FillPath($futureBrush, $p)
            $g.DrawPath($futurePen, $p)
            $p.Dispose()
        }
    }
}

# Subtle decade markers along the top (0, 10, 20, ... 80)
if ($showDecadeLabels) {
    $labelFont = New-Object System.Drawing.Font("Cascadia Mono", 8.5, [System.Drawing.FontStyle]::Regular)
    $labelBrush = New-Object System.Drawing.SolidBrush($labelColor)
    $sfTop = New-Object System.Drawing.StringFormat
    $sfTop.Alignment = [System.Drawing.StringAlignment]::Near

    for ($d = 0; $d -lt $cols; $d += 10) {
        $decadesPassed = [Math]::Floor($d / 10)
        $xPos = [float]($originX + $d * $pitch + $decadesPassed * $decadeExtraPx)
        $g.DrawString("$d", $labelFont, $labelBrush, $xPos - 1, $originY - 22, $sfTop)
    }

    $sfTop.Dispose()
    $labelBrush.Dispose()
    $labelFont.Dispose()
}

# Minimal caption below the grid
if ($showCaption) {
    $capFont = New-Object System.Drawing.Font("Cascadia Mono", 10.0, [System.Drawing.FontStyle]::Regular)
    $capBrush = New-Object System.Drawing.SolidBrush($captionColor)
    $sfCenter = New-Object System.Drawing.StringFormat
    $sfCenter.Alignment = [System.Drawing.StringAlignment]::Center

    $dot = [char]0x00B7
    $caption = ("WEEK {0:N0} / {1:N0}   $dot   {2:N0} LEFT   $dot   {3:0.0}%" -f $weeksLived, $totalWeeks, $weeksLeft, $pctLived)
    $capY = [float]($originY + $gridH + 22)
    $g.DrawString($caption, $capFont, $capBrush, [float]($width / 2.0), $capY, $sfCenter)

    $sfCenter.Dispose()
    $capBrush.Dispose()
    $capFont.Dispose()
}

# Cleanup drawing resources
$pastBrush.Dispose()
$currentBrush.Dispose()
$glowBrush.Dispose()
$futureBrush.Dispose()
$futurePen.Dispose()
$g.Dispose()

# Save PNG
$outPath = Join-Path $PSScriptRoot "memento-mori.png"
$bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

if (-not $NoSetWallpaper) {
    # Ensure Fill/Center wallpaper style so it isn't stretched weirdly
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name WallpaperStyle -Value "10"
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name TileWallpaper -Value "0"

    $ok = [Wallpaper]::SystemParametersInfo(
        [Wallpaper]::SPI_SETDESKWALLPAPER,
        0,
        $outPath,
        [Wallpaper]::SPIF_UPDATEINIFILE -bor [Wallpaper]::SPIF_SENDWININICHANGE
    )
    if (-not $ok) {
        throw "SystemParametersInfo failed to set wallpaper."
    }
}

Write-Output "Generated $outPath (Week $weeksLived / $totalWeeks, $pctLived%)"
