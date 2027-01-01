"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.76.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.76.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.76.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("climate76.gd", "world.gd", "patrol.gd", "tests/climate76.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.75.0" in text and "84defeaa79867e7f8018463c64c27bec363bb49830bd43f6456e67efc83b0930" in text
    text = text.replace("0.75.0", "0.76.0").replace("36.5 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("84defeaa79867e7f8018463c64c27bec363bb49830bd43f6456e67efc83b0930", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.76.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>พายุช่วยกลบเสียง หมอกลดระยะมองเห็นของซอมบี้ ฝูงที่ได้ยินเสียงจะแสดงเส้นประไปยังต้นเสียงบนแผนที่</p>
<details><summary>ฝูงซอมบี้และสภาพอากาศ 0.76.0</summary><ul>
<li>ตั้งแต่คืนวันที่ 4 ระวังนักล่าราตรีพุ่งเข้าหา เมื่อถึงวันที่ 5 ตัวทุบเริ่มบุกประตูฐาน</li>
<li>บ้านติดเชื้อแพร่ไปยังบ้านใกล้เคียงก่อน ทำลายรังเพื่อพักการติดเชื้อที่บ้านหลังนั้น 3 วัน</li>
<li>ขับช้าลงเพื่อลดเสียงเครื่องยนต์ แถบขวาบนบอกสภาพอากาศและช่วงกลางคืน</li>
<li>ยังมีรถกระจายตามไหล่ถนนในเกมใหม่ และนำเข้าเซฟเดิมได้จากเมนูนาฬิกา</li>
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
