#!/usr/bin/env python3
"""Edit the 2-part Encore 2D+3D Android showcase into a polished 4–5 min video
with full-screen Swiss chapter title cards, styled Vietnamese subtitles,
progress bar, and crisp portrait/landscape framing."""

import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
TEMP = ROOT / "tmp" / "showcase"
PART1 = TEMP / "part1.mp4"
PART2 = TEMP / "part2.mp4"
CUES_FILE = TEMP / "cues.json"
OUTPUT = ROOT / "docs" / "demo" / "encore-demo.mp4"

INK = "0x171814"
CARD = "0x20221D"
PAPER = "0xF2EFE4"
MUTED = "0xB8B4A7"
LIME = "0xD9FA47"
RULE = "0x3D3F36"

BLACK = "assets/fonts/BeVietnamPro-Black.ttf"
SEMIBOLD = "assets/fonts/BeVietnamPro-SemiBold.ttf"
REGULAR = "assets/fonts/BeVietnamPro-Regular.ttf"
MONO = "assets/fonts/IBMPlexMono-Medium.ttf"

W, H = 1600, 1000
FPS = 30
MAX_TOTAL_SEC = 286.0  # Stay safely under the 5:00 (300s) exam ceiling.


def write_txt(name: str, text: str) -> str:
    p = TEMP / name
    p.write_text(text, encoding="utf-8")
    return str(p.relative_to(ROOT))


def probe_duration(path: Path) -> float:
    out = subprocess.check_output(
        [
            "ffprobe", "-v", "error",
            "-show_entries", "format=duration",
            "-of", "default=noprint_wrappers=1:nokey=1",
            str(path),
        ],
        text=True,
    ).strip()
    return float(out)


def render_title_card(
    out_path: Path,
    duration: float,
    tag: str,
    title: str,
    subtitle: str,
    footer: str,
    is_hero: bool = False,
):
    f_tag = write_txt(out_path.stem + "_tag.txt", tag)
    f_title = write_txt(out_path.stem + "_title.txt", title)
    f_sub = write_txt(out_path.stem + "_sub.txt", subtitle)
    f_foot = write_txt(out_path.stem + "_foot.txt", footer)

    title_size = 86 if is_hero else 72
    title_y = 285 if is_hero else 300
    sub_y = 530 if is_hero else 520
    fade_out = max(0.2, duration - 0.38)

    vf = (
        f"color=c={INK}:s={W}x{H}:r={FPS}:d={duration:.3f},"
        # Architectural hairline rules top & bottom
        f"drawbox=x=96:y=62:w=1408:h=1:color={RULE}:t=fill,"
        f"drawbox=x=96:y=920:w=1408:h=1:color={RULE}:t=fill,"
        # Signature lime accent vertical stripe beside headline
        f"drawbox=x=96:y={title_y - 10}:w=10:h=215:color={LIME}:t=fill,"
        # Top-right subtle geometric corner bracket
        f"drawbox=x=1444:y=86:w=60:h=3:color={LIME}:t=fill,"
        f"drawbox=x=1501:y=86:w=3:h=60:color={LIME}:t=fill,"
        # Texts
        f"drawtext=fontfile={MONO}:textfile={f_tag}:fontsize=24:fontcolor={LIME}:x=96:y=92,"
        f"drawtext=fontfile={BLACK}:textfile={f_title}:fontsize={title_size}:fontcolor={PAPER}:x=136:y={title_y}:line_spacing=14,"
        f"drawtext=fontfile={SEMIBOLD}:textfile={f_sub}:fontsize=28:fontcolor={MUTED}:x=136:y={sub_y}:line_spacing=12,"
        f"drawtext=fontfile={MONO}:textfile={f_foot}:fontsize=19:fontcolor={MUTED}:x=96:y=868,"
        f"fade=t=in:st=0:d=0.35,fade=t=out:st={fade_out:.3f}:d=0.35"
    )
    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-f", "lavfi", "-i", vf,
            "-c:v", "libx264", "-preset", "medium", "-crf", "20",
            "-pix_fmt", "yuv420p", "-r", str(FPS),
            str(out_path),
        ],
        cwd=ROOT,
        check=True,
    )


