#!/usr/bin/env python3
"""
Website Footprint Extractor
============================

A passive, read-only OSINT tool that scans a website's HTML and any linked
downloadable files (PDFs, images, Office docs) to surface metadata that may
leak information: software/CMS versions, author names, internal comments,
GPS/EXIF data, and more.

Inspired by the OWASP Information Gathering Guide (WSTG-INFO series).

WARNING: Only scan sites you own or have explicit permission to test.

Usage:
    python main.py https://example.com
    python main.py https://example.com --crawl --max-files 15
"""

import argparse
import sys
from pathlib import Path

from modules import file_extractor, html_scanner, report_writer


def parse_args():
    parser = argparse.ArgumentParser(
        description="Passively extract metadata footprints from a website and its linked files."
    )
    parser.add_argument("url", help="Target website URL (must include http:// or https://)")
    parser.add_argument(
        "--crawl",
        action="store_true",
        help="Follow same-domain links one level deep to find more files",
    )
    parser.add_argument(
        "--max-files",
        type=int,
        default=10,
        help="Maximum number of files to download and inspect (default: 10)",
    )
    parser.add_argument(
        "--max-depth",
        type=int,
        default=1,
        help="Crawl depth when --crawl is set (default: 1)",
    )
    parser.add_argument(
        "--timeout",
        type=int,
        default=10,
        help="HTTP request timeout in seconds (default: 10)",
    )
    parser.add_argument(
        "--output-dir",
        default="./output",
        help="Directory to write JSON/Markdown reports (default: ./output)",
    )
    parser.add_argument(
        "--no-download",
        action="store_true",
        help="Only report links to files found; don't download/parse them",
    )
    return parser.parse_args()


def banner():
    print("=" * 60)
    print(" Website Footprint Extractor  (passive OSINT / OWASP-style)")
    print(" Use only against sites you own or are authorized to test.")
    print("=" * 60)
    print()


def scan_site(url, args):
    resp, soup = html_scanner.fetch_page(url, timeout=args.timeout)
    if soup is None:
        print(f"[!] Could not retrieve or parse {url}. Aborting.")
        sys.exit(1)

    html_metadata = html_scanner.extract_meta_tags(soup)
    headers = html_scanner.extract_headers(resp)
    comments = html_scanner.extract_comments(soup)
    cms_fingerprint = html_scanner.fingerprint_cms(resp.text, html_metadata)
    discovered_files = html_scanner.find_linked_files(
        soup, url, file_extractor.SUPPORTED_EXTENSIONS
    )

    crawled_pages = []
    if args.crawl:
        print(f"[i] Crawling same-domain links (depth={args.max_depth})...")
        seen_pages = {url}
        frontier = html_scanner.find_same_domain_links(soup, url)
        depth = 1
        while frontier and depth <= args.max_depth:
            next_frontier = []
            for page_url in frontier:
                if page_url in seen_pages:
                    continue
                seen_pages.add(page_url)
                crawled_pages.append(page_url)
                sub_resp, sub_soup = html_scanner.fetch_page(page_url, timeout=args.timeout)
                if sub_soup is None:
                    continue
                more_files = html_scanner.find_linked_files(
                    sub_soup, page_url, file_extractor.SUPPORTED_EXTENSIONS
                )
                for file_url in more_files:
                    if file_url not in discovered_files:
                        discovered_files.append(file_url)
                if depth < args.max_depth:
                    next_frontier.extend(html_scanner.find_same_domain_links(sub_soup, page_url))
            frontier = next_frontier
            depth += 1

    print(
        f"[i] Discovered {len(discovered_files)} candidate file(s) "
        f"({', '.join(file_extractor.SUPPORTED_EXTENSIONS)})."
    )

    file_results = []
    if discovered_files:
        scratch_dir = Path(args.output_dir) / "sample_downloads"
        file_results = file_extractor.process_files(
            discovered_files,
            dest_dir=scratch_dir,
            max_files=args.max_files,
            timeout=args.timeout,
            download=not args.no_download,
        )

    return report_writer.build_report(
        target_url=url,
        html_metadata=html_metadata,
        headers=headers,
        cms_fingerprint=cms_fingerprint,
        comments=comments,
        discovered_files=discovered_files,
        file_results=file_results,
        crawled_pages=crawled_pages,
    )


def print_summary(report):
    print("\n" + "=" * 50)
    print(f" Website Footprint Report: {report['target_url']}")
    print("=" * 50 + "\n")

    print("[HTML Metadata]")
    if report["html_metadata"]:
        for k, v in report["html_metadata"].items():
            print(f"  {k:<15}: {v}")
    else:
        print("  None found.")

    print("\n[HTTP Headers of Interest]")
    if report["headers"]:
        for k, v in report["headers"].items():
            print(f"  {k:<15}: {v}")
    else:
        print("  None captured.")

    print("\n[CMS/Framework Fingerprint]")
    fingerprint = ", ".join(report["cms_fingerprint"]) if report["cms_fingerprint"] else None
    print(f"  {fingerprint or 'No known signatures matched.'}")

    print(f"\n[HTML Comments Found: {len(report['comments'])}]")
    for comment in report["comments"][:10]:
        flag = "  WARNING: FLAGGED" if comment["flagged"] else ""
        print(f"  - {comment['text'][:100]}{flag}")

    print(f"\n[Discovered Files: {len(report['discovered_files'])}]")
    for file_url in report["discovered_files"][:15]:
        print(f"  - {file_url}")

    if report["file_results"]:
        print("\n[File Metadata]")
        for entry in report["file_results"]:
            print(f"  {entry['url']}")
            if entry.get("metadata"):
                for k, v in entry["metadata"].items():
                    print(f"    {k}: {v}")
            else:
                print("    (not downloaded / no metadata)")
    print()


def main():
    args = parse_args()
    if not args.url.startswith(("http://", "https://")):
        print("[!] URL must start with http:// or https://")
        sys.exit(1)

    banner()
    report = scan_site(args.url, args)
    print_summary(report)

    json_path = report_writer.write_json_report(report, args.output_dir)
    md_path = report_writer.write_markdown_report(report, args.output_dir)
    print(f"Report saved to: {json_path}")
    print(f"Report saved to: {md_path}")


if __name__ == "__main__":
    main()
