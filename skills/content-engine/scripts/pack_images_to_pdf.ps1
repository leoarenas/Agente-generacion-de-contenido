param(
    [Parameter(Mandatory = $true)]
    [string]$InputFolder,

    [Parameter(Mandatory = $true)]
    [string]$OutputPdf
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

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

$imageFiles = Get-ChildItem -Path $InputFolder -Filter 'slide-*.png' | Sort-Object Name
if ($imageFiles.Count -eq 0) {
    throw "No slide PNGs found in $InputFolder"
}

$pages = @()
foreach ($file in $imageFiles) {
    $bitmap = [System.Drawing.Bitmap]::FromFile($file.FullName)
    $jpg = Get-JpegBytes -Bitmap $bitmap
    $pages += [pscustomobject]@{
        Width = $bitmap.Width
        Height = $bitmap.Height
        JpegBytes = $jpg
    }
    $bitmap.Dispose()
}

Save-CarouselPdf -PdfPath $OutputPdf -Pages $pages
Write-Output $OutputPdf