def render_scene_clip(
    out_path: Path,
    src_video: Path,
    start: float,
    end: float,
    speed: float,
    wide: bool,
    act_tag: str,
    title: str,
    subtitle: str,
    badge: str,
    tech_note: str,
    progress_ratio: float,
):
    dur = max(0.5, (end - start) / speed)
    f_tag = write_txt(out_path.stem + "_tag.txt", act_tag)
    f_title = write_txt(out_path.stem + "_title.txt", title)
    f_sub = write_txt(out_path.stem + "_sub.txt", subtitle)
    f_badge = write_txt(out_path.stem + "_badge.txt", badge)
    f_note = write_txt(out_path.stem + "_note.txt", tech_note)

    prog_w = max(24, int(1448 * progress_ratio))
    fade_out = max(0.2, dur - 0.22)

    if wide:
        # Landscape presentation layout: clean top editorial header + wide phone below
        bg = (
            f"color=c={INK}:s={W}x{H}:r={FPS}:d={dur:.3f},"
            f"drawbox=x=76:y=36:w=1448:h=1:color={RULE}:t=fill,"
            f"drawbox=x=76:y=950:w=1448:h=4:color={RULE}:t=fill,"
            f"drawbox=x=76:y=950:w={prog_w}:h=4:color={LIME}:t=fill,"
            f"drawtext=fontfile={MONO}:textfile={f_tag}:fontsize=20:fontcolor={LIME}:x=76:y=52,"
            f"drawtext=fontfile={BLACK}:textfile={f_title}:fontsize=44:fontcolor={PAPER}:x=76:y=88,"
            f"drawtext=fontfile={SEMIBOLD}:textfile={f_sub}:fontsize=22:fontcolor={MUTED}:x=76:y=152:line_spacing=8,"
            f"drawbox=x=190:y=222:w=1220:h=686:color={RULE}:t=2"
        )
        fg = (
            f"[0:v]fps={FPS},trim=start={start:.3f}:end={end:.3f},"
            f"setpts=(PTS-STARTPTS)/{speed:.4f},fps={FPS},"
            f"crop=720:404:0:438,scale=1216:682:flags=lanczos,setsar=1[ui]"
        )
        overlay_xy = "192:224"
    else:
        # Portrait presentation layout: Swiss editorial left column + framed phone right
        bg = (
            f"color=c={INK}:s={W}x{H}:r={FPS}:d={dur:.3f},"
            # Top & bottom rules + live progress track
            f"drawbox=x=76:y=38:w=1448:h=1:color={RULE}:t=fill,"
            f"drawbox=x=76:y=950:w=1448:h=4:color={RULE}:t=fill,"
            f"drawbox=x=76:y=950:w={prog_w}:h=4:color={LIME}:t=fill,"
            # Left accent bar
            f"drawbox=x=76:y=218:w=56:h=6:color={LIME}:t=fill,"
            # Styled subtitle card with left neon-lime vertical stripe
            f"drawbox=x=76:y=438:w=828:h=214:color={CARD}:t=fill,"
            f"drawbox=x=76:y=438:w=5:h=214:color={LIME}:t=fill,"
            # Phone bezel frame around right viewport (486x864 at 972,66)
            f"drawbox=x=966:y=60:w=498:h=876:color={RULE}:t=2,"
            f"drawbox=x=970:y=64:w=490:h=868:color=0x0A0B09:t=2,"
            # Texts
            f"drawtext=fontfile={MONO}:textfile={f_tag}:fontsize=21:fontcolor={LIME}:x=76:y=56,"
            f"drawtext=fontfile={BLACK}:textfile={f_title}:fontsize=52:fontcolor={PAPER}:x=76:y=246:line_spacing=10,"
            f"drawtext=fontfile={SEMIBOLD}:textfile={f_sub}:fontsize=24:fontcolor={PAPER}:x=104:y=468:line_spacing=13,"
            f"drawtext=fontfile={MONO}:textfile={f_badge}:fontsize=19:fontcolor={LIME}:x=76:y=690,"
            f"drawtext=fontfile={REGULAR}:textfile={f_note}:fontsize=21:fontcolor={MUTED}:x=76:y=726:line_spacing=10"
        )
        fg = (
            f"[0:v]fps={FPS},trim=start={start:.3f}:end={end:.3f},"
            f"setpts=(PTS-STARTPTS)/{speed:.4f},fps={FPS},"
            f"scale=486:864:flags=lanczos,setsar=1[ui]"
        )
        overlay_xy = "972:66"

    filter_complex = (
        f"{bg}[bg];{fg};"
        f"[bg][ui]overlay={overlay_xy}:shortest=1,"
        f"fade=t=in:st=0:d=0.20,fade=t=out:st={fade_out:.3f}:d=0.20[out]"
    )

    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-i", str(src_video),
            "-filter_complex", filter_complex,
            "-map", "[out]",
            "-c:v", "libx264", "-preset", "medium", "-crf", "21",
            "-pix_fmt", "yuv420p", "-r", str(FPS),
            str(out_path),
        ],
        cwd=ROOT,
        check=True,
    )


