"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.86.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.86.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.86.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("character79.gd", "world.gd", "skills.gd", "tests/outfit86.gd", "outfitter86.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.85.0" in text and "c907421aa84fc0abcd52f9ba2d6bda4ef20c0f20bde15e177150a8c85e2240cf" in text
    text = text.replace("Last Frontier 0.85.0", "Last Frontier 0.86.0").replace("Last-Frontier-0.85.0", "Last-Frontier-0.86.0").replace("36.6 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("c907421aa84fc0abcd52f9ba2d6bda4ef20c0f20bde15e177150a8c85e2240cf", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.86.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>เพิ่มของ 24 ชนิด • กระเป๋าจำกัดทั้งน้ำหนักและช่อง • เปลี่ยนชุดเกราะและอุปกรณ์ • ซ่อมรถด้วยชุดเครื่องมือ</p>
<details><summary>อุปกรณ์ภาคสนาม 0.86.0</summary><ul>
<li>เริ่มต้น 12 ช่อง 24 กก. เป้เดินทาง 16 ช่อง 32 กก. เป้สนาม 20 ช่อง 42 กก. แตะของสองครั้งเพื่อสวม อุปกรณ์ที่สวมยังมีน้ำหนัก</li>
<li>ค้นกล่องเครื่องมือหาชุดซ่อมรถและยางอะไหล่ จอดรถแล้วกดซ่อม หรือฝากชุดไว้ให้ช่างที่ฐาน</li>
<li>ค้นตู้เสื้อผ้าหาเป้และรองเท้า ตู้ปืนหาเกราะและอาวุธ ครัวหาอาหาร ตู้ยาหาเวชภัณฑ์</li>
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
