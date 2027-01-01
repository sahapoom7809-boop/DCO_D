"""Package only the APK verified by the Android job and its source commit."""
import hashlib
from pathlib import Path
import subprocess
import sys
import time
import urllib.request
from zipfile import ZipFile

root = Path("downloads")
name = "Last-Frontier-0.73.0"
page = Path("test-report/index.html")
raw = "https://raw.githubusercontent.com/sahapoom7809-boop/DCO_D/main/"
render = "https://last-frontier-test.onrender.com/?release=0.73.0"


def package():
    apk = Path("build/Last-Frontier.apk")
    data = apk.read_bytes()
    with ZipFile(apk) as app:
        assert app.testzip() is None
        assert b"0.73.0" in app.read("assets/project.binary")
    assert 33600000 < len(data) <= 42000000
    archive = root / (name + "-source.zip")
    assert not list(root.glob(name + "*")), "Release already exists"
    subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "HEAD",
                    ".", ":(exclude)downloads", ":(exclude)test-report"], check=True)
    with ZipFile(archive) as src:
        assert src.testzip() is None
        for path in ("facilities73.gd", "world.gd", "patrol.gd", "tests/bases73.gd"):
            assert src.read(path) == Path(path).read_bytes()
    for i, start in enumerate(range(0, len(data), 8400000), 1):
        (root / f"{name}.apk.{i:03}").write_bytes(data[start:start+8400000])
    assert b"".join(f.read_bytes() for f in sorted(root.glob(name + ".apk.*"))) == data
    digest = hashlib.sha256(data).hexdigest()
    text = page.read_text()
    assert "0.72.0" in text and "56ee0da76521076ad57b6f8a3aba374e8b03c51cd7ffd1f5c2551dc06b0f59fa" in text
    text = text.replace("0.72.0", "0.73.0").replace("36.5 MiB", f"{len(data)/1048576:.1f} MiB")
    text = text.replace("56ee0da76521076ad57b6f8a3aba374e8b03c51cd7ffd1f5c2551dc06b0f59fa", digest)
    start = text.index("<p>", text.index("<h2>Last Frontier 0.73.0"))
    end = text.index("</p>", start)+4
    text = text[:start]+"""<p>เริ่มเกมใหม่เพื่อเดินสำรวจฐานเพิ่ม 4 แห่ง เลือกฐานในตัววางแผนด้านล่างเพื่อดูพื้นที่และโบนัส</p>
<details><summary>บันไดแนวรั้ว ไฟฟ้า น้ำ และการซ่อม</summary>
<ul>
<li>เดินขึ้นบันไดสองข้างประตูฐานเพื่อยืนยิงออกไปนอกรั้ว</li>
<li>ติดตั้งไฟและน้ำในแท็บบริหารชุมชน ระบบละ 4 อะไหล่ เมื่อไฟทำงาน ปั๊มจ่ายน้ำได้ 5 หน่วยต่อรอบ ติดตั้งไว้ที่ฐานใดจะอยู่ที่ฐานนั้น</li>
<li>ประตูบ้านและหน้าต่างที่ถูกพังใช้ 1 อะไหล่ซ่อม เข้าใกล้แล้วแตะปุ่มซ่อมหรือกด V</li>
<li>นำเข้าเซฟเดิมได้จากเมนูนาฬิกา เซฟเดิมยังใช้ผังเก่า</li>
</ul></details>"""+text[end:]
    first = text.index("const sites=")
    last = text.index("];",first)
    text = text[:last]+""",['รพ.สนเหนือ',-126,-187,5,'ชุดยา +2 ยาแก้เชื้อ +1'],['เรือนจำหินแดง',190,-116,7,'ลูกซอง +8 อะไหล่ +2'],['ห้างริมน้ำ',121,176,6,'อาหาร +5 น้ำ +3'],['สนามบินตะวันตก',-171,137,8,'อะไหล่ +6 ไรเฟิล +8']"""+text[last:]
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
