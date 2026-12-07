import argparse
from pathlib import Path, PurePosixPath
import re
from unicodedata import normalize
from zipfile import ZIP_DEFLATED, ZipFile


PATTERNS = {
    "个人目录": re.compile(rb"(?:/Users/|/home/)[^ /<>\";\r\n\x00]+", re.I),
    "邮箱": re.compile(rb"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}", re.I),
    "证书身份": re.compile(rb"Apple Development:|Developer ID Application:", re.I),
    "常见凭据": re.compile(
        rb"-----BEGIN [A-Z ]*PRIVATE KEY-----|gh[pousr]_[A-Z0-9]{20,}|github_pat_[A-Z0-9_]{30,}"
        rb"|sk-(?:proj-)?[A-Z0-9_-]{20,}|AKIA[A-Z0-9]{16}",
        re.I,
    ),
    "带凭据的地址": re.compile(rb"https?://[^\s\"<>/@]+:[^\s\"<>/@]+@", re.I),
}
ENCODINGS = ("utf-8", "utf-16le", "utf-16be")
UTF16_ASCII_RUNS = (re.compile(rb"(?:[ -~]\x00){6,}"), re.compile(rb"(?:\x00[ -~]){6,}"))


def private_needles(terms_file):
    if terms_file is None:
        return set()
    terms = (line.strip() for line in terms_file.read_text(encoding="utf-8-sig").splitlines())
    return {
        normalize(form, spelling).encode(encoding).lower()
        for term in terms
        if term
        for spelling in (term, term.lower(), term.upper())
        for form in ("NFC", "NFD")
        for encoding in ENCODINGS
    }


def archive_files(app, documentation):
    for path in sorted(app.rglob("*")):
        name = f"{app.name}/{path.relative_to(app).as_posix()}"
        if path.is_symlink():
            raise SystemExit(f"安装包包含符号链接：{name}")
        if path.is_file():
            yield path, name
    yield documentation, "使用说明.md"


def scan_archive(zip_path, expected_names, needles):
    findings = []
    with ZipFile(zip_path) as archive:
        if archive.testzip() is not None or archive.comment or set(archive.namelist()) != expected_names:
            raise SystemExit("安装包文件列表或 ZIP 元数据异常。")
        for index, entry in enumerate(archive.infolist(), start=1):
            parts = PurePosixPath(entry.filename).parts
            if entry.extra or entry.comment or any(part.startswith(".") or part.endswith(".dSYM") for part in parts):
                raise SystemExit(f"安装包含有额外元数据或不应分发的文件：{entry.filename}")

            data = entry.filename.encode("utf-8") + b"\n" + archive.read(entry)
            lower_data = data.lower()
            if any(needle in lower_data for needle in needles):
                findings.append((index, "隐私词表"))
            layers = [data]
            for pattern in UTF16_ASCII_RUNS:
                layers.extend(chunk.replace(b"\x00", b"") for chunk in pattern.findall(data))
            findings.extend(
                (index, label)
                for label, pattern in PATTERNS.items()
                if any(pattern.search(layer) for layer in layers)
            )
    if findings:
        for index, category in findings:
            print(f"ZIP 条目 {index} | {category}")
        raise SystemExit("安装包隐私检查未通过。")


def main():
    parser = argparse.ArgumentParser(description="压缩 macOS App 并检查安装包隐私。")
    parser.add_argument("app", type=Path)
    parser.add_argument("documentation", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--private-terms", type=Path)
    args = parser.parse_args()

    if not args.app.is_dir() or not args.documentation.is_file():
        raise SystemExit("找不到 App 或安装说明。")

    files = list(archive_files(args.app, args.documentation))
    with ZipFile(args.output, "x", compression=ZIP_DEFLATED) as archive:
        for path, name in files:
            archive.write(path, name)
    scan_archive(args.output, {name for _, name in files}, private_needles(args.private_terms))
    print(f"安装包的 {len(files)} 个文件、文件名和 ZIP 元数据通过隐私检查。")


if __name__ == "__main__":
    main()
