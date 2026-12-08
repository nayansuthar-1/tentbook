# Recreate the small launcher and PWA assets from one geometric TentBook mark.
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$workspace = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$orange = [System.Drawing.ColorTranslator]::FromHtml('#D9480F')
$white = [System.Drawing.Color]::White

function Save-Icon([int]$size, [string]$destination) {
    $bitmap = New-Object System.Drawing.Bitmap($size, $size)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.Clear($orange)
    $brush = New-Object System.Drawing.SolidBrush($white)
    $stroke = New-Object System.Drawing.Pen($white, ([single]($size * 0.07)))
    $stroke.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $stroke.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $stroke.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    try {
        # Tent canopy above an open book; both strokes stay inside maskable safe area.
        $graphics.DrawLines($stroke, [System.Drawing.PointF[]]@(
            [System.Drawing.PointF]::new($size * 0.23, $size * 0.53),
            [System.Drawing.PointF]::new($size * 0.50, $size * 0.22),
            [System.Drawing.PointF]::new($size * 0.77, $size * 0.53)
        ))
        $graphics.DrawLine($stroke, $size * 0.30, $size * 0.54, $size * 0.70, $size * 0.54)
        $graphics.FillPolygon($brush, [System.Drawing.PointF[]]@(
            [System.Drawing.PointF]::new($size * 0.19, $size * 0.66),
            [System.Drawing.PointF]::new($size * 0.47, $size * 0.71),
            [System.Drawing.PointF]::new($size * 0.47, $size * 0.83),
            [System.Drawing.PointF]::new($size * 0.19, $size * 0.78)
        ))
        $graphics.FillPolygon($brush, [System.Drawing.PointF[]]@(
            [System.Drawing.PointF]::new($size * 0.53, $size * 0.71),
            [System.Drawing.PointF]::new($size * 0.81, $size * 0.66),
            [System.Drawing.PointF]::new($size * 0.81, $size * 0.78),
            [System.Drawing.PointF]::new($size * 0.53, $size * 0.83)
        ))
        $bitmap.Save($destination, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $stroke.Dispose()
        $brush.Dispose()
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

$android = Join-Path $workspace 'app/android/app/src/main/res'
foreach ($entry in @(
    @('mipmap-mdpi', 48), @('mipmap-hdpi', 72), @('mipmap-xhdpi', 96),
    @('mipmap-xxhdpi', 144), @('mipmap-xxxhdpi', 192)
)) {
    Save-Icon $entry[1] (Join-Path $android "$($entry[0])/ic_launcher.png")
}
foreach ($client in @('app', 'admin')) {
    $web = Join-Path $workspace "$client/web"
    Save-Icon 32 (Join-Path $web 'favicon.png')
    foreach ($size in @(192, 512)) {
        Save-Icon $size (Join-Path $web "icons/Icon-$size.png")
        Save-Icon $size (Join-Path $web "icons/Icon-maskable-$size.png")
    }
}

$iosIcons = Join-Path $workspace 'app/ios/Runner/Assets.xcassets/AppIcon.appiconset'
if (Test-Path -LiteralPath (Join-Path $iosIcons 'Contents.json')) {
    $manifest = Get-Content -LiteralPath (Join-Path $iosIcons 'Contents.json') -Raw | ConvertFrom-Json
    foreach ($entry in $manifest.images) {
        if (-not $entry.filename) { continue }
        $points = [double]($entry.size.Split('x')[0])
        $scale = [double]($entry.scale.TrimEnd('x'))
        $pixels = [int][Math]::Round($points * $scale)
        Save-Icon $pixels (Join-Path $iosIcons $entry.filename)
    }
}
