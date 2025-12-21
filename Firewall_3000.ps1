# Firewall_3000.ps1
# Interactive Midnight-Commander style dual-pane file browser (PowerShell)
# Controls:
#   Up/Down = move selection
#   PageUp/PageDown, Home/End
#   Enter = open folder
#   Backspace = parent folder
#   Tab = switch active pane
#   Q = quit

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Force UTF-8 output so box drawing characters render correctly
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = $utf8NoBom
$OutputEncoding = $utf8NoBom

# ---------- Config ----------
$state = @{
    LeftPath   = "C:\Windows"
    RightPath  = "C:\Program Files"
    ActivePane = "Left"     # "Left" or "Right"
    LeftSel    = 0
    RightSel   = 0
    LeftTop    = 0
    RightTop   = 0
}

# ---------- Console sizing ----------
$raw = $Host.UI.RawUI
$width  = [Math]::Max($raw.WindowSize.Width, 90)
$height = [Math]::Max($raw.WindowSize.Height, 28)

# Layout:
# Row 0 = menu bar
# Row 1..paneBottom = panes
# Row height-2 = function keys
# Row height-1 = status
$paneY      = 1
$paneBottom = $height - 3
$paneHeight = $paneBottom - $paneY + 1

$mid    = [int]($width / 2)
$leftW  = $mid
$rightW = $width - $mid

# Inside each pane:
# line 0 = top border with title
# line 1 = header row
# remaining lines = items
$paneInnerRows = $paneHeight - 3  # items rows (border + header + border = 3)

# ---------- Helpers ----------
function Set-ConsoleBg {
    param([ConsoleColor]$Bg = "DarkBlue")
    $Host.UI.RawUI.BackgroundColor = $Bg
    Clear-Host
}

function Write-At {
    param(
        [int]$x,
        [int]$y,
        [string]$text,
        [ConsoleColor]$fg = "White",
        [ConsoleColor]$bg = $Host.UI.RawUI.BackgroundColor
    )
    if ($x -lt 0 -or $y -lt 0) { return }
    [Console]::SetCursorPosition($x, $y)
    Write-Host $text -ForegroundColor $fg -BackgroundColor $bg
}

function TruncPad {
    param([string]$s, [int]$w)
    if ($null -eq $s) { $s = "" }
    if ($w -le 0) { return "" }
    if ($s.Length -gt $w) { return $s.Substring(0, $w) }
    return $s.PadRight($w)
}

function Draw-Box {
    param(
        [int]$x, [int]$y, [int]$w, [int]$h,
        [ConsoleColor]$fg = "White",
        [ConsoleColor]$bg = $Host.UI.RawUI.BackgroundColor
    )
    if ($w -lt 4 -or $h -lt 3) { return }

    Write-At $x $y ("┌" + ("─" * ($w - 2)) + "┐") $fg $bg
    for ($i = 1; $i -lt ($h - 1); $i++) {
        Write-At $x ($y + $i) ("│" + (" " * ($w - 2)) + "│") $fg $bg
    }
    Write-At $x ($y + $h - 1) ("└" + ("─" * ($w - 2)) + "┘") $fg $bg
}

function Get-Listing {
    param([string]$path)
    # Return a list where directories appear first, then files; include a ".." entry for parent navigation display
    $items = New-Object System.Collections.Generic.List[object]

    # Add virtual parent entry (we handle it on Enter/Backspace)
    $items.Add([pscustomobject]@{
        Name = ".."
        FullName = $path
        PSIsContainer = $true
        Length = 0
        LastWriteTime = Get-Date
        __IsParent = $true
    })

    try {
        $gci = Get-ChildItem -LiteralPath $path -Force -ErrorAction Stop |
            Sort-Object -Property @{Expression = { -not $_.PSIsContainer } }, Name

        foreach ($it in $gci) {
            $items.Add($it)
        }
    } catch {
        # keep just ".."
    }

    return $items
}

function Clamp([int]$v, [int]$min, [int]$max) {
    if ($v -lt $min) { return $min }
    if ($v -gt $max) { return $max }
    return $v
}

