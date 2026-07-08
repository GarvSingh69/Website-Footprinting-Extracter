"""
report_writer.py

Writes the collected footprint data out as JSON and Markdown reports.
"""

import json
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlparse


def _domain_slug(url):
    netloc = urlparse(url).netloc or "site"
    return netloc.replace(":", "_")


def write_json_report(report, output_dir):
    output_dir = Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    slug = _domain_slug(report["target_url"])
    path = output_dir / f"{slug}_report.json"
    with open(path, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, default=str)
    return path


def write_markdown_report(report, output_dir):
    output_dir = Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    slug = _domain_slug(report["target_url"])
    path = output_dir / f"{slug}_report.md"

    lines = []
    lines.append(f"# Website Footprint Report: {report['target_url']}")
    lines.append(f"_Generated: {report['generated_at']}_\n")

    lines.append("## HTML Metadata\n")
    if report["html_metadata"]:
        for k, v in report["html_metadata"].items():
            lines.append(f"- **{k}**: {v}")
    else:
        lines.append("_None found._")
    lines.append("")

    lines.append("## HTTP Response Headers\n")
    if report["headers"]:
        for k, v in report["headers"].items():
            lines.append(f"- **{k}**: {v}")
    else:
        lines.append("_None captured._")
    lines.append("")

    lines.append("## CMS / Framework Fingerprint\n")
    if report["cms_fingerprint"]:
        lines.append(", ".join(report["cms_fingerprint"]))
    else:
        lines.append("_No known signatures matched._")
    lines.append("")

    lines.append(f"## HTML Comments Found ({len(report['comments'])})\n")
    if report["comments"]:
        for c in report["comments"]:
            flag = " WARNING: FLAGGED" if c["flagged"] else ""
            lines.append(f"- `{c['text']}`{flag}")
            if c["flagged"]:
                lines.append(f"  - matched keywords: {', '.join(c['reason'])}")
    else:
        lines.append("_None found._")
    lines.append("")

    lines.append(f"## Discovered Files ({len(report['discovered_files'])})\n")
    for url in report["discovered_files"]:
        lines.append(f"- {url}")
    lines.append("")

    lines.append("## File Metadata\n")
    if report["file_results"]:
        for entry in report["file_results"]:
            lines.append(f"### {entry['url']}")
            if not entry.get("metadata"):
                lines.append("_Not downloaded / no metadata extracted._\n")
                continue
            for k, v in entry["metadata"].items():
                lines.append(f"- **{k}**: {v}")
            lines.append("")
    else:
        lines.append("_No files processed._")
    lines.append("")

    if report.get("crawled_pages"):
        lines.append(f"## Additional Pages Crawled ({len(report['crawled_pages'])})\n")
        for p in report["crawled_pages"]:
            lines.append(f"- {p}")
        lines.append("")

    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    return path


def build_report(target_url, html_metadata, headers, cms_fingerprint,
                 comments, discovered_files, file_results, crawled_pages=None):
    return {
        "target_url": target_url,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "html_metadata": html_metadata,
        "headers": headers,
        "cms_fingerprint": cms_fingerprint,
        "comments": comments,
        "discovered_files": discovered_files,
        "file_results": file_results,
        "crawled_pages": crawled_pages or [],
    }
