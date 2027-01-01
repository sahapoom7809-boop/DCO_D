"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.72.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.72.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.72.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("site_search72.gd", "world.gd", "patrol.gd", "tests/search72.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.71.0" in text and "34d8b896e1ea8c18354c66a4dfa9d7a61403886c3b773de80c778f1c29e5bbde" in text
    text = text.replace("0.71.0", "0.72.0").replace("36.5 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("34d8b896e1ea8c18354c66a4dfa9d7a61403886c3b773de80c778f1c29e5bbde", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.72.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>สั่งทีมค้นอาคารที่สำรวจแล้ว ติดตามเส้นทางบนแผนที่ และฟังวิทยุเมื่อทีมต้องการความช่วยเหลือ</p>
<details><summary>วิธีค้นเป็นรายอาคารและจัดน้ำหนัก</summary>
<ul>
<li>เปิดชุมชน → ทีมสำรวจ → เลือกสมาชิก → เลือกค้นเป็นรายอาคาร แล้วเลือกชั้นล่างของอาคารที่ต้องการ</li>
<li>เลือกเดินหรือใช้รถ เลือกกระสุน ยา หรืออาหาร ของที่หยิบจะหายจากตู้จริง หากต้องการสำรวจต่อเนื่องให้เลือกทั้งเขต</li>
<li>เมื่อวิทยุแจ้ง SOS ให้ไปยังจุดสีส้มภายใน 45 นาทีในเกม หรือส่งทีมที่มีกระสุนในเขตเดียวกันช่วย</li>
<li>เดินไปด้านหลังรถเพื่อเปิดท้ายรถ ดูน้ำหนักที่หน้าเป้ เกิน 12 กก. จะวิ่งช้าลงและใช้แรงเพิ่ม</li>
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
