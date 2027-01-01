"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.75.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.75.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.75.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("motor75.gd", "world.gd", "patrol.gd", "tests/motor75.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.74.0" in text and "26118b2c45f6b96a9275e401b350aa1900418e99f83f7902638dbd823f4f6f3a" in text
    text = text.replace("0.74.0", "0.75.0").replace("36.5 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("26118b2c45f6b96a9275e401b350aa1900418e99f83f7902638dbd823f4f6f3a", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.75.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>เริ่มเกมช่องใหม่เพื่อพบรถกระจายตามไหล่ถนนทั่วเกาะ เซฟเดิมคงรถที่จอดไว้</p>
<details><summary>ยานพาหนะ 0.75.0</summary><ul>
<li>เพิ่มรถทหาร รถตำรวจ รถตู้ และรถบรรทุกเล็ก บรรทุกได้สูงสุด 48 ชิ้นตามรุ่น</li>
<li>ตรวจเครื่องยนต์ ประตู ยาง กระจก และติดกันชนในแท็บรถยนต์</li>
<li>ถ่ายน้ำมันเข้าถังพกพาได้ 25 หน่วย เดินไปคันอื่นแล้วแตะเติมจากถังพกพา</li>
<li>จอดรอให้เพื่อนเดินถึงประตูแล้วขึ้นรถก่อนออกเดินทาง ใช้ท้ายรถเพื่อจัดของ</li>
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
