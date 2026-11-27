#!/usr/bin/env python3
"""Frame the real Android footage and turn cue points into chapter captions."""

import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TEMP = ROOT / "tmp"
RAW = TEMP / "encore-raw.mp4"
OUTPUT = ROOT / "docs" / "demo" / "encore-demo.mp4"
INK, PAPER, LIME, RULE = "0x171814", "0xF2EFE4", "0xD9FA47", "0x47483E"
BOLD = "assets/fonts/BeVietnamPro-Black.ttf"
BODY = "assets/fonts/BeVietnamPro-Regular.ttf"
MONO = "assets/fonts/IBMPlexMono-Medium.ttf"
WIDTH, HEIGHT = 1600, 1000


def main():
    cues = json.loads((TEMP / "encore-cues.json").read_text())
    chapters = [
        (0, cues["MAP"], "ENCORE / DEMO ANDROID", "ĐÊM NGOÀI\nTẦN SỐ",
         "Sơ đồ 200 vị trí trên một canvas.\nStanding, VIP và Standard.", 1, False),
        (cues["MAP"], cues["PINCH"], "01 / ĐỌC SƠ ĐỒ", "BỐN TRẠNG THÁI",
         "Còn trống theo màu khu. Chấm là đã đặt,\nX là tạm khóa, dấu kiểm là đang chọn.", 1, False),
        (cues["PINCH"], cues["PAN"], "02 / TƯƠNG TÁC", "CHỤM HAI NGÓN",
         "Hai vòng tròn là điểm chạm trên màn hình.\nSơ đồ phóng quanh tâm của hai ngón.", 1, False),
        (cues["PAN"], cues["HIT"], "02 / TƯƠNG TÁC", "KÉO MỘT NGÓN",
         "Di chuyển góc nhìn sau khi phóng to.\nBiên pan giữ sơ đồ trong vùng có thể xem.", 1, False),
        (cues["HIT"], cues["FILTER"], "02 / TƯƠNG TÁC", "CHẠM SÁT MÉP",
         "Lần chạm đầu chọn đúng ghế sau pan và zoom.\nCuống vé cập nhật khi chọn hoặc bỏ chọn.", 1.10, False),
        (cues["FILTER"], cues["SHEET"], "03 / BỘ LỌC", "ĐỔI KHU",
         "Các khu ngoài bộ lọc mờ đi.\nHai vị trí đã chọn vẫn nằm trong danh sách.", 1, False),
        (cues["SHEET"], cues["RESET"], "04 / DANH SÁCH CHỌN", "KÉO MỞ CUỐNG VÉ",
         "Chạm một dòng để định vị lại ghế.\nXóa một dòng để bỏ chọn ngay trên sơ đồ.", 1.27, False),
        (cues["RESET"], cues["ROTATE"], "05 / RESET VIEW", "VỀ GÓC BAN ĐẦU",
         "Nút tâm ngắm đưa bản đồ về 1.0×.\nKhu đang lọc và vị trí đã chọn vẫn giữ nguyên.", 1, False),
        (cues["ROTATE"], cues["LANDSCAPE"] + .2, "06 / XOAY MÀN HÌNH", "ĐỔI GÓC",
         "Giữ vị trí đã chọn, bộ lọc và mức zoom.", 1.35, False),
        (cues["LANDSCAPE"] + .2, cues["LANDSCAPE"] + 4.6,
         "06 / XOAY MÀN HÌNH", "DANH SÁCH BÊN PHẢI",
         "Cùng lựa chọn, bộ lọc và mức zoom sau khi xoay.", 1, True),
        (cues["LANDSCAPE"] + 4.6, cues["TICKET"], "06 / XOAY MÀN HÌNH", "TRỞ VỀ DỌC",
         "Danh sách trở về mép dưới.\nVị trí đã chọn vẫn còn trong cuống vé.", 1.4, False),
        (cues["TICKET"], cues["RECEIPT"], "07 / TÌM VÀ XÁC NHẬN", "TỪ MÃ ĐẾN VÉ",
         "Tìm theo mã vị trí để định vị trên sơ đồ.\nKiểm tra lựa chọn trước khi xác nhận.", 1.12, False),
        (cues["RECEIPT"], cues["DONE"] - .35, "07 / TÌM VÀ XÁC NHẬN", "VÉ ĐÃ LƯU",
         "Mở lại ứng dụng để xem vé mẫu đã lưu.\nGiá hiển thị chỉ dùng trong bản demo.", 1, False),
    ]
    # Android screenrecord emits sparse frames when a screen stays still.
    # Fill the timeline before cutting so an unchanged chapter still has footage.
    sources = "".join(f"[source{i}]" for i in range(len(chapters)))
    filters = [f"[0:v]fps=30,split={len(chapters)}{sources}"]
    for index, (start, end, label, title, note, speed, wide) in enumerate(chapters):
        left_text = [
            (label, MONO, LIME, 22, 72, 56),
            (title, BOLD, PAPER, 49 if wide else 58, 72, 97 if wide else 294),
            (note, BODY, PAPER, 24, 72, 171 if wide else 474),
        ]
        for part, value in enumerate(left_text):
            (TEMP / f"encore-text-{index}-{part}.txt").write_text(value[0])

        frame_count = (end - start) / speed
        filters.append(
            f"color=c={INK}:s={WIDTH}x{HEIGHT}:r=30:d={frame_count:.3f}"
            f",drawbox=x=72:y=38:w=1456:h=1:color={RULE}:t=fill"
            f",drawbox=x=72:y=936:w=1456:h=1:color={RULE}:t=fill"
            + ("" if wide else f",drawbox=x=72:y=254:w=46:h=5:color={LIME}:t=fill")
            + "".join(
                f",drawtext=fontfile={font}:textfile=tmp/encore-text-{index}-{part}.txt"
                f":fontsize={size}:fontcolor={color}:x={x}:y={y}:line_spacing=10"
                for part, (_, font, color, size, x, y) in enumerate(left_text)
            )
            + f"[canvas{index}]"
        )
        crop = "crop=720:404:0:438,scale=1196:670" if wide else "scale=480:854"
        filters.append(
            f"[source{index}]trim=start={start:.3f}:end={end:.3f},setpts=(PTS-STARTPTS)/{speed},"
            f"fps=30,{crop},setsar=1[ui{index}]"
        )
        position = "202:233" if wide else "950:63"
        x, y = map(int, position.split(":"))
        w, h = (1196, 670) if wide else (480, 854)
        filters.append(
            f"[canvas{index}]drawbox=x={x - 1}:y={y - 1}:w={w + 2}:h={h + 2}:color={RULE}:t=1[border{index}];"
            f"[border{index}][ui{index}]overlay={position}:shortest=1[out{index}]"
        )
    filters.append("".join(f"[out{i}]" for i in range(len(chapters))) +
                   f"concat=n={len(chapters)}:v=1:a=0[video]")
    script = TEMP / "encore-edit.ffgraph"
    script.write_text(";\n".join(filters))
    edited = TEMP / "encore-edited.mp4"
    subprocess.run([
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(RAW),
        "-/filter_complex", str(script), "-map", "[video]", "-c:v", "libx264",
        "-preset", "fast", "-crf", "19", "-threads", "6",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(edited),
    ], cwd=ROOT, check=True)
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    edited.replace(OUTPUT)

    elapsed = 0.0
    chapter_lines = []
    for start, end, _, title, _, speed, _ in chapters:
        whole = int(elapsed)
        chapter_lines.append(f"{whole // 60:02}:{whole % 60:02}  {title.replace(chr(10), ' ')}")
        elapsed += (end - start) / speed
    (TEMP / "encore-edit-timeline.txt").write_text("\n".join(chapter_lines) + "\n")


if __name__ == "__main__":
    main()
