$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$htmlPath = Join-Path $root "Website_Footprint_Extractor_Project_Report.html"
$docxPath = Join-Path $root "TraceLens_Website_Footprint_Extractor_Project_Report.docx"
$workDir = Join-Path $root "_docx_build"

if (-not (Test-Path -LiteralPath $htmlPath)) {
    throw "Report HTML not found: $htmlPath"
}

if (Test-Path -LiteralPath $workDir) {
    Remove-Item -LiteralPath $workDir -Recurse -Force
}
New-Item -ItemType Directory -Path $workDir | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "_rels") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "word") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "word\_rels") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "docProps") | Out-Null

function Xml-Escape([string]$value) {
    if ($null -eq $value) { return "" }
    return [System.Security.SecurityElement]::Escape($value)
}

function Strip-Tags([string]$value) {
    if ($null -eq $value) { return "" }
    $text = [regex]::Replace($value, "<[^>]+>", " ")
    $text = [System.Net.WebUtility]::HtmlDecode($text)
    $text = [regex]::Replace($text, "\s+", " ").Trim()
    return $text
}

function Add-Paragraph([System.Text.StringBuilder]$sb, [string]$text, [string]$style = "") {
    $clean = Xml-Escape $text
    if ([string]::IsNullOrWhiteSpace($clean)) { return }

    if ($style) {
        [void]$sb.Append("<w:p><w:pPr><w:pStyle w:val=`"$style`"/></w:pPr><w:r><w:t xml:space=`"preserve`">$clean</w:t></w:r></w:p>")
    } else {
        [void]$sb.Append("<w:p><w:r><w:t xml:space=`"preserve`">$clean</w:t></w:r></w:p>")
    }
}

function Add-PageBreak([System.Text.StringBuilder]$sb) {
    [void]$sb.Append("<w:p><w:r><w:br w:type=`"page`"/></w:r></w:p>")
}

$html = Get-Content -LiteralPath $htmlPath -Raw -Encoding UTF8
$sections = [regex]::Matches($html, '(?s)<section class="page">(.*?)</section>')

$body = [System.Text.StringBuilder]::new()
$pageNumber = 0
foreach ($section in $sections) {
    $pageNumber++
    $content = $section.Groups[1].Value
    $content = [regex]::Replace($content, '(?s)<style.*?</style>', '')
    $content = [regex]::Replace($content, '(?s)<div class="footer">.*?</div>', '')

    $tokens = [regex]::Matches($content, '(?s)<h1.*?</h1>|<h2.*?</h2>|<h3.*?</h3>|<p.*?</p>|<li.*?</li>|<pre.*?</pre>|<tr.*?</tr>')
    foreach ($token in $tokens) {
        $raw = $token.Value
        $text = Strip-Tags $raw
        if ([string]::IsNullOrWhiteSpace($text)) { continue }

        if ($raw -match '^<h1') {
            Add-Paragraph $body $text "Title"
        } elseif ($raw -match '^<h2') {
            Add-Paragraph $body $text "Heading1"
        } elseif ($raw -match '^<h3') {
            Add-Paragraph $body $text "Heading2"
        } elseif ($raw -match '^<li') {
            Add-Paragraph $body ("- " + $text)
        } elseif ($raw -match '^<pre') {
            $preText = [regex]::Replace($raw, '(?s)^<pre[^>]*>|</pre>$', '')
            $preText = [System.Net.WebUtility]::HtmlDecode($preText).Trim()
            foreach ($line in ($preText -split "`r?`n")) {
                if (-not [string]::IsNullOrWhiteSpace($line)) {
                    Add-Paragraph $body $line "Code"
                }
            }
        } elseif ($raw -match '^<tr') {
            $cells = [regex]::Matches($raw, '(?s)<t[hd][^>]*>(.*?)</t[hd]>')
            if ($cells.Count -gt 0) {
                $parts = @()
                foreach ($cell in $cells) {
                    $cellText = Strip-Tags $cell.Groups[1].Value
                    if ($cellText) { $parts += $cellText }
                }
                Add-Paragraph $body ($parts -join " | ")
            }
        } else {
            Add-Paragraph $body $text
        }
    }

    if ($pageNumber -lt $sections.Count) {
        Add-PageBreak $body
    }
}

$documentXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    $($body.ToString())
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="1021" w:right="1134" w:bottom="1021" w:left="1134" w:header="720" w:footer="720" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>
"@

$stylesXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:style w:type="paragraph" w:default="1" w:styleId="Normal">
    <w:name w:val="Normal"/>
    <w:rPr><w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman"/><w:sz w:val="27"/></w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Title">
    <w:name w:val="Title"/>
    <w:pPr><w:jc w:val="center"/><w:spacing w:after="240"/></w:pPr>
    <w:rPr><w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman"/><w:b/><w:sz w:val="36"/></w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Heading1">
    <w:name w:val="heading 1"/>
    <w:pPr><w:jc w:val="center"/><w:spacing w:before="160" w:after="160"/></w:pPr>
    <w:rPr><w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman"/><w:b/><w:sz w:val="32"/></w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Heading2">
    <w:name w:val="heading 2"/>
    <w:pPr><w:spacing w:before="120" w:after="80"/></w:pPr>
    <w:rPr><w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman"/><w:b/><w:sz w:val="28"/></w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Code">
    <w:name w:val="Code"/>
    <w:rPr><w:rFonts w:ascii="Consolas" w:hAnsi="Consolas"/><w:sz w:val="21"/></w:rPr>
  </w:style>
</w:styles>
"@

$contentTypesXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
  <Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
  <Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>
</Types>
"@

$relsXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
  <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>
"@

$docRelsXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
</Relationships>
"@

$coreXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dc:title>TraceLens: Website Footprint Extractor Project Report</dc:title>
  <dc:subject>Project Report</dc:subject>
  <dc:creator>Codex</dc:creator>
  <cp:lastModifiedBy>Codex</cp:lastModifiedBy>
</cp:coreProperties>
"@

$appXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties" xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">
  <Application>Codex OpenXML Generator</Application>
</Properties>
"@

Set-Content -LiteralPath (Join-Path $workDir "[Content_Types].xml") -Value $contentTypesXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "_rels\.rels") -Value $relsXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "word\document.xml") -Value $documentXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "word\styles.xml") -Value $stylesXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "word\_rels\document.xml.rels") -Value $docRelsXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "docProps\core.xml") -Value $coreXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "docProps\app.xml") -Value $appXml -Encoding UTF8

if (Test-Path -LiteralPath $docxPath) {
    Remove-Item -LiteralPath $docxPath -Force
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($workDir, $docxPath)
Remove-Item -LiteralPath $workDir -Recurse -Force

Write-Host "Created $docxPath"
