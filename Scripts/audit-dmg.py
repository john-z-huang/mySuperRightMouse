import argparse
from pathlib import Path
import re
from unicodedata import normalize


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


def image_files(volume, image):
    app = volume / "mySuperRightMouse.app"
    applications = volume / "Applications"
    if {item.name for item in volume.iterdir()} != {app.name, applications.name}:
        raise SystemExit("DMG 根目录应包含 App 和 Applications 快捷入口。")
    if not app.is_dir() or app.is_symlink():
        raise SystemExit("DMG 中的 App 应为完整的应用程序包。")
    if not applications.is_symlink() or applications.readlink() != Path("/Applications"):
        raise SystemExit("DMG 中的 Applications 快捷入口应指向 /Applications。")

    yield image, image.name
    for path in sorted(app.rglob("*")):
        name = path.relative_to(volume)
        if path.is_symlink() or any(part.startswith(".") or part.endswith(".dSYM") for part in name.parts):
            raise SystemExit("App 中含有不应分发的符号链接或调试文件。")
        if path.is_file():
            yield path, name.as_posix()


def scan_files(files, needles):
    findings = []
    for index, (path, name) in enumerate(files, start=1):
        data = name.encode("utf-8") + b"\n" + path.read_bytes()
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
            print(f"DMG 检查项 {index} | {category}")
        raise SystemExit("安装包隐私检查未通过。")


def main():
    parser = argparse.ArgumentParser(description="检查 DMG 文件和已挂载的镜像内容。")
    parser.add_argument("image", type=Path)
    parser.add_argument("volume", type=Path)
    parser.add_argument("--private-terms", type=Path)
    args = parser.parse_args()

    files = list(image_files(args.volume, args.image))
    scan_files(files, private_needles(args.private_terms))
    print(f"DMG 文件和镜像内的 {len(files) - 1} 个 App 文件通过隐私检查。")


if __name__ == "__main__":
    main()
