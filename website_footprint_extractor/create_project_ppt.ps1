$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$pptxPath = Join-Path $root "TraceLens_Website_Footprint_Extractor_Presentation.pptx"
$workDir = Join-Path $root "_pptx_build"

if (Test-Path -LiteralPath $workDir) {
    Remove-Item -LiteralPath $workDir -Recurse -Force
}

New-Item -ItemType Directory -Path $workDir | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "_rels") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "docProps") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "ppt") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "ppt\_rels") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "ppt\slides") | Out-Null
New-Item -ItemType Directory -Path (Join-Path $workDir "ppt\slides\_rels") | Out-Null

function Xml-Escape([string]$value) {
    if ($null -eq $value) { return "" }
    return [System.Security.SecurityElement]::Escape($value)
}

function Text-Shape([int]$id, [string]$name, [int]$x, [int]$y, [int]$cx, [int]$cy, [string]$text, [int]$fontSize, [string]$color = "111827", [bool]$bold = $false, [string]$align = "l") {
    $safe = Xml-Escape $text
    $boldAttr = if ($bold) { ' b="1"' } else { "" }
    return @"
<p:sp>
  <p:nvSpPr><p:cNvPr id="$id" name="$name"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
  <p:spPr>
    <a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>
    <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
    <a:noFill/><a:ln><a:noFill/></a:ln>
  </p:spPr>
  <p:txBody>
    <a:bodyPr wrap="square" anchor="t"/>
    <a:lstStyle/>
    <a:p>
      <a:pPr algn="$align"/>
      <a:r>
        <a:rPr lang="en-US" sz="$($fontSize * 100)"$boldAttr>
          <a:solidFill><a:srgbClr val="$color"/></a:solidFill>
        </a:rPr>
        <a:t>$safe</a:t>
      </a:r>
    </a:p>
  </p:txBody>
</p:sp>
"@
}

function Bullet-Shape([int]$id, [int]$x, [int]$y, [int]$cx, [int]$cy, [string[]]$items) {
    $paragraphs = ""
    foreach ($item in $items) {
        $safe = Xml-Escape $item
        $paragraphs += @"
<a:p>
  <a:pPr marL="285750" indent="-171450"><a:buChar char="•"/></a:pPr>
  <a:r><a:rPr lang="en-US" sz="2200"><a:solidFill><a:srgbClr val="1F2937"/></a:solidFill></a:rPr><a:t>$safe</a:t></a:r>
</a:p>
"@
    }

    return @"
<p:sp>
  <p:nvSpPr><p:cNvPr id="$id" name="Bullets"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
  <p:spPr>
    <a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>
    <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
    <a:noFill/><a:ln><a:noFill/></a:ln>
  </p:spPr>
  <p:txBody><a:bodyPr wrap="square" anchor="t"/><a:lstStyle/>$paragraphs</p:txBody>
</p:sp>
"@
}

function Accent-Bar() {
    return @"
<p:sp>
  <p:nvSpPr><p:cNvPr id="90" name="Accent Bar"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>
  <p:spPr>
    <a:xfrm><a:off x="0" y="0"/><a:ext cx="12192000" cy="250000"/></a:xfrm>
    <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
    <a:solidFill><a:srgbClr val="0F766E"/></a:solidFill>
    <a:ln><a:noFill/></a:ln>
  </p:spPr>
  <p:txBody><a:bodyPr/><a:lstStyle/><a:p/></p:txBody>
</p:sp>
"@
}

function Create-Slide([int]$number, [string]$title, [string]$subtitle, [string[]]$bullets, [string]$footer = "TraceLens: Website Footprint Extractor") {
    $shapes = ""
    $shapes += Accent-Bar
    $shapes += Text-Shape 2 "Title" 650000 520000 10900000 760000 $title 34 "0F172A" $true "l"
    if (-not [string]::IsNullOrWhiteSpace($subtitle)) {
        $shapes += Text-Shape 3 "Subtitle" 660000 1230000 10400000 500000 $subtitle 18 "475569" $false "l"
        $bulletY = 1900000
    } else {
        $bulletY = 1500000
    }
    if ($bullets.Count -gt 0) {
        $shapes += Bullet-Shape 4 830000 $bulletY 10500000 3900000 $bullets
    }
    $shapes += Text-Shape 5 "Footer" 650000 6420000 9000000 230000 $footer 10 "64748B" $false "l"
    $shapes += Text-Shape 6 "Slide Number" 11230000 6420000 500000 230000 "$number" 10 "64748B" $false "r"

    return @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld>
    <p:bg><p:bgPr><a:solidFill><a:srgbClr val="F8FAFC"/></a:solidFill><a:effectLst/></p:bgPr></p:bg>
    <p:spTree>
      <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
      <p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>
      $shapes
    </p:spTree>
  </p:cSld>
  <p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>
</p:sld>
"@
}

