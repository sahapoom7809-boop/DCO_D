"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.85.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.85.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.85.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("character79.gd", "world.gd", "skills.gd", "tests/perimeter85.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.84.0" in text and "eb7ec1470dc720087adfd7ae2fe42c52b82494b79c2f73ab0fcb1930dabac084" in text
    text = text.replace("Last Frontier 0.84.0", "Last Frontier 0.85.0").replace("Last-Frontier-0.84.0", "Last-Frontier-0.85.0").replace("36.6 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("eb7ec1470dc720087adfd7ae2fe42c52b82494b79c2f73ab0fcb1930dabac084", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.85.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>เปิดศูนย์บัญชาการ › ก่อสร้างและป้องกัน แล้วเลือกปุ่มด้านล่างซ้ายเพื่อติดตั้งแนวเสริมรอบฐาน อัปเกรดแยกจากกำแพงหลักได้ 4 ระดับ</p>
<details><summary>แนวป้องกัน 0.85.0</summary><ul>
<li>ลวดหนามชะลอการปีน แผงหนามสร้างความเสียหาย รั้วไฟฟ้าช็อตให้ชะงัก และเหล็กไฟฟ้าทนแรงบุกได้มากที่สุด เมื่อไฟดับยังชะลอซอมบี้ได้</li>
<li>แผนผังใช้สีส้มแทนช่วงที่ชำรุด สีแดงแทนช่วงที่พัง ซ่อมที่โต๊ะฐานหรือเปิดซ่อมอัตโนมัติได้ กับดักเดิมย้ายเป็นระดับ 1</li>
</ul></details>"""+text[end:]
    assert name + ".apk" in text and name + "-source.zip" in text
    page.write_text(text)
    print("RELEASE APK SHA256", digest, "bytes", len(data), "source", archive.stat().st_size)


def confirm(url, path):
    for i in range(12):
        try:
            with urllib.request.urlopen(url, timeout=25) as response:
                if response.read() == path.read_bytes():
                    print("RELEASE verified", url, flush=True)
                    return
        except OSError as exc:
            print(str(exc), flush=True)
        time.sleep(10)
    raise RuntimeError("Could not verify " + url)


if __name__ == "__main__":
    if sys.argv[1:] == ["check"]:
        files = sorted(root.glob(name + "*"))
        assert len(files) == 6
        for file in files:
            confirm(raw + str(file), file)
        confirm(render, page)
    else:
        package()