function Ensure-Visible {
    param(
        [ref]$sel,
        [ref]$top,
        [int]$count,
        [int]$viewRows
    )
    if ($count -le 0) { $sel.Value = 0; $top.Value = 0; return }

    $sel.Value = Clamp $sel.Value 0 ($count - 1)

    if ($sel.Value -lt $top.Value) {
        $top.Value = $sel.Value
    } elseif ($sel.Value -ge ($top.Value + $viewRows)) {
        $top.Value = $sel.Value - $viewRows + 1
    }

    $maxTop = [Math]::Max(0, $count - $viewRows)
    $top.Value = Clamp $top.Value 0 $maxTop
}

function Render-Header {
    # Menu bar
    Write-At 0 0 (TruncPad (" " * $width) $width) "Black" "Cyan"
    Write-At 2 0 " Left   File   Command   Options   Right " "Black" "Cyan"
}

function Render-Footer {
    Write-At 0 ($height - 2) (TruncPad (" " * $width) $width) "Black" "Cyan"
    Write-At 1 ($height - 2) "F1 Help  TAB Switch  ENTER Open  BKSP Up  ↑↓ Move  Q Quit" "Black" "Cyan"
}

function Render-Status {
    param([string]$msg)

    $status = TruncPad $msg ($width - 2)
    Write-At 0 ($height - 1) (TruncPad (" " * $width) $width) "White" $Host.UI.RawUI.BackgroundColor
    Write-At 1 ($height - 1) $status "White" $Host.UI.RawUI.BackgroundColor
}

function Render-Pane {
    param(
        [string]$path,
        [int]$x,
        [int]$y,
        [int]$w,
        [int]$h,
        [bool]$isActive,
        [int]$sel,
        [int]$top
    )

    Draw-Box $x $y $w $h "White" $Host.UI.RawUI.BackgroundColor

    # Title line inside border (row y)
    $title = " $path "
    $titleFg = if ($isActive) { "Yellow" } else { "Gray" }
    Write-At ($x + 2) $y (TruncPad $title ($w - 4)) $titleFg $Host.UI.RawUI.BackgroundColor

    # Column header (row y+1 inside box)
    $nameW = [Math]::Max(10, $w - 2 - 10 - 12)
    $hdr = (TruncPad "Name" $nameW) + " " + (TruncPad "Size" 9) + " " + (TruncPad "MTime" 11)
    Write-At ($x + 1) ($y + 1) (TruncPad $hdr ($w - 2)) "Black" "Cyan"

    # Listing rows
    $items = Get-Listing $path
    $count = $items.Count
    $viewRows = $h - 3

    for ($row = 0; $row -lt $viewRows; $row++) {
        $idx = $top + $row

        $line = ""
        $isSelected = ($idx -eq $sel)

        if ($idx -ge 0 -and $idx -lt $count) {
            $it = $items[$idx]

            $nm = $it.Name
            if ($it.PSIsContainer -and -not ($it.PSObject.Properties.Name -contains "__IsParent")) {
                $nm = $nm + "\"
            }

            $sz = if ($it.PSObject.Properties.Name -contains "__IsParent") {
                "<UP>"
            } elseif ($it.PSIsContainer) {
                "<DIR>"
            } else {
                [string]$it.Length
            }

            $mt = if ($it.PSObject.Properties.Name -contains "__IsParent") {
                ""
            } else {
                $it.LastWriteTime.ToString("MM-dd HH:mm")
            }

            $line = (TruncPad $nm $nameW) + " " + (TruncPad $sz 9) + " " + (TruncPad $mt 11)
        }

        $fg = "White"
        $bg = $Host.UI.RawUI.BackgroundColor

        if ($isSelected -and $isActive) {
            $fg = "Black"
            $bg = "Gray"
        } elseif ($isSelected -and -not $isActive) {
            $fg = "Black"
            $bg = "DarkGray"
        }

        Write-At ($x + 1) ($y + 2 + $row) (TruncPad $line ($w - 2)) $fg $bg
    }

    return $items
}

function Open-Selection {
    param(
        [string]$paneName # "Left" or "Right"
    )

    $path = if ($paneName -eq "Left") { $state.LeftPath } else { $state.RightPath }
    $sel  = if ($paneName -eq "Left") { $state.LeftSel }  else { $state.RightSel }

    $items = Get-Listing $path
    if ($items.Cou