$slides = @(
    @{
        Title = "TraceLens"
        Subtitle = "Website Footprint Extractor"
        Bullets = @(
            "Passive OSINT-style metadata analysis tool",
            "Finds public technical traces in websites and linked files",
            "Designed for education and authorized security review"
        )
    },
    @{
        Title = "Project Idea"
        Subtitle = "What problem does it solve?"
        Bullets = @(
            "Websites often expose hidden details through headers, tags, comments, and files",
            "Manual checking is slow and inconsistent",
            "TraceLens automates the first passive review and creates readable reports"
        )
    },
    @{
        Title = "Project Objectives"
        Subtitle = "Main goals"
        Bullets = @(
            "Fetch and parse a public web page safely",
            "Extract HTML metadata, comments, and selected response headers",
            "Detect basic CMS and framework fingerprints",
            "Discover downloadable files and extract metadata",
            "Generate JSON and Markdown reports"
        )
    },
    @{
        Title = "Technology Stack"
        Subtitle = "Libraries and platform"
        Bullets = @(
            "Language: Python",
            "HTTP: requests",
            "HTML parsing: BeautifulSoup with lxml",
            "Images: Pillow and optional ExifTool",
            "Documents: pypdf, python-docx, openpyxl, python-pptx"
        )
    },
    @{
        Title = "System Architecture"
        Subtitle = "High-level flow"
        Bullets = @(
            "main.py controls CLI input and scan workflow",
            "html_scanner.py analyzes web pages",
            "file_extractor.py downloads supported files with a size cap",
            "metadata_utils.py extracts per-file metadata",
            "report_writer.py creates final reports"
        )
    },
    @{
        Title = "HTML Footprinting"
        Subtitle = "Information collected from page source"
        Bullets = @(
            "Meta tags such as author, description, generator, and Open Graph fields",
            "HTML comments, with suspicious keyword flagging",
            "Headers like Server, X-Powered-By, X-Generator, and cookie names",
            "Common CMS/framework markers such as WordPress, React, Drupal, and Shopify"
        )
    },
    @{
        Title = "File Metadata Extraction"
        Subtitle = "Supported downloadable assets"
        Bullets = @(
            "PDF metadata: author, creator, producer, page count",
            "Image metadata: format, size, EXIF, GPS warning when present",
            "Office metadata: author, last modified by, company, title, dates",
            "25 MB safety cap prevents oversized downloads"
        )
    },
    @{
        Title = "Crawling Feature"
        Subtitle = "Optional same-domain discovery"
        Bullets = @(
            "The --crawl flag follows same-domain links",
            "The --max-depth option limits crawl depth",
            "The --max-files option limits downloaded file count",
            "The --no-download option reports file links without parsing them"
        )
    },
    @{
        Title = "Report Output"
        Subtitle = "Readable and reusable findings"
        Bullets = @(
            "Console summary for quick review",
            "JSON report for structured machine-readable output",
            "Markdown report for human-readable documentation",
            "Sample output includes target URL, timestamp, headers, files, and metadata"
        )
    },
    @{
        Title = "Sample Result"
        Subtitle = "Checked-in Google scan"
        Bullets = @(
            "Target: https://google.com",
            "Captured Server header: gws",
            "Captured cookie names without storing cookie values",
            "Discovered a public Google logo PNG",
            "No CMS/framework signature matched"
        )
    },
    @{
        Title = "Security and Ethics"
        Subtitle = "Authorized use only"
        Bullets = @(
            "The tool is passive and read-only",
            "It does not exploit, brute-force, log in, or modify data",
            "It should only be used on owned or explicitly authorized websites",
            "The goal is awareness, metadata hygiene, and defensive review"
        )
    },
    @{
        Title = "Strengths"
        Subtitle = "Why the project is useful"
        Bullets = @(
            "Simple command-line interface",
            "Clean modular design",
            "Multiple useful output formats",
            "Shows real-world information exposure in an understandable way",
            "Good base for learning cybersecurity and Python automation"
        )
    },
    @{
        Title = "Limitations"
        Subtitle = "Current boundaries"
        Bullets = @(
            "CMS fingerprint database is intentionally small",
            "Crawler is shallow and not a full site mapper",
            "Metadata extraction depends on installed libraries",
            "No automated test suite is currently included",
            "Generated reports are useful, but a richer visual dashboard is not included yet"
        )
    },
    @{
        Title = "Future Scope"
        Subtitle = "Possible improvements"
        Bullets = @(
            "Add unit tests and sample fixtures",
            "Add more controlled test fixtures",
            "Add richer scan summaries and severity grouping",
            "Expand CMS/framework signatures",
            "Add CSV, HTML, and PDF report exports",
            "Build a simple GUI for non-technical users"
        )
    },
    @{
        Title = "Conclusion"
        Subtitle = "TraceLens makes hidden website metadata visible"
        Bullets = @(
            "The project demonstrates passive information gathering clearly",
            "It helps developers and students understand public metadata exposure",
            "Its modular Python design makes it easy to extend",
            "Best suited for education and authorized defensive assessments"
        )
    }
)

