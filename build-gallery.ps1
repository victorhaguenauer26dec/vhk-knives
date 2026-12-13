$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$outputRoot = Join-Path $root "assets\images"
$categories = @(
  @{ Source = "Couteaux"; Key = "knives" },
  @{ Source = "Cuir"; Key = "leather" },
  @{ Source = "Photos"; Key = "workshop" }
)
$entries = [ordered]@{
  knives = [System.Collections.Generic.List[object]]::new()
  leather = [System.Collections.Generic.List[object]]::new()
  workshop = [System.Collections.Generic.List[object]]::new()
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$workbookFile = Get-ChildItem -LiteralPath $root -File -Filter "*.xlsx" |
  Where-Object { $_.Name -notlike "~$*" } |
  Select-Object -First 1
if (-not $workbookFile) { throw "No Excel workbook found in $root" }
$workbookZip = [System.IO.Compression.ZipFile]::OpenRead($workbookFile.FullName)
function Read-WorkbookXml($name) {
  $entry = $workbookZip.GetEntry($name)
  if ($null -eq $entry) { return $null }
  $reader = [IO.StreamReader]::new($entry.Open())
  try { [xml]$reader.ReadToEnd() } finally { $reader.Dispose() }
}

$sharedStrings = @()
$sharedStringsXml = Read-WorkbookXml "xl/sharedStrings.xml"
if ($sharedStringsXml) {
  foreach ($sharedString in $sharedStringsXml.SelectNodes("//*[local-name()='si']")) {
    $textParts = @()
    foreach ($text in $sharedString.SelectNodes(".//*[local-name()='t']")) { $textParts += $text.InnerText }
    $sharedStrings += ($textParts -join "")
  }
}

$workbook = Read-WorkbookXml "xl/workbook.xml"
$workbookRelations = Read-WorkbookXml "xl/_rels/workbook.xml.rels"
$sheetPaths = @{}
foreach ($sheet in $workbook.SelectNodes("//*[local-name()='sheet']")) {
  $relationshipId = $sheet.GetAttribute("id", "http://schemas.openxmlformats.org/officeDocument/2006/relationships")
  $relationship = $workbookRelations.SelectSingleNode("//*[local-name()='Relationship' and @Id='$relationshipId']")
  $target = $relationship.GetAttribute("Target").TrimStart("/")
  if (-not $target.StartsWith("xl/")) { $target = "xl/" + $target }
  $sheetPaths[$sheet.GetAttribute("name")] = $target
}

function Read-WorkbookRows($sheetName) {
  if (-not $sheetPaths.ContainsKey($sheetName)) { throw "Missing worksheet: $sheetName" }
  $sheetXml = Read-WorkbookXml $sheetPaths[$sheetName]
  $rows = [System.Collections.Generic.List[object]]::new()
  $headers = @{}
  foreach ($row in $sheetXml.SelectNodes("//*[local-name()='sheetData']/*[local-name()='row']")) {
    $values = @{}
    foreach ($cell in $row.SelectNodes("./*[local-name()='c']")) {
      $column = [regex]::Match($cell.GetAttribute("r"), "^[A-Z]+").Value
      $valueNode = $cell.SelectSingleNode("./*[local-name()='v']")
      $inlineNode = $cell.SelectSingleNode("./*[local-name()='is']")
      $value = ""
      if ($valueNode) {
        $value = $valueNode.InnerText
        if ($cell.GetAttribute("t") -eq "s") { $value = $sharedStrings[[int]$value] }
      } elseif ($inlineNode) {
        $textParts = @()
        foreach ($text in $inlineNode.SelectNodes(".//*[local-name()='t']")) { $textParts += $text.InnerText }
        $value = $textParts -join ""
      }
      $values[$column] = $value
    }

    if ($row.GetAttribute("r") -eq "1") {
      foreach ($column in $values.Keys) {
        if (-not [string]::IsNullOrWhiteSpace($values[$column])) { $headers[$column] = $values[$column].Trim() }
      }
      continue
    }

    $record = @{ _row = [int]$row.GetAttribute("r") }
    foreach ($column in $values.Keys) {
      if ($headers.ContainsKey($column)) { $record[$headers[$column]] = $values[$column].Trim() }
    }
    if ($record.Count -gt 0) { $rows.Add($record) }
  }
  return ,$rows.ToArray()
}

function Get-AvailableValue($record, $key) {
  $value = [string]$record[$key]
  if ([string]::IsNullOrWhiteSpace($value) -or $value -match "^(?i)non disponible$") { return $null }
  return $value.Trim()
}

$knifeDatabase = @{}
$utilityHeader = "Utilit$([char]0x00E9)"
$aGrave = [char]0x00E0
foreach ($record in (Read-WorkbookRows "Couteaux")) {
  $folder = Get-AvailableValue $record "Nom dossier"
  if (-not $folder -or -not $folder -match "^\d+$") { continue }
  $type = Get-AvailableValue $record $utilityHeader
  $title = switch -Regex ($type) {
    "pliant.*levier" { "Pliant ${aGrave} levier"; break }
    "pliant" { "Pliant ${aGrave} cran plat"; break }
    "cuisine" { "Couteau de cuisine"; break }
    "table" { "Couteau de table"; break }
    "bbq" { "Pic ${aGrave} barbecue"; break }
    "utilitaire" { "Couteau utilitaire"; break }
    default { "Couteau $folder" }
  }
  $details = [ordered]@{ title = $title }
  foreach ($field in @(@("type", $utilityHeader), @("steel", "Acier"), @("handle", "Manche"), @("technique", "Technique"), @("dimensions", "Dimensions"), @("price", "Prix"))) {
    $value = Get-AvailableValue $record $field[1]
    if ($value) { $details[$field[0]] = $value }
  }
  $orderValue = Get-AvailableValue $record "Ordre"
  $order = if ($orderValue -match "^\d+$") { [int]$orderValue } else { [int]$folder }
  $knifeDatabase[[int]$folder] = [pscustomobject]@{ order = $order; row = $record._row; details = [pscustomobject]$details }
}

$captionDatabase = @{
  leather = @{}
  workshop = @{}
}
foreach ($config in @(
  @{ Sheet = "cuir"; Key = "leather"; IdHeader = "Nom Photo" },
  @{ Sheet = "photos"; Key = "workshop"; IdHeader = "Nom Photo" }
)) {
  foreach ($record in (Read-WorkbookRows $config.Sheet)) {
    $idValue = Get-AvailableValue $record $config.IdHeader
    if (-not $idValue -or -not $idValue -match "^\d+$") { continue }
    $orderValue = Get-AvailableValue $record "Ordre"
    $caption = Get-AvailableValue $record "Description"
    $order = if ($orderValue -match "^\d+$") { [int]$orderValue } else { [int]$idValue }
    $captionDatabase[$config.Key][[int]$idValue] = [pscustomobject]@{ order = $order; row = $record._row; caption = $caption }
  }
}
$workbookZip.Dispose()

Add-Type -AssemblyName System.Drawing
$jpegEncoder = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
$encoderParameters = [Drawing.Imaging.EncoderParameters]::new(1)
$encoderParameters.Param[0] = [Drawing.Imaging.EncoderParameter]::new([Drawing.Imaging.Encoder]::Quality, [long]84)

foreach ($category in $categories) {
  $sourceRoot = Join-Path $root $category.Source
  $files = Get-ChildItem -LiteralPath $sourceRoot -File -Recurse |
    Where-Object {
      $_.FullName -notmatch "(?i)[\\/]archives?([\\/]|$)" -and
      ($category.Source -ne "Couteaux" -or $_.FullName.Substring($sourceRoot.Length).TrimStart("\") -match "^\d+[\\/]") -and
      $_.Extension -match "^\.(jpg|jpeg|png)$"
    } |
    Sort-Object FullName

  foreach ($file in $files) {
    $relative = $file.FullName.Substring($root.Length).TrimStart("\")
    $target = Join-Path $outputRoot $relative
    $targetDirectory = Split-Path -Parent $target
    [System.IO.Directory]::CreateDirectory($targetDirectory) | Out-Null

    $sourceImage = [Drawing.Image]::FromFile($file.FullName)
    try {
      $orientationProperty = $sourceImage.PropertyItems | Where-Object { $_.Id -eq 0x0112 } | Select-Object -First 1
      if ($orientationProperty) {
        $orientation = [BitConverter]::ToUInt16($orientationProperty.Value, 0)
        $rotation = switch ($orientation) {
          2 { [Drawing.RotateFlipType]::RotateNoneFlipX }
          3 { [Drawing.RotateFlipType]::Rotate180FlipNone }
          4 { [Drawing.RotateFlipType]::Rotate180FlipX }
          5 { [Drawing.RotateFlipType]::Rotate90FlipX }
          6 { [Drawing.RotateFlipType]::Rotate90FlipNone }
          7 { [Drawing.RotateFlipType]::Rotate270FlipX }
          8 { [Drawing.RotateFlipType]::Rotate270FlipNone }
          default { [Drawing.RotateFlipType]::RotateNoneFlipNone }
        }
        if ($orientation -ge 2 -and $orientation -le 8) { $sourceImage.RotateFlip($rotation) }
      }

      $scale = [Math]::Min(1.0, 1800.0 / [Math]::Max($sourceImage.Width, $sourceImage.Height))
      $width = [Math]::Max(1, [int][Math]::Round($sourceImage.Width * $scale))
      $height = [Math]::Max(1, [int][Math]::Round($sourceImage.Height * $scale))
      $bitmap = [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format24bppRgb)
      try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try {
          $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
          $graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::HighQuality
          $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
          $graphics.DrawImage($sourceImage, 0, 0, $width, $height)
        } finally {
          $graphics.Dispose()
        }
        $bitmap.Save($target, $jpegEncoder, $encoderParameters)
      } finally {
        $bitmap.Dispose()
      }
    } finally {
      $sourceImage.Dispose()
    }

    $id = [int]([regex]::Match((Split-Path -Leaf (Split-Path -Parent $file.FullName)), "^\d+$").Value)
    if ($category.Source -ne "Couteaux") {
      $id = [int]([regex]::Match([IO.Path]::GetFileNameWithoutExtension($file.Name), "^\d+").Value)
    }
    $relativeOutput = "assets/images/" + ($relative -replace "\\", "/")
    $entry = $entries[$category.Key] | Where-Object { $_.id -eq $id } | Select-Object -First 1
    if (-not $entry) {
      if ($category.Key -eq "knives" -and $knifeDatabase.ContainsKey($id)) {
        $metadata = $knifeDatabase[$id]
        $entry = [pscustomobject]@{ id = $id; order = $metadata.order; row = $metadata.row; details = $metadata.details; images = [System.Collections.Generic.List[string]]::new() }
      } elseif ($captionDatabase.ContainsKey($category.Key) -and $captionDatabase[$category.Key].ContainsKey($id)) {
        $metadata = $captionDatabase[$category.Key][$id]
        $entry = [pscustomobject]@{ id = $id; order = $metadata.order; row = $metadata.row; caption = $metadata.caption; images = [System.Collections.Generic.List[string]]::new() }
      } else {
        $entry = [pscustomobject]@{ id = $id; order = $id; images = [System.Collections.Generic.List[string]]::new() }
      }
      $entries[$category.Key].Add($entry)
    }
    $entry.images.Add($relativeOutput)
  }
}

$sortedEntries = [pscustomobject]@{
  knives = @($entries.knives | Sort-Object order, row, id)
  leather = @($entries.leather | Sort-Object order, row, id)
  workshop = @($entries.workshop | Sort-Object order, row, id)
}
$json = ConvertTo-Json -InputObject $sortedEntries -Depth 8 -Compress
$content = "window.GALLERY_ASSETS = $json;"
[IO.File]::WriteAllText((Join-Path $root "gallery-data.js"), $content, [Text.UTF8Encoding]::new($false))

$encoderParameters.Dispose()
Write-Output "Galleries generees : $($entries.knives.Count) couteaux, $($entries.leather.Count) pieces de cuir, $($entries.workshop.Count) photos d'atelier."
