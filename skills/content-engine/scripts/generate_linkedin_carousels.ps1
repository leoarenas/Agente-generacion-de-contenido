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

function Escape-PdfText {
    param([string]$Text)
    return $Text.Replace('\', '\\').Replace('(', '\(').Replace(')', '\)')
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
    $catalogId = 1
    $pagesId = 2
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
        Bg = [System.Drawing.Color]::FromArgb(255, 255, 255, 255)
        Black = [System.Drawing.Color]::FromArgb(255, 17, 17, 17)
        Magenta = [System.Drawing.Color]::FromArgb(255, 242, 13, 250)
        Lavender = [System.Drawing.Color]::FromArgb(255, 243, 182, 246)
        Gray = [System.Drawing.Color]::FromArgb(255, 111, 111, 111)
    }
}

function New-SlideBitmap {
    param(
        [string]$Title1,
        [string]$Title2,
        [string]$BandText,
        [string[]]$BodyLines,
        [string]$FooterText,
        [ValidateSet("loop","list","target")]
        [string]$IconType
    )

    $width = 1080
    $height = 1350
    $theme = New-Theme
    $bmp = New-Object System.Drawing.Bitmap($width, $height)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear($theme.Bg)

    $brushBlack = New-Object System.Drawing.SolidBrush($theme.Black)
    $brushMagenta = New-Object System.Drawing.SolidBrush($theme.Magenta)
    $brushGray = New-Object System.Drawing.SolidBrush($theme.Gray)
    $brushLavender = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(120, $theme.Lavender))
    $penBlack = New-Object System.Drawing.Pen($theme.Black, 10)
    $penMagenta = New-Object System.Drawing.Pen($theme.Magenta, 10)

    $titleFont = New-Object System.Drawing.Font("Arial", 78, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $bandFont = New-Object System.Drawing.Font("Arial", 52, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $bodyFont = New-Object System.Drawing.Font("Arial", 36, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $footerFont = New-Object System.Drawing.Font("Arial", 34, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)

    $left = 72
    $top = 90
    $g.DrawString($Title1, $titleFont, $brushBlack, $left, $top)
    $g.DrawString($Title2, $titleFont, $brushMagenta, $left, $top + 105)

    $bandRect = New-Object System.Drawing.Rectangle($left, ($top + 235), 900, 105)
    $g.FillRectangle($brushBlack, $bandRect)
    $g.DrawString($BandText, $bandFont, [System.Drawing.Brushes]::White, $left + 24, $top + 255)

    $bodyTop = $top + 400
    foreach ($line in $BodyLines) {
        $isEmphasis = $line.StartsWith("*")
        $text = if ($isEmphasis) { $line.Substring(1) } else { $line }
        $brush = if ($isEmphasis) { $brushMagenta } else { $brushBlack }
        $g.DrawString($text, $bodyFont, $brush, $left, $bodyTop)
        $bodyTop += 56
    }

    $g.DrawString($FooterText, $footerFont, $brushMagenta, $left, 1220)

    $circle = New-Object System.Drawing.Rectangle(700, 860, 250, 250)
    $g.FillEllipse($brushLavender, $circle)

    switch ($IconType) {
        "loop" {
            $g.DrawArc($penBlack, 725, 885, 200, 200, 40, 260)
            $g.DrawArc($penBlack, 745, 905, 160, 160, 210, 250)
            $g.DrawLine($penBlack, 890, 900, 930, 880)
            $g.DrawLine($penBlack, 890, 900, 895, 945)
            $g.DrawLine($penBlack, 750, 1035, 720, 1065)
            $g.DrawLine($penBlack, 750, 1035, 785, 1040)
            $g.FillEllipse($brushMagenta, 805, 970, 18, 18)
            $g.FillEllipse($brushMagenta, 845, 970, 18, 18)
            $g.FillEllipse($brushMagenta, 885, 970, 18, 18)
        }
        "list" {
            for ($i = 0; $i -lt 3; $i++) {
                $y = 900 + ($i * 70)
                $g.FillEllipse($brushMagenta, 735, $y + 10, 18, 18)
                $g.DrawLine($penBlack, 780, $y + 18, 900, $y + 18)
            }
            $g.DrawRectangle($penBlack, 720, 890, 210, 180)
        }
        "target" {
            $g.DrawEllipse($penBlack, 735, 895, 180, 180)
            $g.DrawEllipse($penBlack, 790, 950, 70, 70)
            $g.FillEllipse($brushMagenta, 810, 970, 30, 30)
            $g.DrawLine($penBlack, 900, 900, 960, 840)
            $g.DrawLine($penBlack, 960, 840, 955, 885)
            $g.DrawLine($penBlack, 960, 840, 915, 845)
        }
    }

    $brushBlack.Dispose()
    $brushMagenta.Dispose()
    $brushGray.Dispose()
    $brushLavender.Dispose()
    $penBlack.Dispose()
    $penMagenta.Dispose()
    $titleFont.Dispose()
    $bandFont.Dispose()
    $bodyFont.Dispose()
    $footerFont.Dispose()
    $g.Dispose()

    return $bmp
}

function Save-SlideSet {
    param(
        [string]$Folder,
        [array]$Slides
    )

    Ensure-Directory -Path $Folder
    $pages = @()
    $index = 1
    foreach ($slide in $Slides) {
        $bmp = New-SlideBitmap @slide
        $jpgPath = Join-Path $Folder ("slide-{0:00}.jpg" -f $index)
        $pngPath = Join-Path $Folder ("slide-{0:00}.png" -f $index)
        $bmp.Save($pngPath, [System.Drawing.Imaging.ImageFormat]::Png)
        $jpgBytes = Get-JpegBytes -Bitmap $bmp
        [System.IO.File]::WriteAllBytes($jpgPath, $jpgBytes)
        $pages += [pscustomobject]@{
            Width = $bmp.Width
            Height = $bmp.Height
            JpegBytes = $jpgBytes
        }
        $bmp.Dispose()
        $index++
    }
    return $pages
}

$assetsDir = Join-Path $RunDir "assets"
$carouselRoot = Join-Path $assetsDir "linkedin-carousels"
Ensure-Directory -Path $carouselRoot

$carousel1Slides = @(
    @{
        Title1 = "NO EMPIECES"
        Title2 = "POR LA HERRAMIENTA"
        BandText = "EMPEZA POR LA TAREA"
        BodyLines = @(
            "Automatizar no arranca en el software.",
            "*Arranca en el trabajo que mas se repite.",
            "Ese suele ser el primer cuello real."
        )
        FooterText = "Carrusel 1 de 3"
        IconType = "loop"
    },
    @{
        Title1 = "SE REPITE"
        Title2 = "TODOS LOS DIAS"
        BandText = "Y SIGUE MANUAL"
        BodyLines = @(
            "• copiar datos",
            "• actualizar planillas",
            "• hacer seguimiento",
            "*Si se repite, es candidato."
        )
        FooterText = "Carrusel 1 de 3"
        IconType = "list"
    },
    @{
        Title1 = "PRIMER PASO"
        Title2 = "INTELIGENTE"
        BandText = "MIRA ESTO PRIMERO"
        BodyLines = @(
            "• que tarea mas se repite",
            "• que no agrega valor real",
            "*• que depende de una sola persona"
        )
        FooterText = "¿Que tarea repetitiva ves mas seguido?"
        IconType = "target"
    }
)

$carousel2Slides = @(
    @{
        Title1 = "LO REPETITIVO"
        Title2 = "DESGASTA"
        BandText = "AUNQUE PAREZCA NORMAL"
        BodyLines = @(
            "No es solo tiempo perdido.",
            "*Tambien es energia, foco y errores.",
            "El costo real casi siempre se subestima."
        )
        FooterText = "Carrusel 2 de 3"
        IconType = "loop"
    },
    @{
        Title1 = "CUANDO NO"
        Title2 = "SE AUTOMATIZA"
        BandText = "PASA ESTO"
        BodyLines = @(
            "• el equipo se cansa",
            "• crecen las urgencias",
            "• se depende de memoria",
            "*• aparecen errores evitables"
        )
        FooterText = "Carrusel 2 de 3"
        IconType = "list"
    },
    @{
        Title1 = "AUTOMATIZAR"
        Title2 = "ALIVIA"
        BandText = "NO REEMPLAZA CRITERIO"
        BodyLines = @(
            "Saca peso al trabajo manual.",
            "*Devuelve tiempo para decidir mejor.",
            "Ese es el valor real."
        )
        FooterText = "¿Donde ves mas desgaste repetitivo?"
        IconType = "target"
    }
)

$carousel3Slides = @(
    @{
        Title1 = "MUCHAS EMPRESAS"
        Title2 = "QUIEREN AUTOMATIZAR"
        BandText = "PERO ARRANCAN MAL"
        BodyLines = @(
            "Primero miran herramientas.",
            "*Despues recien miran procesos.",
            "Ese orden suele fallar."
        )
        FooterText = "Carrusel 3 de 3"
        IconType = "loop"
    },
    @{
        Title1 = "LA PREGUNTA"
        Title2 = "CORRECTA"
        BandText = "NO ES QUE USAR"
        BodyLines = @(
            "Es esta:",
            "*¿que tarea se repite mas?",
            "Ahi suele estar el mejor comienzo."
        )
        FooterText = "Carrusel 3 de 3"
        IconType = "target"
    },
    @{
        Title1 = "SIEMPRE"
        Title2 = "EMPEZA SIMPLE"
        BandText = "UNA TAREA POR VEZ"
        BodyLines = @(
            "Menos teoria.",
            "Menos hype.",
            "*Mas impacto real en la operacion."
        )
        FooterText = "¿Por donde empezarias vos?"
        IconType = "list"
    }
)

$definitions = @(
    @{ Name = "carousel-01-no-empieces-por-la-herramienta"; Slides = $carousel1Slides; Pdf = "carousel-01-no-empieces-por-la-herramienta.pdf" },
    @{ Name = "carousel-02-lo-repetitivo-desgasta"; Slides = $carousel2Slides; Pdf = "carousel-02-lo-repetitivo-desgasta.pdf" },
    @{ Name = "carousel-03-arrancar-bien-la-automatizacion"; Slides = $carousel3Slides; Pdf = "carousel-03-arrancar-bien-la-automatizacion.pdf" }
)

$results = @()
foreach ($def in $definitions) {
    $folder = Join-Path $carouselRoot $def.Name
    $pages = Save-SlideSet -Folder $folder -Slides $def.Slides
    $pdfPath = Join-Path $carouselRoot $def.Pdf
    Save-CarouselPdf -PdfPath $pdfPath -Pages $pages
    $results += [pscustomobject]@{
        name = $def.Name
        pdf = $pdfPath
        folder = $folder
    }
}

$results | ConvertTo-Json -Depth 3
