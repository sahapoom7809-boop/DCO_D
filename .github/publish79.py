"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.79.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.79.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.79.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("character79.gd", "world.gd", "skills.gd", "tests/growth79.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.78.0" in text and "33fe49e6ded0316221b351761a1e4ea7a87da1e7fc49f6f20b25db99a6cef474" in text
    text = text.replace("Last Frontier 0.78.0", "Last Frontier 0.79.0").replace("Last-Frontier-0.78.0", "Last-Frontier-0.79.0").replace("36.5 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("33fe49e6ded0316221b351761a1e4ea7a87da1e7fc49f6f20b25db99a6cef474", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.79.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>อาชีพติดตัวผู้รอดชีวิตแต่ละคน เปิดชุมชนแล้วดูแฟ้มทักษะเพื่อเช็กผลของอาชีพทั้ง 10 แบบ ฝึกจากการลงมือทำ ระดับ 4 รับโบนัสเพิ่ม ระดับ 7 พัฒนาสายเชี่ยวชาญอัตโนมัติ คู่มือช่วยให้ฝึกเร็วขึ้น 25%</p>
<details><summary>บ้านและการสำรวจ 0.79.0</summary><ul>
<li>เพิ่มบ้านสองชั้นตามถนนรอบนอก เดินขึ้นลงบันไดพร้อมท่าก้าว ประตูหมุนตามบานพับและเห็นรอยร้าวบนกระจก</li>
<li>ยามบนหอยิงพลาดได้ ความแม่นขึ้นกับทักษะ ระยะและสภาพร่างกาย ยิงโดนถึงได้ค่าฝึก</li>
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
