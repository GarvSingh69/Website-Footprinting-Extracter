# Website Footprint Extractor

A simple, educational **passive information-gathering** tool inspired by the
[OWASP Information Gathering Guide](https://owasp.org/www-project-web-security-testing-guide/).

It scans a website's HTML source and linked downloadable files
(PDFs, images, Office documents) to surface **metadata** that developers or
authors may have unintentionally left behind - software/CMS versions, author
names, internal file paths, HTML comments, EXIF data, and more.

The goal is educational: to help site owners and students understand what kind
of information a public web page can leak, and why metadata hygiene matters.

## Legal & Ethical Notice

- Only run this tool against **websites you own** or have **explicit written
  permission** to test.
- This tool performs **passive, read-only** reconnaissance. It does not exploit,
  brute-force, authenticate, or modify anything.
- Unauthorized scanning of third-party systems may violate laws, regulations,
  terms of service, or institutional policy. Use responsibly.

## Features

1. **HTML footprinting**
   - Extracts `<meta>` tags such as generator/CMS, author, and description.
   - Extracts HTML comments and flags suspicious keywords.
   - Detects common CMS/framework fingerprints such as WordPress, Drupal,
     Joomla, Shopify, React, Angular, and Vue.
   - Captures selected server response headers such as `Server`,
     `X-Powered-By`, and cookie names.

2. **Linked file discovery and extraction**
   - Finds links to `.pdf`, `.docx`, `.xlsx`, `.pptx`, `.jpg`, `.jpeg`,
     `.png`, `.tiff`, and `.tif` files.
   - Downloads files locally with a 25 MB per-file safety cap.
   - Extracts embedded metadata:
     - **PDFs** -> author, creator/producer software, creation/modification
       dates, and page count via `pypdf`.
     - **Images** -> EXIF data such as camera model, software, timestamps, and
       GPS data via `Pillow`, with optional richer extraction via `exiftool`.
     - **Office docs** -> core properties such as author, last modified by,
       company, title, and dates.

3. **Reporting**
   - Prints a readable summary to the console.
   - Saves a structured **JSON report** and a **Markdown report** to `output/`.

## Installation

```bash
cd website_footprint_extractor
pip install -r requirements.txt
```

Optional, for deeper metadata extraction:

```bash
# Debian/Ubuntu
sudo apt-get install exiftool

# macOS
brew install exiftool
```

If `exiftool` is not installed, the tool falls back to Pillow's built-in EXIF
reader for images and skips the extra exiftool pass for PDFs/documents.

## Usage

Basic scan of a single page:

```bash
python main.py https://example.com
```

Shallow crawl and download up to 15 files:

```bash
python main.py https://example.com --crawl --max-files 15
```

Save output to a custom directory:

```bash
python main.py https://example.com --output-dir ./output/example_scan
```

List file links without downloading them:

```bash
python main.py https://example.com --no-download
```

## Project Structure

```text
website_footprint_extractor/
|-- main.py                  # CLI entry point
|-- requirements.txt
|-- README.md
|-- modules/
|   |-- __init__.py
|   |-- html_scanner.py      # HTML/meta/comment/header analysis
|   |-- file_extractor.py    # Downloading and routing files
|   |-- metadata_utils.py    # Per-filetype metadata parsers
|   `-- report_writer.py     # JSON + Markdown report generation
|-- output/                  # Generated reports
`-- output/sample_downloads/ # Downloaded files for each scan
```

## Example Output

```text
==================================================
 Website Footprint Report: https://example.com
==================================================

[HTML Metadata]
  generator      : WordPress 6.4.2
  author         : Jane Doe

[HTTP Headers of Interest]
  Server         : nginx
  X-Powered-By   : PHP/8.1.2

[HTML Comments Found: 2]
  - TODO: remove debug endpoint before launch  WARNING: FLAGGED
  - built by devteam@example.com

[Discovered Files: 2]
  - https://example.com/docs/annual-report.pdf
  - https://example.com/images/team-photo.jpg

[File Metadata]
  annual-report.pdf
    Author: J. Doe
    Producer: Microsoft Word

  team-photo.jpg
    Software: Adobe Lightroom
    _gps_warning: WARNING: GPS/location data present in file metadata!
```

## How This Maps to OWASP Information Gathering

| OWASP WSTG Test | Covered by this tool |
|---|---|
| WSTG-INFO-01 Search engine discovery | Not covered; out of scope |
| WSTG-INFO-02 Fingerprint web server | `Server` and `X-Powered-By` header capture |
| WSTG-INFO-08 Fingerprint web application framework | Generator meta tag and framework signatures |
| WSTG-INFO-09 Fingerprint web application | CMS/version detection |
| Metadata/comment leakage | HTML comments and document/image metadata extraction |

## Disclaimer

This tool is provided for **educational and authorized security-assessment
purposes only**. The authors take no responsibility for misuse.