$contentOverrides = ""
$presentationRelationships = ""
$slideIds = ""

for ($i = 0; $i -lt $slides.Count; $i++) {
    $n = $i + 1
    $slideXml = Create-Slide $n $slides[$i].Title $slides[$i].Subtitle $slides[$i].Bullets
    Set-Content -LiteralPath (Join-Path $workDir "ppt\slides\slide$n.xml") -Value $slideXml -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $workDir "ppt\slides\_rels\slide$n.xml.rels") -Value '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>' -Encoding UTF8
    $contentOverrides += "  <Override PartName=`"/ppt/slides/slide$n.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.presentationml.slide+xml`"/>`n"
    $presentationRelationships += "  <Relationship Id=`"rId$n`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide`" Target=`"slides/slide$n.xml`"/>`n"
    $slideIds += "    <p:sldId id=`"$($n + 255)`" r:id=`"rId$n`"/>`n"
}

$contentTypesXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
$contentOverrides  <Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
  <Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>
</Types>
"@

$rootRelsXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
  <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>
"@

$presentationXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:sldIdLst>
$slideIds  </p:sldIdLst>
  <p:sldSz cx="12192000" cy="6858000" type="wide"/>
  <p:notesSz cx="6858000" cy="9144000"/>
</p:presentation>
"@

$presentationRelsXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
$presentationRelationships</Relationships>
"@

$coreXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dc:title>TraceLens: Website Footprint Extractor</dc:title>
  <dc:subject>Project Presentation</dc:subject>
  <dc:creator>Codex</dc:creator>
  <cp:lastModifiedBy>Codex</cp:lastModifiedBy>
</cp:coreProperties>
"@

$appXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties" xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">
  <Application>Codex OpenXML Generator</Application>
  <Slides>$($slides.Count)</Slides>
</Properties>
"@

Set-Content -LiteralPath (Join-Path $workDir "[Content_Types].xml") -Value $contentTypesXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "_rels\.rels") -Value $rootRelsXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "ppt\presentation.xml") -Value $presentationXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "ppt\_rels\presentation.xml.rels") -Value $presentationRelsXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "docProps\core.xml") -Value $coreXml -Encoding UTF8
Set-Content -LiteralPath (Join-Path $workDir "docProps\app.xml") -Value $appXml -Encoding UTF8

if (Test-Path -LiteralPath $pptxPath) {
    Remove-Item -LiteralPath $pptxPath -Force
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($workDir, $pptxPath)
Remove-Item -LiteralPath $workDir -Recurse -Force

Write-Host "Created $pptxPath"
