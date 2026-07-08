"""
html_scanner.py

Passive analysis of a single HTML page:
 - <meta> tags (generator, author, description, etc.)
 - HTML comments (flagged if they contain suspicious keywords)
 - HTTP response headers (Server, X-Powered-By, Set-Cookie names, etc.)
 - Basic CMS / framework fingerprinting based on generator tag,
   common file paths, and marker strings in the HTML.
"""

import re
from urllib.parse import urljoin, urlparse

import requests
from bs4 import BeautifulSoup, Comment

# Keywords that make a comment worth flagging for the user's attention.
SUSPICIOUS_COMMENT_KEYWORDS = [
    "todo", "fixme", "hack", "password", "passwd", "secret", "api_key",
    "apikey", "token", "internal", "debug", "credentials", "private",
    "backup", "staging", "dev only", "do not deploy",
]

# Very small set of well-known CMS/framework fingerprints for demonstration.
CMS_SIGNATURES = {
    "WordPress": [r"wp-content", r"wp-includes", r"wordpress"],
    "Drupal": [r"sites/default/files", r"drupal\.js", r"/drupal/"],
    "Joomla": [r"/media/jui/", r"joomla"],
    "Shopify": [r"cdn\.shopify\.com", r"shopify"],
    "Wix": [r"static\.wixstatic\.com"],
    "Squarespace": [r"squarespace\.com"],
    "React": [r"__next|_next/static|react-dom"],
    "Angular": [r"ng-version"],
    "Vue.js": [r"data-v-|__vue__"],
}

NON_PAGE_EXTENSIONS = {
    "7z", "avi", "css", "csv", "doc", "docx", "gif", "gz", "ico", "jpeg",
    "jpg", "js", "json", "mov", "mp3", "mp4", "pdf", "png", "ppt", "pptx",
    "rar", "rss", "svg", "tar", "tif", "tiff", "txt", "webp", "xls", "xlsx",
    "xml", "zip",
}


def fetch_page(url, timeout=10):
    """Fetch a URL and return (response_object, BeautifulSoup) or (None, None) on failure."""
    headers = {
        "User-Agent": (
            "Mozilla/5.0 (compatible; WebsiteFootprintExtractor/1.0; "
            "+https://owasp.org/www-project-web-security-testing-guide/)"
        )
    }
    try:
        resp = requests.get(url, headers=headers, timeout=timeout)
        resp.raise_for_status()
    except requests.RequestException as exc:
        print(f"[!] Failed to fetch {url}: {exc}")
        return None, None

    content_type = resp.headers.get("Content-Type", "").lower()
    if content_type and "html" not in content_type and "xml" not in content_type:
        print(f"[!] Skipping non-HTML response from {url}: {content_type}")
        return resp, None

    soup = BeautifulSoup(resp.text, "lxml")
    return resp, soup


def extract_meta_tags(soup):
    """Return a dict of interesting <meta> tag name/content pairs."""
    interesting = {}
    if soup is None:
        return interesting

    for tag in soup.find_all("meta"):
        name = tag.get("name") or tag.get("property")
        content = tag.get("content")
        if name and content:
            interesting[name.lower()] = content

    generator_tag = soup.find("meta", attrs={"name": re.compile("generator", re.I)})
    if generator_tag and generator_tag.get("content"):
        interesting["generator"] = generator_tag["content"]

    return interesting


def extract_comments(soup):
    """
    Return a list of dicts: {"text": ..., "flagged": bool, "reason": [...]}
    for every HTML comment found in the page.
    """
    results = []
    if soup is None:
        return results

    comments = soup.find_all(string=lambda text: isinstance(text, Comment))
    for c in comments:
        text = c.strip()
        if not text:
            continue
        matched = [kw for kw in SUSPICIOUS_COMMENT_KEYWORDS if kw in text.lower()]
        results.append({
            "text": text[:500],  # cap length defensively
            "flagged": bool(matched),
            "reason": matched,
        })
    return results


def extract_headers(resp):
    """Pull out a handful of security/fingerprinting-relevant response headers."""
    if resp is None:
        return {}
    keys_of_interest = [
        "Server", "X-Powered-By", "X-Generator", "X-AspNet-Version",
        "X-AspNetMvc-Version", "Via", "X-Backend-Server",
    ]
    found = {k: resp.headers[k] for k in keys_of_interest if k in resp.headers}

    # Cookie *names* only (not values) can hint at frameworks (e.g. PHPSESSID, laravel_session)
    cookie_names = list(resp.cookies.keys())
    if cookie_names:
        found["cookie_names"] = cookie_names

    return found


def fingerprint_cms(html_text, meta_tags):
    """Return a list of CMS/framework names that appear to match, based on simple regex signatures."""
    matches = []
    generator = meta_tags.get("generator", "")
    for name, patterns in CMS_SIGNATURES.items():
        if name.lower() in generator.lower():
            matches.append(name)
            continue
        for pat in patterns:
            if re.search(pat, html_text, re.I):
                matches.append(name)
                break
    return sorted(set(matches))


def find_linked_files(soup, base_url, extensions):
    """
    Find <a href="..."> and other resource links pointing to files with the
    given extensions (e.g. pdf, jpg, docx). Returns a de-duplicated list of
    absolute URLs.
    """
    found = set()
    if soup is None:
        return []

    tags_and_attrs = [("a", "href"), ("img", "src"), ("link", "href"), ("script", "src")]
    ext_pattern = re.compile(r"\.(" + "|".join(extensions) + r")($|\?)", re.I)

    for tag_name, attr in tags_and_attrs:
        for tag in soup.find_all(tag_name):
            val = tag.get(attr)
            if not val:
                continue
            if ext_pattern.search(val):
                found.add(urljoin(base_url, val))

    return sorted(found)


def find_same_domain_links(soup, base_url):
    """Return same-domain page links (for shallow crawling), excluding files/fragments."""
    if soup is None:
        return []

    base_domain = urlparse(base_url).netloc
    links = set()
    for tag in soup.find_all("a", href=True):
        href = tag["href"]
        full = urljoin(base_url, href)
        parsed = urlparse(full)
        if parsed.netloc != base_domain:
            continue
        if parsed.fragment:
            full = full.split("#")[0]
            parsed = urlparse(full)
        ext = parsed.path.rsplit(".", 1)[-1].lower() if "." in parsed.path else ""
        if ext in NON_PAGE_EXTENSIONS:
            continue
        if not full or full == base_url:
            continue
        links.add(full)
    return sorted(links)
