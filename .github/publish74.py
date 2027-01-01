"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.74.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.74.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.74.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("traverse74.gd", "world.gd", "patrol.gd", "tests/traverse74.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.73.0" in text and "4295d7f668936b753b43581b939ed78050becd918869a28229b71cbcbf177e66" in text
    text = text.replace("0.73.0", "0.74.0").replace("36.5 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("4295d7f668936b753b43581b939ed78050becd918869a28229b71cbcbf177e66", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.74.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>เข้าใกล้บันไดฝั่งในของประตูฐาน แตะปีนขึ้นจุดยิง หรือกด E แตะอีกครั้งเมื่อถึงด้านบนเพื่อลง</p>
<details><summary>ท่าทางและอาวุธ 0.74.0</summary><ul>
<li>ระหว่างปีน แตะหยุดปีนได้ บันไดอาคารมีปุ่มบอกชั้นปลายทาง</li>
<li>กระโดด (O) และหลบ (Alt) ใช้แรง 14 หน่วย บนจุดยิงปุ่มกระโดดจะใช้ข้ามรั้วออกไปด้านนอก</li>
<li>ย่อตัวแล้วใช้มีดโจมตีซอมบี้ทั่วไปจากด้านหลังในระยะประชิด</li>
<li>ถือปืนสั้นหรือมีดแล้วเห็นปืนยาวที่สะพายอยู่ นำเข้าเซฟเดิมผ่านเมนูนาฬิกา</li>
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
