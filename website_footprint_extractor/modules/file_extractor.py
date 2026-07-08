"""
file_extractor.py

Handles downloading linked files (with size/time limits) into a local
scratch directory, then dispatches each one to metadata_utils for parsing.
"""

from pathlib import Path
from urllib.parse import unquote, urlparse
import hashlib

import requests

from . import metadata_utils

SUPPORTED_EXTENSIONS = ["pdf", "jpg", "jpeg", "png", "tiff", "tif", "docx", "xlsx", "pptx"]

MAX_FILE_SIZE_BYTES = 25 * 1024 * 1024  # 25 MB safety cap per file


def safe_filename_from_url(url):
    parsed = urlparse(url)
    name = unquote(Path(parsed.path).name) or "downloaded_file"
    stem = Path(name).stem or "downloaded_file"
    suffix = Path(name).suffix
    digest = hashlib.sha256(url.encode("utf-8")).hexdigest()[:10]
    return f"{stem}_{digest}{suffix}"


def download_file(url, dest_dir, timeout=10):
    """Download a single file to dest_dir. Returns local Path or None on failure."""
    dest_dir = Path(dest_dir)
    dest_dir.mkdir(parents=True, exist_ok=True)
    filename = safe_filename_from_url(url)
    dest_path = dest_dir / filename

    headers = {"User-Agent": "Mozilla/5.0 (compatible; WebsiteFootprintExtractor/1.0)"}
    try:
        with requests.get(url, headers=headers, timeout=timeout, stream=True) as resp:
            resp.raise_for_status()
            content_length = resp.headers.get("Content-Length")
            if content_length:
                try:
                    declared_size = int(content_length)
                except ValueError:
                    declared_size = None
                if declared_size and declared_size > MAX_FILE_SIZE_BYTES:
                    print(f"[!] Skipping {url} (declared size {content_length} bytes exceeds cap)")
                    return None

            total = 0
            with open(dest_path, "wb") as f:
                for chunk in resp.iter_content(chunk_size=8192):
                    total += len(chunk)
                    if total > MAX_FILE_SIZE_BYTES:
                        print(f"[!] Aborting download of {url} (exceeded {MAX_FILE_SIZE_BYTES} bytes)")
                        f.close()
                        dest_path.unlink(missing_ok=True)
                        return None
                    f.write(chunk)
        return dest_path
    except requests.RequestException as exc:
        print(f"[!] Failed to download {url}: {exc}")
        return None


def process_files(file_urls, dest_dir, max_files=10, timeout=10, download=True):
    """
    Download (optionally) and extract metadata for a list of file URLs.

    Returns a list of dicts:
      {"url": ..., "local_path": ..., "metadata": {...} or None}
    """
    results = []
    for url in file_urls[:max_files]:
        entry = {"url": url, "local_path": None, "metadata": None}

        if download:
            local_path = download_file(url, dest_dir, timeout=timeout)
            if local_path:
                entry["local_path"] = str(local_path)
                entry["metadata"] = metadata_utils.extract_metadata_for_file(local_path)

        results.append(entry)

    if len(file_urls) > max_files:
        print(f"[i] {len(file_urls) - max_files} additional file(s) found but skipped "
              f"(increase --max-files to include them).")

    return results