def main():
    cues = json.loads(CUES_FILE.read_text())
    p1 = cues["part1"]
    p2 = cues["part2"]
    d1 = probe_duration(PART1)
    d2 = probe_duration(PART2)

    def c1(key: str) -> float:
        return min(float(p1[key]), d1)

    def c2(key: str) -> float:
        return min(float(p2[key]), d2)

    # Timeline segments: ("card", ...) or ("clip", ...)
    # Keeps 3D scenes at lush 1.0x real-time and dynamically paces 2D scenes if needed.
    landscape_in = min(c1("LANDSCAPE") + 0.15, c1("HEATMAP") - 5.0)
    landscape_out = min(landscape_in + 4.4, c1("HEATMAP") - 1.2)

    raw_plan = [
        ("card", 4.2, "ENCORE  ·  DEMO ỨNG DỤNG DI ĐỘNG", "ĐÊM NGOÀI\nTẦN SỐ",
         "Sơ đồ concert 200 vị trí & Khán đài 3D tương tác thực tế",
         "FLUTTER 3.50  ·  1 CUSTOMPAINTER  ·  3D PHỐI CẢNH THỰC  ·  ANDROID", True),

        ("card", 2.5, "PHẦN 01 / 05", "SƠ ĐỒ 2D &\nTƯƠNG TÁC CỐT LÕI",
         "200 vị trí trên một bề mặt Canvas duy nhất · Pan · Pinch · Hit-test",
         "STANDING (40)  ·  VIP (60)  ·  STANDARD (100)", False),

        ("clip", PART1, 0.0, c1("PINCH"), 1.0, False,
         "PHẦN 01  ·  SƠ ĐỒ & CHÚ THÍCH", "200 VỊ TRÍ\nTRÊN 1 CANVAS",
         "Toàn bộ sân khấu, lối đi, quầy FOH và 200 ghế\nvẽ trên một CustomPainter duy nhất.\nBảng chú thích hiển thị 4 trạng thái & số chỗ trống.",
         "[OK] TIÊU CHÍ CANVAS & BẢNG CHÚ THÍCH",
         "Phân biệt bằng cả màu sắc lẫn ký hiệu (chấm đặt, X khóa, dấu chọn).", False),

        ("clip", PART1, c1("PINCH"), c1("PAN"), 1.0, False,
         "PHẦN 01  ·  THU PHÓNG HAI NGÓN", "PINCH-TO-ZOOM\nQUANH TÂM ĐIỂM",
         "Hai vòng sáng xanh chanh mô phỏng hai ngón tay.\nSơ đồ phóng mượt quanh điểm chạm trung tâm\nvới giới hạn tỷ lệ 1.0× đến 6.0×.",
         "[OK] TIÊU CHÍ TỌA ĐỘ & ZOOM",
         "Công thức: newOffset = focalPoint − worldAnchor × newScale.", False),

        ("clip", PART1, c1("PAN"), c1("HIT"), 1.0, False,
         "PHẦN 01  ·  DI CHUYỂN & MINIMAP", "KÉO GIỚI HẠN BIÊN\n& BẢN ĐỒ THU NHỎ",
         "Kéo một ngón di chuyển sơ đồ mượt mà,\nluôn giữ bản đồ trong khung nhìn hợp lệ.\nMinimap tự hiện ở góc phải khi zoom sâu.",
         "[OK] PAN GIỚI HẠN BIÊN + MINIMAP",
         "Kéo ngược biên phản hồi ngay lập tức, không trễ khung hình.", False),

        ("clip", PART1, c1("HIT"), c1("FILTER_SHEET"), 1.05, False,
         "PHẦN 01  ·  CHẠM CHỌN CHÍNH XÁC", "HIT-TESTING\nSAU PAN & ZOOM",
         "Chạm sát mép ghế (+1.5 world unit) vẫn bắt đúng.\nChọn và bỏ chọn trả về nguyên trạng thái gốc;\nchạm ghế Đã đặt / Tạm khóa có hiệu ứng lắc cảnh báo.",
         "[OK] SPATIAL GRID 64×64 · KIỂM THỬ 200×15",
         "Dung sai thích ứng pixel màn hình (≤ 4.2 unit), không lấn ghế cạnh.", False),

        ("card", 2.5, "PHẦN 02 / 05", "BỘ LỌC, CUỐNG VÉ\n& XOAY MÀN HÌNH",
         "Đồng bộ hai chiều · Hoàn tác inline · Reset View · Bố cục Dọc - Ngang",
         "KHÔNG GIÃN CHỮ KHI CUỘN  ·  GIỮ NGUYÊN TRẠNG THÁI", False),

        ("clip", PART1, c1("FILTER_SHEET"), c1("RESET"), 1.12, False,
         "PHẦN 02  ·  LỌC & BOTTOM SHEET", "ĐỒNG BỘ 2 CHIỀU\n& HOÀN TÁC INLINE",
         "Lọc khu vực làm mờ ghế ngoài điều kiện.\nKéo mở cuống vé: định vị ghế kèm vòng sóng kép,\nxóa ghế có ngay dải Hoàn tác, xử lý rõ lọc 0 kết quả.",
         "[OK] EXPANDABLE SHEET & ĐỒNG BỘ HAI CHIỀU",
         "Header ghim kèm đồng hồ giữ chỗ 05:00; Hoàn tác không che nút.", False),

        ("clip", PART1, c1("RESET"), c1("ROTATE"), 1.0, False,
         "PHẦN 02  ·  ĐẶT LẠI GÓC NHÌN", "RESET VIEW\nCHUYỂN ĐỘNG MƯỢT",
         "Nút tâm ngắm đưa sơ đồ về tỷ lệ 1.0× trong 360 ms.\nChỉ đặt lại góc nhìn — giữ nguyên hoàn toàn\nbộ lọc đang bật và danh sách ghế đã chọn.",
         "[OK] RESET VIEW AN TOÀN TRẠNG THÁI",
         "Tự động hủy animation nếu người dùng chạm can thiệp giữa chừng.", False),

        ("clip", PART1, c1("ROTATE"), landscape_in, 1.15, False,
         "PHẦN 02  ·  THÍCH ỨNG XOAY MÀN HÌNH", "CHUYỂN SANG\nCHẾ ĐỘ NGANG",
         "Xoay thiết bị khi đang phóng to, bật lọc và có lựa chọn.\nToàn bộ trạng thái và tâm nhìn đều được giữ nguyên.",
         "[OK] BẢO TOÀN STATE KHI XOAY",
         "MapController đặt trên vòng đời Scaffold nên không bị tái tạo.", False),

        ("clip", PART1, landscape_in, landscape_out, 1.0, True,
         "PHẦN 02  ·  CHẾ ĐỘ MÀN HÌNH NGANG (LANDSCAPE)", "BỐ CỤC HAI CỘT · PANEL DANH SÁCH BÊN PHẢI",
         "Sơ đồ tương tác bên trái, danh sách ghế đã chọn bên phải — giữ nguyên lựa chọn, bộ lọc và mức zoom.",
         "[OK] RESPONSIVE DỌC & NGANG", "", False),

        ("clip", PART1, landscape_out, c1("HEATMAP"), 1.25, False,
         "PHẦN 02  ·  TRỞ VỀ CHẾ ĐỘ DỌC", "KHÔI PHỤC BỐ CỤC\nKHÔNG MẤT DỮ LIỆU",
         "Xoay lại màn dọc: danh sách mượt mà trở về cuống vé.\nXóa bộ lọc để sẵn sàng trải nghiệm tính năng nâng cao.",
         "[OK] ỔN ĐỊNH QUA MỌI HƯỚNG MÀN HÌNH",
         "Tỷ lệ zoom tương đối (scale / minScale) bảo toàn chính xác.", False),

        ("card", 2.5, "PHẦN 03 / 05  ·  TÍNH NĂNG MỚI", "BẢN ĐỒ TẦM NHÌN\n& GỢI Ý THÔNG MINH",
         "Phân tích hình học 3D · Heatmap tầm nhìn · Tìm nhóm ghế liền kề 1 chạm",
         "THUẬT TOÁN CHỌN CỤM GHẾ KHÔNG CẮT NGANG LỐI ĐI", False),

        ("clip", PART1, c1("HEATMAP"), c1("SMART_FINDER"), 1.0, False,
         "PHẦN 03  ·  PHÂN TÍCH GÓC NHÌN", "BẢN ĐỒ TẦM NHÌN\n(HEATMAP)",
         "Bật nút Tầm nhìn để trực quan hóa độ đẹp từng ghế\ntheo khoảng cách, cao độ và góc lệch tới sân khấu:\nXanh lá (90+ vàng) · Vàng (cân bằng) · Cam (góc rộng).",
         "[+] PHÂN TÍCH TỪ HÌNH HỌC 3D THỰC",
         "Chấm điểm tự động toàn bộ 200 vị trí ngay khi khởi tạo.", False),

        ("clip", PART1, c1("SMART_FINDER"), c1("END"), 1.0, False,
         "PHẦN 03  ·  CHỌN NHÓM 1 CHẠM", "GỢI Ý CHỖ NGỒI\nLIỀN KỀ ĐẸP NHẤT",
         "Chọn số người (1–6 ghế), khu vực và tiêu chí ưu tiên.\nHệ thống tự tìm cụm ghế cùng hàng không qua lối đi\n(VP-A03 đến VP-A05 · 95/100) và phóng thẳng tới vị trí.",
         "[+] CHỌN NHANH NHÓM BẠN BÈ",
         "Tự động bật đồng hồ giữ chỗ 05:00 và Minimap định vị.", False),

        # ==================== HERO ACT: 3D CONCERT ARENA ====================
        ("card", 3.0, "PHẦN 04 / 05  ·  ĐIỂM NHẤN ĐỘC ĐÁO", "TRẢI NGHIỆM\nKHÁN ĐÀI 3D THỰC TẾ",
         "Đứng trong sân vận động thật trước khi đặt vé:\nGóc nhìn từ từng ghế · Toàn cảnh 360° · Bay tham quan · So sánh 2 ghế",
         "CAMERA PHỐI CẢNH 3D  ·  CẮT MẶT PHẲNG GẦN  ·  RAYCAST CHẠM GHẾ TRỰC TIẾP", False),

        ("clip", PART2, c2("3D_POV"), c2("3D_ATMO"), 1.0, False,
         "PHẦN 04  ·  GÓC NHÌN 3D TỪ GHẾ VIP", "NGỒI TẠI VP-A04\nXOAY ĐẦU NHÌN QUANH",
         "Camera đặt đúng cao độ mắt (+2.6 m) tại VP-A04.\nKéo ngón tay nhìn quanh có quán tính: thấy sàn catwalk,\nmàn LED sóng âm, 2 màn IMAG phát LIVE & radar FOV.",
         "[+] PHỐI CẢNH 3D TÍNH TỪ TỌA ĐỘ GHẾ THẬT",
         "Radar góc trên-phải quay hình nón góc nhìn theo thời gian thực.", True),

        ("clip", PART2, c2("3D_ATMO"), c2("3D_ZONES"), 1.0, False,
         "PHẦN 04  ·  3 BẦU KHÔNG KHÍ SÂN KHẤU", "MỞ MÀN · ĐANG DIỄN\n& CAO TRÀO ENCORE",
         "Chuyển tức thì 3 khoảnh khắc ánh sáng:\nMở màn (rõ kiến trúc & lối thoát hiểm), Đang diễn\n(8 đèn quét volumetric) và Cao trào (pháo sáng + lightstick).",
         "[+] PHÁO SÁNG · HOA GIẤY 3D · BIỂN LIGHTSTICK",
         "Khán giả viền sáng rim-light phản ánh đúng các ghế đã được đặt.", True),

        ("clip", PART2, c2("3D_ZONES"), c2("3D_ORBIT"), 1.0, False,
         "PHẦN 04  ·  NHẢY TẦNG & ĐI BỘ 4 HƯỚNG", "SO SÁNH TRỰC QUAN\n3 TẦNG KHÁN ĐÀI",
         "Nhảy 1 chạm từ sàn Standing (9.9 m nhìn lên ca sĩ)\nlên khán đài Standard (+6.3 m nhìn xuống 3 ghế VIP sáng).\nDùng 4 phím mũi tên bước qua từng ghế & hàng trong 3D.",
         "[+] STANDING · VIP · STANDARD KHÁC BIỆT RÕ RỆT",
         "Ghế VIP & Standard dựng khối 3D có tay vịn và lưng ghế nổi.", True),

        ("clip", PART2, c2("3D_ORBIT"), c2("3D_TOUR"), 1.0, False,
         "PHẦN 04  ·  TOÀN CẢNH 3D & CHẠM BAY TỚI", "XOAY 360° & CHẠM\nTHẲNG GHẾ TRONG 3D",
         "Xoay toàn cảnh 360° thấy trọn 200 ghế bậc thang,\ngiàn truss đan chéo, loa line-array & 3 cột sáng ghế chọn.\nChạm thẳng vào ghế trong 3D: camera bay vòng cung ngồi vào!",
         "[+] RAYCAST CHẠM GHẾ 3D + KHUNG KHÓA MỤC TIÊU",
         "Không cần rời không gian 3D để chọn và kiểm tra vị trí khác.", True),

        ("clip", PART2, c2("3D_TOUR"), c2("3D_COMPARE"), 1.0, False,
         "PHẦN 04  ·  BAY THAM QUAN TỰ ĐỘNG", "DRONE BAY QUANH\nSÂN VẬN ĐỘNG 3D",
         "Chế độ Bay tham quan đưa camera lượn mượt theo đường\ncong Catmull-Rom từ sàn Standing, vòng qua màn IMAG\nlên đỉnh khán đài Standard — chạm lúc nào để tự lái.",
         "[+] QUỸ ĐẠO CAMERA ĐIỆN ẢNH",
         "Trải nghiệm không gian đêm diễn sống động ở 60 fps mượt mà.", True),

        ("clip", PART2, c2("3D_COMPARE"), c2("SEARCH_REVIEW"), 1.0, False,
         "PHẦN 04  ·  ĐỐI CHIẾU SONG SONG", "SO SÁNH 2 GHẾ 3D\nXOAY ĐỒNG BỘ",
         "Chia đôi màn hình so sánh trực tiếp VP-A04 (95đ · 13°)\nvà VP-A03 (91đ · 19°) kèm huy hiệu ĐẸP HƠN.\nKéo ngón tay để xoay đồng bộ cả hai góc nhìn cùng lúc!",
         "[+] RA QUYẾT ĐỊNH CHỌN GHẾ TỰ TIN",
         "Hiển thị chính xác độ lệch góc, khoảng cách và cao độ từng ghế.", True),

        # ==================== ACT V: TICKET & STABILITY ====================
        ("card", 2.5, "PHẦN 05 / 05", "TÌM MÃ, IN VÉ QR\n& ĐỘ MƯỢT BỀN VỮNG",
         "Tìm mã ghế · Trượt in vé ánh kim · Mã QR Canvas · Không giãn chữ · Lưu bền",
         "SHARED PREFERENCES SNAPSHOT  ·  ZERO-STRETCH SCROLL", False),

        ("clip", PART2, c2("SEARCH_REVIEW"), c2("TICKET_QR"), 1.05, False,
         "PHẦN 05  ·  TÌM MÃ & KIỂM TRA VÉ", "TỪ MÃ VỊ TRÍ ĐẾN\nXÁC NHẬN ĐẶT VÉ",
         "Tìm nhanh theo mã (VP-A04) kèm điểm tầm nhìn.\nMàn Kiểm tra lựa chọn liệt kê đầy đủ hạng vé, điểm nhìn,\nđồng hồ giữ chỗ 5 phút và tổng tiền rõ ràng.",
         "[OK] TÌM KIẾM NHANH & LUỒNG ĐẶT VÉ HOÀN CHỈNH",
         "Xử lý an toàn lỗi lưu, chặn bấm xác nhận trùng.", False),

        ("clip", PART2, c2("TICKET_QR"), c2("PERSISTENCE"), 1.0, False,
         "PHẦN 05  ·  NGHI THỨC IN VÉ & QR", "TRƯỢT IN ÁNH KIM\n& THẺ VÉ NGHIÊNG 3D",
         "Xác nhận tạo hiệu ứng vé trượt ra từ khe máy in\nkèm vệt ánh kim xanh chanh và mã QR vẽ bằng Canvas.\nVuốt ngang nghiêng thẻ 3D; kéo dọc mạnh chữ KHÔNG giãn!",
         "[+] KHÔNG GIÃN CHỮ OVERSCROLL + MÃ QR CANVAS",
         "Hỗ trợ xem lại 3D từ vé và Hủy vé để trả chỗ về trống.", True),

        ("clip", PART2, c2("PERSISTENCE"), c2("END"), 1.0, False,
         "PHẦN 05  ·  LƯU TRỮ BỀN VỮNG", "KHÔI PHỤC VÉ MẪU\nSAU KHỞI ĐỘNG LẠI",
         "Khởi động lại ứng dụng: các vị trí đã đặt tự động khóa\ntrên sơ đồ và toàn bộ vé mẫu kèm mã QR vẫn nguyên vẹn\ntrong Ví của tôi cùng bộ đếm ngược ngày diễn.",
         "[OK] 38/38 TEST ĐẠT · 0 CRASH QUA 1.500 MONKEY",
         "Sẵn sàng biên dịch, cài APK release và trải nghiệm mượt mà.", False),

        ("card", 3.6, "ENCORE  ·  ĐÊM NGOÀI TẦN SỐ", "CẢM ƠN THẦY CÔ\nVÀ CÁC BẠN",
         "Ứng dụng Sơ đồ Concert Tương tác 2D & Khán đài 3D bằng Flutter",
         "200 VỊ TRÍ · 1 CANVAS · 3D PHỐI CẢNH THỰC · MÃ NGUỒN & KIỂM THỬ ĐẦY ĐỦ", True),
    ]

    # Check total duration budget and gently adjust only non-3D clip speeds if > MAX_TOTAL_SEC.
    def total_dur(plan):
        t = 0.0
        for item in plan:
            if item[0] == "card":
                t += item[1]
            else:
                t += max(0.5, (item[3] - item[2]) / item[4])
        return t

    raw_total = total_dur(raw_plan)
    print(f"Initial planned duration: {raw_total:.2f}s ({int(raw_total)//60}:{int(raw_total)%60:02d})", flush=True)
    if raw_total > MAX_TOTAL_SEC:
        non3d_dur = sum(
            max(0.5, (it[3] - it[2]) / it[4])
            for it in raw_plan if it[0] == "clip" and not it[11]
        )
        fixed_dur = raw_total - non3d_dur
        target_non3d = max(40.0, MAX_TOTAL_SEC - fixed_dur)
        factor = non3d_dur / target_non3d
        adjusted = []
        for it in raw_plan:
            if it[0] == "clip" and not it[11]:
                it = (*it[:4], it[4] * factor, *it[5:])
            adjusted.append(it)
        raw_plan = adjusted
        new_total = total_dur(raw_plan)
        print(f"Adjusted non-3D speed x{factor:.2f} -> final duration: {new_total:.2f}s ({int(new_total)//60}:{int(new_total)%60:02d})", flush=True)

    # Render each segment cleanly as an intermediate H.264 clip, then concat seamlessly!
    clips_dir = TEMP / "clips"
    clips_dir.mkdir(exist_ok=True)
    clip_paths = []
    timeline_rows = []
    elapsed = 0.0
    total_clips = sum(1 for it in raw_plan if it[0] == "clip")
    clip_idx = 0

    for idx, item in enumerate(raw_plan):
        out_clip = clips_dir / f"seg_{idx:02d}.mp4"
        if item[0] == "card":
            _, dur, tag, title, sub, foot, is_hero = item
            render_title_card(out_clip, dur, tag, title, sub, foot, is_hero=is_hero)
            timeline_rows.append((elapsed, f"[Chuyển cảnh] {title.replace(chr(10), ' ')}"))
            elapsed += dur
        else:
            clip_idx += 1
            _, src, st, en, spd, wide, tag, title, sub, badge, note, _ = item
            render_scene_clip(
                out_clip, src, st, en, spd, wide, tag, title, sub, badge, note,
                progress_ratio=clip_idx / total_clips,
            )
            dur = probe_duration(out_clip)
            timeline_rows.append((elapsed, title.replace("\n", " ")))
            elapsed += dur
        clip_paths.append(out_clip)
        print(f"  Rendered {out_clip.name} ({idx + 1}/{len(raw_plan)}) @ {int(elapsed)//60:02d}:{int(elapsed)%60:02d}", flush=True)

    concat_list = TEMP / "concat.txt"
    concat_list.write_text(
        "\n".join(f"file '{p.resolve()}'" for p in clip_paths) + "\n",
        encoding="utf-8",
    )

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    final_tmp = TEMP / "encore-demo-final.mp4"
    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-f", "concat", "-safe", "0", "-i", str(concat_list),
            "-c:v", "libx264", "-preset", "medium", "-crf", "22",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart",
            str(final_tmp),
        ],
        cwd=ROOT,
        check=True,
    )
    final_tmp.replace(OUTPUT)

    final_dur = probe_duration(OUTPUT)
    size_mb = OUTPUT.stat().st_size / (1024 * 1024)
    print(f"\nDONE! Output: {OUTPUT} | Duration: {final_dur:.2f}s ({int(final_dur)//60}:{int(final_dur)%60:02d}) | Size: {size_mb:.2f} MB")

    # Save exact timeline for docs/DEMO_SCRIPT.md
    lines = [
        f"{int(t)//60:02d}:{int(t)%60:02d}  {label}"
        for t, label in timeline_rows
    ]
    (TEMP / "timeline.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\nTIMELINE:\n" + "\n".join(lines))


if __name__ == "__main__":
    main()
