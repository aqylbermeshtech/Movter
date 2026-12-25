#!/usr/bin/env python3
"""Scan Movter for rule violations. Errors fail the run; warnings do not.

Usage: check-codebase.py [repo root]
"""
import re
import subprocess
import sys
from pathlib import Path

MAX_FILE_LINES = 400
MAX_LINE_LENGTH = 140
SOURCE_DIRS = ("Movter/", "MovterPlatformSDK/Sources/")
SECRET_FILES = ("Secrets.xcconfig", "GoogleService-Info.plist")

DOMAIN = re.compile(r"/Domain/|^Movter/Models/|/MovterDomain/")
SCENES = re.compile(r"/Presentation/Scenes/")
APP_LAYERS = re.compile(r"/Domain/|/Presentation/Scenes/")
NOT_THEME = re.compile(r"^(?!.*/MovterUI/Theme/)")
ANY = re.compile("")

# (level, name, which paths, forbidden pattern)
LINE_RULES = [
    ("ERROR", "domain-imports-framework", DOMAIN,
     r"^\s*(@\w+\s+)?import (UIKit|SwiftUI|Alamofire|WebKit|MovterUI|MovterNetwork|MovterStorage)\b"),
    ("ERROR", "force-try", ANY, r"\btry!"),
    ("ERROR", "force-cast", ANY, r"\bas! (?!\w*(Cell|View|Layer)\b)"),
    ("ERROR", "print", ANY, r"(?<![\w.])(print|debugPrint|NSLog)\("),
    ("ERROR", "insecure-url", ANY, r"\"http://"),
    ("WARN", "service-call-in-method", APP_LAYERS, r"\bTMDBService\.shared\.\w+\("),
    ("WARN", "navigation-outside-coordinator", SCENES, r"\bpushViewController\("),
    ("WARN", "raw-font", NOT_THEME, r"\.systemFont\(|\.font\(\.system\("),
    ("WARN", "raw-color", NOT_THEME, r"\b(UIColor|Color)\((red|hex):"),
]
COMMENT_RULES = [
    ("WARN", "todo", re.compile(r"\b(TODO|FIXME)\b")),
    ("WARN", "commented-out-code",
     re.compile(r"^\s*//\s*((let|var) \w+.*=|(private |override )?func \w+\(|return \w+$|self\.\w+.*[=(]|import \w+$)")),
]
# A quoted key, or an xcconfig-style assignment. TMDb v3 keys are 32 hex digits; v4 tokens are JWTs.
SECRET = re.compile(r"(?<![0-9a-fA-F])[0-9a-f]{32}(?![0-9a-fA-F])|\beyJ[\w-]{20,}\.[\w-]{20,}")
SECRET_SCAN_SUFFIXES = {".swift", ".plist", ".xcconfig", ".example", ".md", ".yml", ".json", ".sh", ".py"}


def tracked_files(root):
    """Files that are in git or could be added to it, so ignored files are never read."""
    out = subprocess.run(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=root, check=True, capture_output=True, text=True,
    ).stdout
    return [p for p in out.split("\0") if p and (root / p).is_file()]


def scan_swift(path, text):
    lines = text.splitlines()
    if len(lines) > MAX_FILE_LINES:
        yield "WARN", "long-file", path, 1, f"{len(lines)} lines (limit {MAX_FILE_LINES})"
    for number, line in enumerate(lines, 1):
        if len(line) > MAX_LINE_LENGTH:
            yield "WARN", "long-line", path, number, f"{len(line)} characters (limit {MAX_LINE_LENGTH})"
        if line.lstrip().startswith("//"):
            for level, name, pattern in COMMENT_RULES:
                if pattern.search(line):
                    yield level, name, path, number, line.strip()
            continue
        for level, name, where, pattern in LINE_RULES:
            if where.search(path) and re.search(pattern, line):
                yield level, name, path, number, line.strip()


def scan(root):
    files = tracked_files(root)
    for path in files:
        if Path(path).name in SECRET_FILES:
            yield "ERROR", "secret-file-in-git", path, 1, "remove it from git and revoke the key"
        if Path(path).suffix in SECRET_SCAN_SUFFIXES:
            text = (root / path).read_text(encoding="utf-8", errors="replace")
            for number, line in enumerate(text.splitlines(), 1):
                if SECRET.search(line):
                    # Never print the line: it may hold the key.
                    yield "ERROR", "possible-secret", path, number, "looks like an API key or token"
            if path.endswith(".swift") and path.startswith(SOURCE_DIRS):
                yield from scan_swift(path, text)


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parents[4]).resolve()
    findings = sorted(scan(root), key=lambda f: (f[0], f[1], f[2], f[3]))
    for level, name, path, line, detail in findings:
        print(f"{level:5} {name:30} {path}:{line}  {detail[:110]}")
    errors = sum(f[0] == "ERROR" for f in findings)
    print(f"\n{errors} errors, {len(findings) - errors} warnings")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
