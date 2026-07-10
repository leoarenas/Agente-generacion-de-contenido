param(
    [Parameter(Mandatory = $true)]
    [string]$RunDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

function Ensure-Directory {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -ItemType Directory -Path $Path | Out-Null
    }
}

function Get-JpegBytes {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [int]$Quality = 92
    )

    $jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() |
        Where-Object { $_.MimeType -eq "image/jpeg" } |
        Select-Object -First 1
    $encoder = [System.Drawing.Imaging.Encoder]::Quality
    $encoderParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $encoderParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter($encoder, [int64]$Quality)
    $stream = New-Object System.IO.MemoryStream
    $Bitmap.Save($stream, $jpegCodec, $encoderParams)
    $bytes = $stream.ToArray()
    $stream.Dispose()
    $encoderParams.Dispose()
    return $bytes
}

function Save-CarouselPdf {
    param(
        [string]$PdfPath,
        [array]$Pages
    )

    $fs = [System.IO.File]::Open($PdfPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
    $writer = New-Object System.IO.BinaryWriter($fs, [System.Text.Encoding]::ASCII)
    $offsets = New-Object System.Collections.Generic.List[int64]
    $objects = New-Object System.Collections.Generic.List[byte[]]
    $null = $writer.Write([System.Text.Encoding]::ASCII.GetBytes("%PDF-1.4`n%PDFGEN`n"))

    $pageCount = $Pages.Count
    $nextId = 3
    $pageObjectIds = @()
    foreach ($page in $Pages) {
        $pageObjectIds += $nextId
        $nextId += 3
    }

    $pagesKids = ($pageObjectIds | ForEach-Object { "$_ 0 R" }) -join " "
    $objects.Add([System.Text.Encoding]::ASCII.GetBytes("1 0 obj`n<< /Type /Catalog /Pages 2 0 R >>`nendobj`n")) | Out-Null
    $objects.Add([System.Text.Encoding]::ASCII.GetBytes("2 0 obj`n<< /Type /Pages /Count $pageCount /Kids [ $pagesKids ] >>`nendobj`n")) | Out-Null

    for ($i = 0; $i -lt $Pages.Count; $i++) {
        $page = $Pages[$i]
        $baseId = $pageObjectIds[$i]
        $contentId = $baseId + 1
        $imageId = $baseId + 2
        $width = $page.Width
        $height = $page.Height
        $jpg = $page.JpegBytes
        $content = "q $width 0 0 $height 0 0 cm /Im0 Do Q"
        $contentBytes = [System.Text.Encoding]::ASCII.GetBytes($content)

        $pageObj = @"
$baseId 0 obj
<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $width $height] /Resources << /XObject << /Im0 $imageId 0 R >> >> /Contents $contentId 0 R >>
endobj
"@
        $contentObjHeader = "$contentId 0 obj`n<< /Length $($contentBytes.Length) >>`nstream`n"
        $contentObjFooter = "`nendstream`nendobj`n"
        $imageObjHeader = "$imageId 0 obj`n<< /Type /XObject /Subtype /Image /Width $width /Height $height /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length $($jpg.Length) >>`nstream`n"
        $imageObjFooter = "`nendstream`nendobj`n"

        $objects.Add([System.Text.Encoding]::ASCII.GetBytes($pageObj)) | Out-Null
        $objects.Add([System.Text.Encoding]::ASCII.GetBytes($contentObjHeader) + $contentBytes + [System.Text.Encoding]::ASCII.GetBytes($contentObjFooter)) | Out-Null
        $objects.Add([System.Text.Encoding]::ASCII.GetBytes($imageObjHeader) + $jpg + [System.Text.Encoding]::ASCII.GetBytes($imageObjFooter)) | Out-Null
    }

    foreach ($obj in $objects) {
        $offsets.Add($fs.Position) | Out-Null
        $writer.Write($obj)
    }

    $xrefPosition = $fs.Position
    $writer.Write([System.Text.Encoding]::ASCII.GetBytes("xref`n0 $($objects.Count + 1)`n"))
    $writer.Write([System.Text.Encoding]::ASCII.GetBytes("0000000000 65535 f `n"))
    foreach ($offset in $offsets) {
        $writer.Write([System.Text.Encoding]::ASCII.GetBytes(("{0:0000000000} 00000 n `n" -f $offset)))
    }

    $trailer = "trailer`n<< /Size $($objects.Count + 1) /Root 1 0 R >>`nstartxref`n$xrefPosition`n%%EOF"
    $writer.Write([System.Text.Encoding]::ASCII.GetBytes($trailer))
    $writer.Flush()
    $writer.Dispose()
    $fs.Dispose()
}

