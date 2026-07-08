"""
metadata_utils.py

Per-filetype metadata extraction helpers.

Priority order for images: exiftool (if installed) -> Pillow fallback.
For PDFs: pypdf, with an optional exiftool pass layered on top for extra
fields. For Office docs: the relevant python-* library's core properties.
"""

import json
import shutil
import subprocess
from pathlib import Path

GPS_KEYS = ("GPSLatitude", "GPSLongitude", "GPS Position", "GPS Latitude", "GPS Longitude")


def _exiftool_available():
    return shutil.which("exiftool") is not None


def run_exiftool(filepath, timeout=15):
    """Run exiftool -json on a file and return a dict, or None if unavailable/failed."""
    if not _exiftool_available():
        return None
    try:
        proc = subprocess.run(
            ["exiftool", "-json", "-a", "-u", str(filepath)],
            capture_output=True,
            text=True,
            timeout=timeout,
            check=True,
        )
        data = json.loads(proc.stdout)
        if data and isinstance(data, list):
            result = data[0]
            result.pop("SourceFile", None)
            return result
    except (subprocess.SubprocessError, json.JSONDecodeError, OSError):
        return None
    return None


def extract_pdf_metadata(filepath):
    """Extract metadata from a PDF using pypdf; falls back gracefully if missing."""
    metadata = {}
    try:
        from pypdf import PdfReader
    except ImportError:
        metadata["_error"] = "pypdf not installed; run `pip install pypdf`"
        return metadata

    try:
        reader = PdfReader(str(filepath))
        info = reader.metadata or {}
        for key, value in info.items():
            clean_key = key.lstrip("/")
            metadata[clean_key] = str(value)
        metadata["num_pages"] = len(reader.pages)
    except Exception as exc:  # noqa: BLE001
        metadata["_error"] = f"Failed to parse PDF: {exc}"

    exif_extra = run_exiftool(filepath)
    if exif_extra:
        for k, v in exif_extra.items():
            metadata.setdefault(f"exiftool_{k}", v)

    return metadata


def extract_image_metadata(filepath):
    """Extract EXIF metadata from an image, preferring exiftool."""
    metadata = {}

    exif_data = run_exiftool(filepath)
    if exif_data:
        metadata.update(exif_data)
        _flag_gps(metadata)
        return metadata

    try:
        from PIL import Image
        from PIL.ExifTags import GPSTAGS, TAGS
    except ImportError:
        metadata["_error"] = "Pillow not installed; run `pip install Pillow`"
        return metadata

    try:
        img = Image.open(filepath)
        metadata["format"] = img.format
        metadata["size"] = f"{img.width}x{img.height}"
        exif = img.getexif()
        if exif:
            for tag_id, value in exif.items():
                tag = TAGS.get(tag_id, tag_id)
                if tag == "GPSInfo":
                    gps_data = {}
                    for gps_id in value:
                        gps_tag = GPSTAGS.get(gps_id, gps_id)
                        gps_data[gps_tag] = value[gps_id]
                    metadata["GPSInfo"] = gps_data
                else:
                    metadata[str(tag)] = str(value)
    except Exception as exc:  # noqa: BLE001
        metadata["_error"] = f"Failed to read image metadata: {exc}"

    _flag_gps(metadata)
    return metadata


def _flag_gps(metadata):
    if any(k in metadata for k in GPS_KEYS) or "GPSInfo" in metadata:
        metadata["_gps_warning"] = "WARNING: GPS/location data present in file metadata!"


def extract_docx_metadata(filepath):
    metadata = {}
    try:
        import docx
    except ImportError:
        metadata["_error"] = "python-docx not installed; run `pip install python-docx`"
        return metadata
    try:
        doc = docx.Document(str(filepath))
        props = doc.core_properties
        for attr in (
            "author",
            "last_modified_by",
            "created",
            "modified",
            "title",
            "subject",
            "comments",
            "category",
            "revision",
        ):
            value = getattr(props, attr, None)
            if value:
                metadata[attr] = str(value)
    except Exception as exc:  # noqa: BLE001
        metadata["_error"] = f"Failed to parse DOCX: {exc}"
    return metadata


def extract_xlsx_metadata(filepath):
    metadata = {}
    try:
        import openpyxl
    except ImportError:
        metadata["_error"] = "openpyxl not installed; run `pip install openpyxl`"
        return metadata
    try:
        wb = openpyxl.load_workbook(str(filepath), read_only=True)
        props = wb.properties
        for attr in (
            "creator",
            "lastModifiedBy",
            "created",
            "modified",
            "title",
            "subject",
            "description",
            "company",
        ):
            value = getattr(props, attr, None)
            if value:
                metadata[attr] = str(value)
    except Exception as exc:  # noqa: BLE001
        metadata["_error"] = f"Failed to parse XLSX: {exc}"
    return metadata


def extract_pptx_metadata(filepath):
    metadata = {}
    try:
        from pptx import Presentation
    except ImportError:
        metadata["_error"] = "python-pptx not installed; run `pip install python-pptx`"
        return metadata
    try:
        prs = Presentation(str(filepath))
        props = prs.core_properties
        for attr in (
            "author",
            "last_modified_by",
            "created",
            "modified",
            "title",
            "subject",
            "comments",
            "company",
        ):
            value = getattr(props, attr, None)
            if value:
                metadata[attr] = str(value)
        metadata["num_slides"] = len(prs.slides)
    except Exception as exc:  # noqa: BLE001
        metadata["_error"] = f"Failed to parse PPTX: {exc}"
    return metadata


EXTRACTORS = {
    ".pdf": extract_pdf_metadata,
    ".jpg": extract_image_metadata,
    ".jpeg": extract_image_metadata,
    ".png": extract_image_metadata,
    ".tiff": extract_image_metadata,
    ".tif": extract_image_metadata,
    ".docx": extract_docx_metadata,
    ".xlsx": extract_xlsx_metadata,
    ".pptx": extract_pptx_metadata,
}


def extract_metadata_for_file(filepath):
    """Dispatch to the correct extractor based on file extension."""
    ext = Path(filepath).suffix.lower()
    extractor = EXTRACTORS.get(ext)
    if extractor is None:
        return {"_error": f"No metadata extractor available for extension '{ext}'"}
    return extractor(filepath)