function New-Theme {
    return @{
        Bg = [System.Drawing.Color]::FromArgb(255,255,255,255)
        Black = [System.Drawing.Color]::FromArgb(255,17,17,17)
        Magenta = [System.Drawing.Color]::FromArgb(255,242,13,250)
        Lavender = [System.Drawing.Color]::FromArgb(255,243,182,246)
        LightGray = [System.Drawing.Color]::FromArgb(255,242,242,242)
        MidGray = [System.Drawing.Color]::FromArgb(255,95,95,95)
        Border = [System.Drawing.Color]::FromArgb(255,223,223,223)
    }
}

function Draw-PageMarker {
    param($g, $theme, [string]$section)
    $markerFont = New-Object System.Drawing.Font("Arial", 20, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $markerBrush = New-Object System.Drawing.SolidBrush($theme.Magenta)
    $g.DrawString($section, $markerFont, $markerBrush, 930, 48)
    $markerFont.Dispose()
    $markerBrush.Dispose()
}

function Draw-Card {
    param(
        $g, $theme,
        [int]$x, [int]$y, [int]$w, [int]$h,
        [string]$header, [string[]]$lines,
        [ValidateSet("wrong","right","signal","step")] [string]$mode
    )

    $bgBrush = New-Object System.Drawing.SolidBrush($theme.LightGray)
    $borderPen = New-Object System.Drawing.Pen($theme.Border, 2)
    $textBrush = New-Object System.Drawing.SolidBrush($theme.Black)
    $mutedBrush = New-Object System.Drawing.SolidBrush($theme.MidGray)
    $accentBrush = New-Object System.Drawing.SolidBrush($theme.Magenta)
    $headerFont = New-Object System.Drawing.Font("Arial", 28, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $lineFont = New-Object System.Drawing.Font("Arial", 22, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)

    $g.FillRectangle($bgBrush, $x, $y, $w, $h)
    $g.DrawRectangle($borderPen, $x, $y, $w, $h)
    $g.DrawString($header, $headerFont, $textBrush, $x + 24, $y + 20)
    $g.FillRectangle($accentBrush, $x + 24, $y + 64, 70, 5)

    switch ($mode) {
        "wrong" {
            $pen = New-Object System.Drawing.Pen($theme.Black, 6)
            $g.DrawRectangle($pen, $x + $w - 140, $y + 28, 26, 26)
            $g.DrawRectangle($pen, $x + $w - 98, $y + 28, 26, 26)
            $g.DrawRectangle($pen, $x + $w - 56, $y + 28, 26, 26)
            $pen.Dispose()
        }
        "right" {
            $pen = New-Object System.Drawing.Pen($theme.Black, 6)
            $g.DrawLine($pen, $x + $w - 128, $y + 42, $x + $w - 78, $y + 42)
            $g.DrawLine($pen, $x + $w - 78, $y + 42, $x + $w - 58, $y + 24)
            $g.DrawLine($pen, $x + $w - 78, $y + 42, $x + $w - 58, $y + 60)
            $pen.Dispose()
        }
        "signal" {
            $pen = New-Object System.Drawing.Pen($theme.Black, 6)
            $g.DrawEllipse($pen, $x + $w - 90, $y + 20, 42, 42)
            $g.FillEllipse($accentBrush, $x + $w - 76, $y + 34, 14, 14)
            $pen.Dispose()
        }
        "step" {
            $pen = New-Object System.Drawing.Pen($theme.Black, 6)
            $g.DrawArc($pen, $x + $w - 96, $y + 18, 48, 48, 20, 290)
            $g.DrawLine($pen, $x + $w - 58, $y + 20, $x + $w - 40, $y + 18)
            $g.DrawLine($pen, $x + $w - 58, $y + 20, $x + $w - 52, $y + 38)
            $pen.Dispose()
        }
    }

    $lineY = $y + 92
    foreach ($line in $lines) {
        $isAccent = $line.StartsWith("*")
        $text = if ($isAccent) { $line.Substring(1) } else { $line }
        $brush = if ($isAccent) { $accentBrush } else { $mutedBrush }
        $g.DrawString($text, $lineFont, $brush, $x + 24, $lineY)
        $lineY += 34
    }

    $bgBrush.Dispose()
    $borderPen.Dispose()
    $textBrush.Dispose()
    $mutedBrush.Dispose()
    $accentBrush.Dispose()
    $headerFont.Dispose()
    $lineFont.Dispose()
}

function New-Slide1 {
    $theme = New-Theme
    $bmp = New-Object System.Drawing.Bitmap(1080, 1350)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear($theme.Bg)

    Draw-PageMarker $g $theme "01"
    $titleFont = New-Object System.Drawing.Font("Arial", 62, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $subFont = New-Object System.Drawing.Font("Arial", 28, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $smallFont = New-Object System.Drawing.Font("Arial", 24, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $footerFont = New-Object System.Drawing.Font("Arial", 30, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $blackBrush = New-Object System.Drawing.SolidBrush($theme.Black)
    $magentaBrush = New-Object System.Drawing.SolidBrush($theme.Magenta)
    $mutedBrush = New-Object System.Drawing.SolidBrush($theme.MidGray)
    $boxBrush = New-Object System.Drawing.SolidBrush($theme.LightGray)
    $flowPen = New-Object System.Drawing.Pen($theme.Black, 7)
    $accentPen = New-Object System.Drawing.Pen($theme.Magenta, 7)

    $g.DrawString("AUTOMATIZAR MAL", $titleFont, $blackBrush, 70, 120)
    $g.DrawString("ARRANCA POR SOFTWARE", $titleFont, $magentaBrush, 70, 205)
    $g.DrawString("El error es elegir software antes de ver que trabajo se repite.", $subFont, $mutedBrush, 72, 300)

    Draw-Card $g $theme 70 395 430 350 "Error comun" @(
        "Buscar tecnologia primero",
        "Pensar despues el proceso",
        "*Eso suele amplificar el desorden"
    ) "wrong"

    Draw-Card $g $theme 580 395 430 350 "Mejor enfoque" @(
        "Mapear la tarea repetitiva",
        "Simplificar el paso manual",
        "*Y recien despues automatizar"
    ) "right"

    $boxes = @(
        @{X=95;T="Tarea"},
        @{X=310;T="Proceso"},
        @{X=525;T="Decision"},
        @{X=740;T="Automatizar"}
    )
    foreach ($b in $boxes) {
        $g.FillRectangle($boxBrush, $b.X, 875, 190, 92)
        $g.DrawRectangle($flowPen, $b.X, 875, 190, 92)
        $g.DrawString($b.T, $smallFont, $blackBrush, $b.X + 20, 905)
    }
    $g.DrawLine($flowPen, 285, 921, 300, 921)
    $g.DrawLine($flowPen, 500, 921, 515, 921)
    $g.DrawLine($accentPen, 715, 921, 730, 921)
    $g.DrawLine($accentPen, 714, 907, 730, 921)
    $g.DrawLine($accentPen, 714, 935, 730, 921)

    $g.DrawString("Primero la tarea. Despues la tecnologia.", $footerFont, $magentaBrush, 70, 1230)

    $titleFont.Dispose(); $subFont.Dispose(); $smallFont.Dispose(); $footerFont.Dispose()
    $blackBrush.Dispose(); $magentaBrush.Dispose(); $mutedBrush.Dispose(); $boxBrush.Dispose()
    $flowPen.Dispose(); $accentPen.Dispose(); $g.Dispose()
    return $bmp
}

function New-Slide2 {
    $theme = New-Theme
    $bmp = New-Object System.Drawing.Bitmap(1080, 1350)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear($theme.Bg)

    Draw-PageMarker $g $theme "02"
    $titleFont = New-Object System.Drawing.Font("Arial", 60, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $subFont = New-Object System.Drawing.Font("Arial", 28, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $footerFont = New-Object System.Drawing.Font("Arial", 30, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $blackBrush = New-Object System.Drawing.SolidBrush($theme.Black)
    $magentaBrush = New-Object System.Drawing.SolidBrush($theme.Magenta)
    $mutedBrush = New-Object System.Drawing.SolidBrush($theme.MidGray)

    $g.DrawString("3 CLAVES PARA ELEGIR", $titleFont, $blackBrush, 70, 120)
    $g.DrawString("DONDE AUTOMATIZAR", $titleFont, $magentaBrush, 70, 205)
    $g.DrawString("Si una tarea cumple con estas tres condiciones, suele ser un buen primer caso.", $subFont, $mutedBrush, 72, 300)

    Draw-Card $g $theme 70 395 940 190 "1. Se repite muchas veces por semana" @(
        "La frecuencia alta convierte una molestia chica",
        "en un costo operativo grande.",
        "*Cuanto mas se repite, mas sentido tiene intervenir."
    ) "signal"
    Draw-Card $g $theme 70 620 940 190 "2. Consume tiempo y agrega poco valor" @(
        "Copiar datos, actualizar planillas o reenviar",
        "informacion suelen entrar en esta categoria.",
        "*Si no aporta criterio, no deberia seguir manual."
    ) "signal"
    Draw-Card $g $theme 70 845 940 190 "3. Depende siempre de una misma persona" @(
        "Cuando un paso se frena porque alguien tiene que",
        "hacerlo si o si, aparece riesgo operativo.",
        "*Esa dependencia suele ser un gran punto de partida."
    ) "signal"

    $g.DrawString("Frecuencia + bajo valor + dependencia = oportunidad clara", $footerFont, $magentaBrush, 70, 1230)

    $titleFont.Dispose(); $subFont.Dispose(); $footerFont.Dispose()
    $blackBrush.Dispose(); $magentaBrush.Dispose(); $mutedBrush.Dispose(); $g.Dispose()
    return $bmp
}

function New-Slide3 {
    $theme = New-Theme
    $bmp = New-Object System.Drawing.Bitmap(1080, 1350)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear($theme.Bg)

    Draw-PageMarker $g $theme "03"
    $titleFont = New-Object System.Drawing.Font("Arial", 60, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $subFont = New-Object System.Drawing.Font("Arial", 28, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $footerFont = New-Object System.Drawing.Font("Arial", 30, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $blackBrush = New-Object System.Drawing.SolidBrush($theme.Black)
    $magentaBrush = New-Object System.Drawing.SolidBrush($theme.Magenta)
    $mutedBrush = New-Object System.Drawing.SolidBrush($theme.MidGray)
    $boxBrush = New-Object System.Drawing.SolidBrush($theme.LightGray)

    $g.DrawString("UN CAMINO SIMPLE", $titleFont, $blackBrush, 70, 120)
    $g.DrawString("PARA EMPEZAR BIEN", $titleFont, $magentaBrush, 70, 205)
    $g.DrawString("No hace falta automatizar todo. Hace falta elegir mejor el primer paso.", $subFont, $mutedBrush, 72, 300)

    Draw-Card $g $theme 70 395 430 220 "Paso 1 | Detectar" @(
        "Identificar la tarea que mas se repite",
        "*y que hoy le saca tiempo al equipo"
    ) "step"
    Draw-Card $g $theme 580 395 430 220 "Paso 2 | Simplificar" @(
        "Limpiar excepciones, criterios y entradas",
        "*antes de automatizar el flujo"
    ) "step"
    Draw-Card $g $theme 70 665 430 220 "Paso 3 | Automatizar" @(
        "Aplicar tecnologia sobre un proceso claro",
        "*no sobre desorden operativo"
    ) "step"
    Draw-Card $g $theme 580 665 430 220 "Paso 4 | Medir" @(
        "Revisar tiempo ahorrado, errores y fluidez",
        "*para validar impacto real"
    ) "step"

    $g.FillRectangle($boxBrush, 70, 965, 940, 120)
    $g.DrawString("Bien hecha, la automatizacion libera foco, tiempo y menos retrabajo.", $subFont, $blackBrush, 96, 1003)
    $g.DrawString("Por donde empezarias vos en una empresa real?", $footerFont, $magentaBrush, 70, 1230)

    $titleFont.Dispose(); $subFont.Dispose(); $footerFont.Dispose()
    $blackBrush.Dispose(); $magentaBrush.Dispose(); $mutedBrush.Dispose(); $boxBrush.Dispose(); $g.Dispose()
    return $bmp
}

function Save-SlideSet {
    param([string]$Folder, [array]$Bitmaps)
    Ensure-Directory -Path $Folder
    $pages = @()
    for ($i = 0; $i -lt $Bitmaps.Count; $i++) {
        $bmp = $Bitmaps[$i]
        $jpgPath = Join-Path $Folder ("slide-{0:00}.jpg" -f ($i + 1))
        $pngPath = Join-Path $Folder ("slide-{0:00}.png" -f ($i + 1))
        $bmp.Save($pngPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $jpgBytes = Get-JpegBytes -Bitmap $bmp
        [System.IO.File]::WriteAllBytes($jpgPath, $jpgBytes)
        $pages += [pscustomobject]@{
            Width = $bmp.Width
            Height = $bmp.Height
            JpegBytes = $jpgBytes
        }
        $bmp.Dispose()
    }
    return $pages
}

$assetsDir = Join-Path $RunDir "assets\linkedin-carousels"
$folder = Join-Path $assetsDir "carousel-03-arrancar-bien-la-automatizacion-corporativo"
Ensure-Directory -Path $assetsDir

$bitmaps = @(
    (New-Slide1),
    (New-Slide2),
    (New-Slide3)
)

$pages = Save-SlideSet -Folder $folder -Bitmaps $bitmaps
$pdfPath = Join-Path $assetsDir "carousel-03-arrancar-bien-la-automatizacion-corporativo.pdf"
Save-CarouselPdf -PdfPath $pdfPath -Pages $pages

[pscustomobject]@{
    pdf = $pdfPath
    folder = $folder
} | ConvertTo-Json

