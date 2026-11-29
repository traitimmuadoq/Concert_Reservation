#!/usr/bin/env python3
"""Edit the Encore product walkthrough video (4–5 min) with:
- Studio Vietnamese neural voiceover synchronized beat-by-beat
- Live sentence-synced Vietnamese subtitles inside Swiss editorial cards
- Full-screen chapter title cards with continuous presenter narration
- Clean Portrait & Landscape framing and broadcast audio normalization.
"""

import json
from pathlib import Path
import subprocess
import sys
import textwrap

ROOT = Path(__file__).resolve().parents[1]
TEMP = ROOT / "tmp" / "showcase"
PART1 = TEMP / "part1.mp4"
PART2 = TEMP / "part2.mp4"
CUES_FILE = TEMP / "cues.json"
VOICE_MANIFEST = TEMP / "voice" / "voice_manifest.json"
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
MAX_TOTAL_SEC = 292.0  # Stay safely under the 5:00 (300s) ceiling.

FORBIDDEN_GLYPHS = ("★", "●", "→", "←", "↔", "✓", "✔", "✦", "✨")


def sanitize_text(text: str) -> str:
    for g in FORBIDDEN_GLYPHS:
        if g in text:
            raise ValueError(f"Unsupported glyph {g!r} in text: {text!r}")
    return text


def wrap_caption(text: str, width: int) -> str:
    lines = textwrap.wrap(text.strip(), width=width, break_long_words=False, break_on_hyphens=False)
    return "\n".join(lines[:3])


def write_txt(name: str, text: str) -> str:
    sanitize_text(text)
    p = TEMP / "txt" / name
    p.parent.mkdir(parents=True, exist_ok=True)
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


def build_audio_filter(voice_delay_s: float, total_dur_s: float) -> str:
    delay_ms = int(round(voice_delay_s * 1000))
    fade_out_st = max(0.0, total_dur_s - 0.08)
    return (
        f"aformat=sample_rates=48000:channel_layouts=stereo,"
        f"adelay={delay_ms}|{delay_ms},"
        f"apad=whole_dur={total_dur_s:.3f},"
        f"atrim=0:{total_dur_s:.3f},"
        f"afade=t=in:st=0:d=0.05,"
        f"afade=t=out:st={fade_out_st:.3f}:d=0.06"
    )


def build_live_caption_filters(
    stem: str,
    cues: list[dict],
    voice_delay_s: float,
    total_dur_s: float,
    x: int,
    y: int,
    font_size: int,
    line_spacing: int,
    wrap_width: int,
) -> list[str]:
    """Build timed ffmpeg drawtext filters so each spoken sentence appears live in sync."""
    filters = []
    n = len(cues)
    for i, cue in enumerate(cues):
        wrapped = wrap_caption(cue["subtitle"], width=wrap_width)
        txt_file = write_txt(f"{stem}_cap_{i}.txt", wrapped)
        # First caption shows immediately from 0.0s so the subtitle box is never blank.
        st = 0.0 if i == 0 else max(0.0, voice_delay_s + float(cue["start"]) - 0.06)
        if i < n - 1:
            en = max(st + 0.25, voice_delay_s + float(cues[i + 1]["start"]) - 0.06)
        else:
            en = total_dur_s + 0.1
        filters.append(
            f"drawtext=fontfile={SEMIBOLD}:textfile={txt_file}:fontsize={font_size}:"
            f"fontcolor={PAPER}:x={x}:y={y}:line_spacing={line_spacing}:"
            f"enable='between(t,{st:.3f},{en:.3f})'"
        )
    return filters


def render_title_card(
    out_path: Path,
    duration: float,
    voice_wav: Path,
    voice_delay_s: float,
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
    fade_out = max(0.2, duration - 0.36)

    vf = (
        f"color=c={INK}:s={W}x{H}:r={FPS}:d={duration:.3f},"
        f"drawbox=x=96:y=62:w=1408:h=1:color={RULE}:t=fill,"
        f"drawbox=x=96:y=920:w=1408:h=1:color={RULE}:t=fill,"
        f"drawbox=x=96:y={title_y - 10}:w=10:h=215:color={LIME}:t=fill,"
        f"drawbox=x=1444:y=86:w=60:h=3:color={LIME}:t=fill,"
        f"drawbox=x=1501:y=86:w=3:h=60:color={LIME}:t=fill,"
        f"drawtext=fontfile={MONO}:textfile={f_tag}:fontsize=23:fontcolor={LIME}:x=96:y=92,"
        f"drawtext=fontfile={BLACK}:textfile={f_title}:fontsize={title_size}:fontcolor={PAPER}:x=136:y={title_y}:line_spacing=14,"
        f"drawtext=fontfile={SEMIBOLD}:textfile={f_sub}:fontsize=27:fontcolor={MUTED}:x=136:y={sub_y}:line_spacing=12,"
        f"drawtext=fontfile={MONO}:textfile={f_foot}:fontsize=19:fontcolor={MUTED}:x=96:y=868,"
        f"fade=t=in:st=0:d=0.32,fade=t=out:st={fade_out:.3f}:d=0.32"
    )
    af = build_audio_filter(voice_delay_s, duration)
    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-f", "lavfi", "-i", vf,
            "-i", str(voice_wav),
            "-filter_complex", f"[1:a]{af}[aout]",
            "-map", "0:v", "-map", "[aout]",
            "-c:v", "libx264", "-preset", "medium", "-crf", "20",
            "-pix_fmt", "yuv420p", "-r", str(FPS),
            "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
            "-shortest",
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
    target_dur: float,
    wide: bool,
    act_tag: str,
    title: str,
    takeaway: str,
    step_label: str,
    voice_wav: Path,
    voice_cues: list[dict],
    voice_delay_s: float,
    progress_ratio: float,
):
    raw_dur = max(0.5, end - start)
    # Gently adjust video speed to match the presenter's narration naturally.
    # If the narration is much longer than the raw clip, cap slow-down at 0.62x
    # and hold the crisp final frame smoothly for the remaining fraction of a second.
    speed = raw_dur / target_dur
    tpad_s = 0.0
    if speed < 0.62:
        speed = 0.62
        scaled_dur = raw_dur / speed
        tpad_s = max(0.0, target_dur - scaled_dur)

    f_tag = write_txt(out_path.stem + "_tag.txt", act_tag)
    f_title = write_txt(out_path.stem + "_title.txt", title)
    f_take = write_txt(out_path.stem + "_take.txt", takeaway)
    f_step = write_txt(out_path.stem + "_step.txt", step_label)
    f_cap_hdr = write_txt(out_path.stem + "_caphdr.txt", "THUYẾT MINH")

    prog_w = max(24, int(1448 * progress_ratio))
    fade_out = max(0.2, target_dur - 0.22)

    if wide:
        cap_filters = build_live_caption_filters(
            out_path.stem, voice_cues, voice_delay_s, target_dur,
            x=260, y=840, font_size=22, line_spacing=10, wrap_width=76,
        )
        bg = (
            f"color=c={INK}:s={W}x{H}:r={FPS}:d={target_dur:.3f},"
            f"drawbox=x=76:y=34:w=1448:h=1:color={RULE}:t=fill,"
            f"drawbox=x=76:y=956:w=1448:h=4:color={RULE}:t=fill,"
            f"drawbox=x=76:y=956:w={prog_w}:h=4:color={LIME}:t=fill,"
            f"drawtext=fontfile={MONO}:textfile={f_tag}:fontsize=19:fontcolor={LIME}:x=76:y=48,"
            f"drawtext=fontfile={BLACK}:textfile={f_title}:fontsize=38:fontcolor={PAPER}:x=76:y=80,"
            # Framed landscape viewport (1136x638 at 232,148)
            f"drawbox=x=228:y=144:w=1144:h=646:color={RULE}:t=2,"
            # Sleek live subtitle bar directly under landscape screen
            f"drawbox=x=228:y=814:w=1144:h=114:color={CARD}:t=fill,"
            f"drawbox=x=228:y=814:w=5:h=114:color={LIME}:t=fill,"
            + ",".join(cap_filters)
        )
        tpad_filter = f",tpad=stop_mode=clone:stop_duration={tpad_s:.3f}" if tpad_s > 0.02 else ""
        fg = (
            f"[0:v]fps={FPS},trim=start={start:.3f}:end={end:.3f},"
            f"setpts=(PTS-STARTPTS)/{speed:.4f},fps={FPS}{tpad_filter},"
            f"crop=720:404:0:438,scale=1136:638:flags=lanczos,setsar=1,"
            f"trim=0:{target_dur:.3f}[ui]"
        )
        overlay_xy = "232:148"
    else:
        cap_filters = build_live_caption_filters(
            out_path.stem, voice_cues, voice_delay_s, target_dur,
            x=104, y=566, font_size=24, line_spacing=12, wrap_width=41,
        )
        bg = (
            f"color=c={INK}:s={W}x{H}:r={FPS}:d={target_dur:.3f},"
            # Top & bottom hairlines + live progress track
            f"drawbox=x=76:y=38:w=1448:h=1:color={RULE}:t=fill,"
            f"drawbox=x=76:y=950:w=1448:h=4:color={RULE}:t=fill,"
            f"drawbox=x=76:y=950:w={prog_w}:h=4:color={LIME}:t=fill,"
            # Lime accent bar above headline
            f"drawbox=x=76:y=194:w=56:h=6:color={LIME}:t=fill,"
            # Live synchronized subtitle card with lime stripe
            f"drawbox=x=76:y=512:w=828:h=228:color={CARD}:t=fill,"
            f"drawbox=x=76:y=512:w=5:h=228:color={LIME}:t=fill,"
            # Phone bezel frame around right viewport (486x864 at 972,66)
            f"drawbox=x=966:y=60:w=498:h=876:color={RULE}:t=2,"
            f"drawbox=x=970:y=64:w=490:h=868:color=0x0A0B09:t=2,"
            # Texts
            f"drawtext=fontfile={MONO}:textfile={f_tag}:fontsize=20:fontcolor={LIME}:x=76:y=56,"
            f"drawtext=fontfile={BLACK}:textfile={f_title}:fontsize=50:fontcolor={PAPER}:x=76:y=222:line_spacing=10,"
            f"drawtext=fontfile={REGULAR}:textfile={f_take}:fontsize=22:fontcolor={MUTED}:x=76:y=388:line_spacing=10,"
            f"drawtext=fontfile={MONO}:textfile={f_cap_hdr}:fontsize=15:fontcolor={LIME}:x=104:y=532,"
            f"drawtext=fontfile={MONO}:textfile={f_step}:fontsize=17:fontcolor={MUTED}:x=76:y=912,"
            + ",".join(cap_filters)
        )
        tpad_filter = f",tpad=stop_mode=clone:stop_duration={tpad_s:.3f}" if tpad_s > 0.02 else ""
        fg = (
            f"[0:v]fps={FPS},trim=start={start:.3f}:end={end:.3f},"
            f"setpts=(PTS-STARTPTS)/{speed:.4f},fps={FPS}{tpad_filter},"
            f"scale=486:864:flags=lanczos,setsar=1,"
            f"trim=0:{target_dur:.3f}[ui]"
        )
        overlay_xy = "972:66"

    af = build_audio_filter(voice_delay_s, target_dur)
    filter_complex = (
        f"{bg}[bg];{fg};"
        f"[bg][ui]overlay={overlay_xy}:shortest=1,"
        f"fade=t=in:st=0:d=0.18,fade=t=out:st={fade_out:.3f}:d=0.18[vout];"
        f"[1:a]{af}[aout]"
    )

    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-i", str(src_video),
            "-i", str(voice_wav),
            "-filter_complex", filter_complex,
            "-map", "[vout]", "-map", "[aout]",
            "-c:v", "libx264", "-preset", "medium", "-crf", "21",
            "-pix_fmt", "yuv420p", "-r", str(FPS),
            "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
            "-shortest",
            str(out_path),
        ],
        cwd=ROOT,
        check=True,
    )


def main():
    if not VOICE_MANIFEST.exists():
        print(f"Missing {VOICE_MANIFEST}. Run tool/generate_voiceover.py first!", file=sys.stderr)
        sys.exit(1)

    cues = json.loads(CUES_FILE.read_text(encoding="utf-8"))
    voice = json.loads(VOICE_MANIFEST.read_text(encoding="utf-8"))
    p1 = cues["part1"]
    p2 = cues["part2"]
    d1 = probe_duration(PART1)
    d2 = probe_duration(PART2)

    def c1(key: str) -> float:
        return min(float(p1[key]), d1)

    def c2(key: str) -> float:
        return min(float(p2[key]), d2)

    landscape_in = min(c1("LANDSCAPE") + 0.15, c1("HEATMAP") - 5.0)
    landscape_out = min(landscape_in + 4.4, c1("HEATMAP") - 1.2)
    # Trim cleanly right after the 3D ticket tilt shimmer (excluding the QA vertical pull).
    ticket_clean_end = min(168.0, c2("PERSISTENCE"))

    # Product walkthrough plan (pure user-centric storytelling, zero QA/dev jargon).
    plan = [
        # --- INTRO ---
        {
            "kind": "card", "id": "00_intro", "min_dur": 4.2, "is_hero": True,
            "tag": "ENCORE  ·  GIỚI THIỆU ỨNG DỤNG",
            "title": "ĐÊM NGOÀI\nTẦN SỐ",
            "sub": "Trải nghiệm chọn chỗ và khám phá không gian sân khấu 3D",
            "foot": "SƠ ĐỒ 200 VỊ TRÍ  ·  KHÁN ĐÀI 3D TRỰC QUAN  ·  VÉ ĐIỆN TỬ QR",
        },
        # --- ACT 01 ---
        {
            "kind": "card", "id": "01_act1_card", "min_dur": 2.8, "is_hero": False,
            "tag": "PHẦN 01 / 05",
            "title": "KHÁM PHÁ SƠ ĐỒ\n& CHỌN CHỖ NGỒI",
            "sub": "Sơ đồ 200 vị trí · Thu phóng hai ngón · Di chuyển · Phản hồi tức thì",
            "foot": "STANDING (40)  ·  VIP (60)  ·  STANDARD (100)",
        },
        {
            "kind": "clip", "id": "02_overview_legend", "src": PART1,
            "start": 0.0, "end": c1("PINCH"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 01  ·  TỔNG QUAN SƠ ĐỒ",
            "title": "TOÀN CẢNH\n200 VỊ TRÍ",
            "takeaway": "Quan sát rõ sân khấu, lối đi, 3 khu vực vé\nvà số chỗ còn trống ngay trên màn hình chính.",
            "step": "CHƯƠNG 01 / 05  ·  SƠ ĐỒ & CHÚ THÍCH",
        },
        {
            "kind": "clip", "id": "03_pinch_zoom", "src": PART1,
            "start": c1("PINCH"), "end": c1("PAN"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 01  ·  THU PHÓNG HAI NGÓN",
            "title": "PHÓNG TO MƯỢT MÀ\nTHEO ĐIỂM CHẠM",
            "takeaway": "Thu phóng tự nhiên quanh điểm chạm hai ngón\nđể quan sát rõ từng hàng ghế và mã vị trí.",
            "step": "CHƯƠNG 01 / 05  ·  PINCH-TO-ZOOM",
        },
        {
            "kind": "clip", "id": "04_pan_minimap", "src": PART1,
            "start": c1("PAN"), "end": c1("HIT"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 01  ·  DI CHUYỂN & ĐỊNH VỊ",
            "title": "LƯỚT QUANH KHÁN ĐÀI\nVỚI BẢN ĐỒ THU NHỎ",
            "takeaway": "Di chuyển linh hoạt mọi góc sân vận động;\nbản đồ thu nhỏ tự động hỗ trợ định vị khi phóng sâu.",
            "step": "CHƯƠNG 01 / 05  ·  DI CHUYỂN & MINIMAP",
        },
        {
            "kind": "clip", "id": "05_select_feedback", "src": PART1,
            "start": c1("HIT"), "end": c1("FILTER_SHEET"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 01  ·  CHỌN CHỖ TRỰC TIẾP",
            "title": "CHẠM CHỌN GHẾ\nPHẢN HỒI TỨC THÌ",
            "takeaway": "Chạm chọn và bỏ chọn mượt mà ngay sau khi phóng to;\nphản hồi rõ ràng khi chạm ghế đã đặt hay tạm khóa.",
            "step": "CHƯƠNG 01 / 05  ·  CHỌN & BỎ CHỌN",
        },
        # --- ACT 02 ---
        {
            "kind": "card", "id": "06_act2_card", "min_dur": 2.8, "is_hero": False,
            "tag": "PHẦN 02 / 05",
            "title": "BỘ LỌC, CUỐNG VÉ\n& XOAY MÀN HÌNH",
            "sub": "Lọc hạng vé · Danh sách đồng bộ · Hoàn tác 1 chạm · Giao diện Ngang",
            "foot": "GIỮ NGUYÊN LỰA CHỌN VÀ GÓC NHÌN TRONG MỌI THAO TÁC",
        },
        {
            "kind": "clip", "id": "07_filter_sheet", "src": PART1,
            "start": c1("FILTER_SHEET"), "end": c1("RESET"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 02  ·  LỌC & CUỐNG VÉ ĐỒNG BỘ",
            "title": "LỌC KHU VỰC &\nQUẢN LÝ LỰA CHỌN",
            "takeaway": "Lọc nhanh theo hạng vé, mở cuống vé xem tổng tiền,\nđịnh vị tức thì trên sơ đồ và hoàn tác chỉ bằng 1 chạm.",
            "step": "CHƯƠNG 02 / 05  ·  BỘ LỌC & BOTTOM SHEET",
        },
        {
            "kind": "clip", "id": "08_reset_view", "src": PART1,
            "start": c1("RESET"), "end": c1("ROTATE"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 02  ·  ĐẶT LẠI GÓC NHÌN",
            "title": "MỘT CHẠM VỀ\nGÓC NHÌN TOÀN CẢNH",
            "takeaway": "Thu gọn sơ đồ về toàn cảnh êm ái mà không làm\nmất bộ lọc hay danh sách ghế bạn đang giữ.",
            "step": "CHƯƠNG 02 / 05  ·  RESET VIEW",
        },
        {
            "kind": "clip", "id": "09_rotate_to_land", "src": PART1,
            "start": c1("ROTATE"), "end": landscape_in, "wide": False, "keep_realtime": False,
            "tag": "PHẦN 02  ·  THÍCH ỨNG XOAY MÀN HÌNH",
            "title": "LINH HOẠT XOAY\nMÀN HÌNH NGANG",
            "takeaway": "Tự động tối ưu không gian hiển thị khi người dùng\nxoay ngang điện thoại trong lúc đang chọn chỗ.",
            "step": "CHƯƠNG 02 / 05  ·  XOAY MÀN HÌNH",
        },
        {
            "kind": "clip", "id": "10_landscape", "src": PART1,
            "start": landscape_in, "end": landscape_out, "wide": True, "keep_realtime": False,
            "tag": "PHẦN 02  ·  CHẾ ĐỘ MÀN HÌNH NGANG",
            "title": "BỐ CỤC HAI CỘT TIỆN LỢI TRÊN MÀN HÌNH NGANG",
            "takeaway": "",
            "step": "CHƯƠNG 02 / 05  ·  CHẾ ĐỘ NGANG",
        },
        {
            "kind": "clip", "id": "11_back_portrait", "src": PART1,
            "start": landscape_out, "end": c1("HEATMAP"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 02  ·  TRỞ VỀ MÀN DỌC",
            "title": "CHUYỂN LẠI MÀN DỌC\nLIỀN MẠCH DỮ LIỆU",
            "takeaway": "Mọi ghế đang chọn, bộ lọc và vị trí trên sơ đồ\nđều được bảo toàn xuyên suốt quá trình xoay.",
            "step": "CHƯƠNG 02 / 05  ·  BẢO TOÀN TRẠNG THÁI",
        },
        # --- ACT 03 ---
        {
            "kind": "card", "id": "12_act3_card", "min_dur": 2.8, "is_hero": False,
            "tag": "PHẦN 03 / 05  ·  TRỢ LÝ CHỌN CHỖ",
            "title": "BẢN ĐỒ TẦM NHÌN\n& GỢI Ý NHÓM GHẾ",
            "sub": "Đánh giá góc nhìn trực quan · Tìm cụm ghế liền kề đẹp nhất trong 1 chạm",
            "foot": "CHỌN CHỖ THÔNG MINH CHO CÁ NHÂN VÀ NHÓM BẠN",
        },
        {
            "kind": "clip", "id": "13_heatmap", "src": PART1,
            "start": c1("HEATMAP"), "end": c1("SMART_FINDER"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 03  ·  PHÂN TÍCH TẦM NHÌN",
            "title": "BẢN ĐỒ TẦM NHÌN\nTRỰC QUAN THEO MÀU",
            "takeaway": "Nhận diện tức thì những hàng ghế có góc nhìn đẹp nhất\nhướng về sân khấu qua thang màu xanh, vàng, cam.",
            "step": "CHƯƠNG 03 / 05  ·  BẢN ĐỒ TẦM NHÌN",
        },
        {
            "kind": "clip", "id": "14_smart_finder", "src": PART1,
            "start": c1("SMART_FINDER"), "end": c1("END"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 03  ·  GỢI Ý NHÓM BẠN",
            "title": "GỢI Ý CỤM GHẾ\nLIỀN KỀ ĐẸP NHẤT",
            "takeaway": "Chỉ cần chọn số người đi cùng — ứng dụng tự tìm\nnhóm ghế ngồi cạnh nhau đẹp nhất và đưa bạn tới nơi.",
            "step": "CHƯƠNG 03 / 05  ·  GỢI Ý THÔNG MINH",
        },
        # --- ACT 04 (3D HERO SHOWCASE) ---
        {
            "kind": "card", "id": "15_act4_card", "min_dur": 3.5, "is_hero": True,
            "tag": "PHẦN 04 / 05  ·  ĐIỂM NHẤN ĐẶC BIỆT",
            "title": "TRẢI NGHIỆM\nKHÁN ĐÀI 3D",
            "sub": "Ngồi thử từng ghế · Ba khoảnh khắc ánh sáng · Toàn cảnh 360° · So sánh 2 ghế",
            "foot": "HÌNH DUNG CHÂN THỰC KHÔNG GIAN SÂN KHẤU TRƯỚC KHI ĐẶT VÉ",
        },
        {
            "kind": "clip", "id": "16_3d_pov", "src": PART2,
            "start": c2("3D_POV"), "end": c2("3D_ATMO"), "wide": False, "keep_realtime": True,
            "tag": "PHẦN 04  ·  GÓC NHÌN TỪ CHỖ NGỒI",
            "title": "NGỒI THỬ TẠI GHẾ\nXOAY ĐẦU NHÌN QUANH",
            "takeaway": "Cảm nhận đúng khoảng cách và tầm mắt tại VP-A04\nvới sân khấu chữ T, màn LED sóng âm và radar góc nhìn.",
            "step": "CHƯƠNG 04 / 05  ·  GÓC NHÌN GHẾ VIP",
        },
        {
            "kind": "clip", "id": "17_3d_atmo", "src": PART2,
            "start": c2("3D_ATMO"), "end": c2("3D_ZONES"), "wide": False, "keep_realtime": True,
            "tag": "PHẦN 04  ·  ÁNH SÁNG ĐÊM DIỄN",
            "title": "BA KHOẢNH KHẮC\nKHÔNG KHÍ SÂN KHẤU",
            "takeaway": "Chuyển đổi tức thì giữa Mở màn, Đang diễn\nvà Cao trào Encore rực rỡ pháo sáng, lightstick.",
            "step": "CHƯƠNG 04 / 05  ·  MỞ MÀN · ĐANG DIỄN · CAO TRÀO",
        },
        {
            "kind": "clip", "id": "18_3d_zones", "src": PART2,
            "start": c2("3D_ZONES"), "end": c2("3D_ORBIT"), "wide": False, "keep_realtime": True,
            "tag": "PHẦN 04  ·  KHÁM PHÁ BA TẦNG KHÁN ĐÀI",
            "title": "NHẢY TẦNG 1 CHẠM\n& DẠO QUANH KHÁN ĐÀI",
            "takeaway": "Cảm nhận sự khác biệt rõ rệt giữa sàn Standing,\nkhu VIP và khán đài Standard; di chuyển 4 hướng tự do.",
            "step": "CHƯƠNG 04 / 05  ·  STANDING · VIP · STANDARD",
        },
        {
            "kind": "clip", "id": "19_3d_orbit", "src": PART2,
            "start": c2("3D_ORBIT"), "end": c2("3D_TOUR"), "wide": False, "keep_realtime": True,
            "tag": "PHẦN 04  ·  TOÀN CẢNH 360 ĐỘ",
            "title": "XOAY 360° & CHẠM\nTHẲNG GHẾ BAY TỚI",
            "takeaway": "Xoay quanh cả sân vận động 3D để bao quát 200 ghế,\nchạm thẳng vào bất kỳ ghế nào để bay xuống ngồi thử.",
            "step": "CHƯƠNG 04 / 05  ·  TOÀN CẢNH 3D & CHẠM GHẾ",
        },
        {
            "kind": "clip", "id": "20_3d_tour", "src": PART2,
            "start": c2("3D_TOUR"), "end": c2("3D_COMPARE"), "wide": False, "keep_realtime": True,
            "tag": "PHẦN 04  ·  BAY THAM QUAN TỰ ĐỘNG",
            "title": "BAY THAM QUAN\nQUANH SÂN VẬN ĐỘNG",
            "takeaway": "Ngắm trọn không gian đêm nhạc theo góc quay flycam\ntự động lượn quanh sàn diễn và các tầng khán đài.",
            "step": "CHƯƠNG 04 / 05  ·  BAY THAM QUAN",
        },
        {
            "kind": "clip", "id": "21_3d_compare", "src": PART2,
            "start": c2("3D_COMPARE"), "end": c2("SEARCH_REVIEW"), "wide": False, "keep_realtime": True,
            "tag": "PHẦN 04  ·  SO SÁNH TRỰC QUAN",
            "title": "SO SÁNH HAI GHẾ 3D\nXOAY ĐỒNG BỘ",
            "takeaway": "Đặt hai góc nhìn cạnh nhau kèm gợi ý vị trí đẹp hơn;\nkéo xoay đồng bộ cả hai màn hình để dễ chọn lựa.",
            "step": "CHƯƠNG 04 / 05  ·  SO SÁNH 2 GHẾ",
        },
        # --- ACT 05 ---
        {
            "kind": "card", "id": "22_act5_card", "min_dur": 2.8, "is_hero": False,
            "tag": "PHẦN 05 / 05",
            "title": "TÌM KIẾM & NHẬN\nVÉ ĐIỆN TỬ QR",
            "sub": "Tìm nhanh theo mã ghế · Kiểm tra đơn vé · Thẻ vé điện tử lưu trên máy",
            "foot": "HOÀN TẤT ĐẶT VÉ TRỌN VẸN CHỈ TRONG VÀI CHẠM",
        },
        {
            "kind": "clip", "id": "23_search_review", "src": PART2,
            "start": c2("SEARCH_REVIEW"), "end": c2("TICKET_QR"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 05  ·  TÌM MÃ & KIỂM TRA VÉ",
            "title": "TÌM NHANH THEO MÃ\n& KIỂM TRA ĐƠN VÉ",
            "takeaway": "Tra cứu ghế theo mã vị trí kèm điểm tầm nhìn,\nrà soát đầy đủ danh sách và tổng tiền trước khi xác nhận.",
            "step": "CHƯƠNG 05 / 05  ·  TÌM KIẾM & XÁC NHẬN",
        },
        {
            "kind": "clip", "id": "24_ticket_qr", "src": PART2,
            "start": c2("TICKET_QR"), "end": ticket_clean_end, "wide": False, "keep_realtime": True,
            "tag": "PHẦN 05  ·  NHẬN VÉ ĐIỆN TỬ",
            "title": "HIỆU ỨNG IN VÉ &\nTHẺ VÉ QR NGHIÊNG 3D",
            "takeaway": "Chiếc vé trượt ra sắc nét kèm ánh kim và mã QR;\nvuốt nghiêng thẻ nổi 3D, xem lại góc nhìn hoặc hủy vé.",
            "step": "CHƯƠNG 05 / 05  ·  VÉ ĐIỆN TỬ QR",
        },
        {
            "kind": "clip", "id": "25_persistence", "src": PART2,
            "start": c2("PERSISTENCE"), "end": c2("END"), "wide": False, "keep_realtime": False,
            "tag": "PHẦN 05  ·  VÍ VÉ CỦA TÔI",
            "title": "LƯU VÉ TRÊN MÁY\nĐẾM NGƯỢC ĐÊM DIỄN",
            "takeaway": "Mở lại ứng dụng bất cứ lúc nào: toàn bộ vé đã đặt\ncùng bộ đếm ngược ngày diễn luôn sẵn sàng trong ví.",
            "step": "CHƯƠNG 05 / 05  ·  VÉ CỦA TÔI",
        },
        # --- OUTRO ---
        {
            "kind": "card", "id": "26_outro", "min_dur": 4.2, "is_hero": True,
            "tag": "ENCORE  ·  ĐÊM NGOÀI TẦN SỐ",
            "title": "CẢM ƠN CÁC BẠN\nĐÃ THEO DÕI",
            "sub": "Ứng dụng sơ đồ concert 2D tương tác & khám phá khán đài 3D",
            "foot": "SƠ ĐỒ 200 VỊ TRÍ  ·  KHÁN ĐÀI 3D TRỰC QUAN  ·  VÉ ĐIỆN TỬ QR",
        },
    ]

    # Compute exact voice-locked target duration for every segment.
    for item in plan:
        v = voice[item["id"]]
        vdur = float(v["duration"])
        item["voice_wav"] = ROOT / v["wav"]
        item["voice_cues"] = v["cues"]
        if item["kind"] == "card":
            lead = 0.18
            tail = 0.24
            item["voice_delay"] = lead
            item["target_dur"] = max(item["min_dur"], lead + vdur + tail)
        else:
            lead = 0.18
            tail = 0.22
            min_voice_dur = lead + vdur + tail
            raw_dur = max(0.5, item["end"] - item["start"])
            item["voice_delay"] = lead
            item["min_voice_dur"] = min_voice_dur
            item["raw_dur"] = raw_dur
            # Prefer real-time visual pacing unless voiceover needs slightly more room.
            item["target_dur"] = max(raw_dur, min_voice_dur)

    # Check total duration budget; if > MAX_TOTAL_SEC, gently trim ONLY slack
    # (never trimming below min_voice_dur so zero words are ever cut!).
    total_est = sum(it["target_dur"] for it in plan)
    print(f"Initial voice-synced duration: {total_est:.2f}s ({int(total_est)//60}:{int(total_est)%60:02d})", flush=True)
    if total_est > MAX_TOTAL_SEC:
        slack_clips = [
            it for it in plan
            if it["kind"] == "clip" and it["target_dur"] > it["min_voice_dur"] + 0.3
        ]
        total_slack = sum(it["target_dur"] - it["min_voice_dur"] for it in slack_clips)
        excess = total_est - MAX_TOTAL_SEC
        if total_slack > 0:
            trim_ratio = min(1.0, excess / total_slack)
            for it in slack_clips:
                slack = it["target_dur"] - it["min_voice_dur"]
                # Preserve more breathing room on 3D hero clips than 2D clips.
                weight = 0.72 if it["keep_realtime"] else 1.0
                it["target_dur"] -= slack * min(1.0, trim_ratio * weight)
        # Re-check if still slightly above budget; trim slack proportionally across all slack clips.
        total_est2 = sum(it["target_dur"] for it in plan)
        if total_est2 > MAX_TOTAL_SEC:
            excess2 = total_est2 - MAX_TOTAL_SEC
            rem_slack = sum(max(0.0, it["target_dur"] - it["min_voice_dur"]) for it in slack_clips)
            if rem_slack > 0:
                r2 = min(1.0, excess2 / rem_slack)
                for it in slack_clips:
                    s = max(0.0, it["target_dur"] - it["min_voice_dur"])
                    it["target_dur"] -= s * r2
        final_est = sum(it["target_dur"] for it in plan)
        print(f"Paced cleanly to: {final_est:.2f}s ({int(final_est)//60}:{int(final_est)%60:02d})", flush=True)

    clips_dir = TEMP / "clips_narrated"
    clips_dir.mkdir(exist_ok=True)
    clip_paths = []
    timeline_rows = []
    elapsed = 0.0
    total_clips = sum(1 for it in plan if it["kind"] == "clip")
    clip_idx = 0

    for idx, item in enumerate(plan):
        out_clip = clips_dir / f"seg_{idx:02d}.mp4"
        if item["kind"] == "card":
            render_title_card(
                out_clip,
                duration=item["target_dur"],
                voice_wav=item["voice_wav"],
                voice_delay_s=item["voice_delay"],
                tag=item["tag"],
                title=item["title"],
                subtitle=item["sub"],
                footer=item["foot"],
                is_hero=item["is_hero"],
            )
            dur = probe_duration(out_clip)
            timeline_rows.append((elapsed, f"[Chuyển cảnh] {item['title'].replace(chr(10), ' ')}"))
            elapsed += dur
        else:
            clip_idx += 1
            render_scene_clip(
                out_clip,
                src_video=item["src"],
                start=item["start"],
                end=item["end"],
                target_dur=item["target_dur"],
                wide=item["wide"],
                act_tag=item["tag"],
                title=item["title"],
                takeaway=item["takeaway"],
                step_label=item["step"],
                voice_wav=item["voice_wav"],
                voice_cues=item["voice_cues"],
                voice_delay_s=item["voice_delay"],
                progress_ratio=clip_idx / total_clips,
            )
            dur = probe_duration(out_clip)
            timeline_rows.append((elapsed, item["title"].replace("\n", " ")))
            elapsed += dur
        clip_paths.append(out_clip)
        print(f"  Rendered {out_clip.name} ({idx + 1}/{len(plan)}) @ {int(elapsed)//60:02d}:{int(elapsed)%60:02d}", flush=True)

    concat_list = TEMP / "concat_narrated.txt"
    concat_list.write_text(
        "\n".join(f"file '{p.resolve()}'" for p in clip_paths) + "\n",
        encoding="utf-8",
    )

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    final_tmp = TEMP / "encore-demo-narrated-final.mp4"
    # Concatenate cleanly and apply studio broadcast loudness normalization to the full audio track.
    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            "-f", "concat", "-safe", "0", "-i", str(concat_list),
            "-c:v", "libx264", "-preset", "medium", "-crf", "22",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart",
            "-af", "highpass=f=75,loudnorm=I=-16:TP=-1.5:LRA=11",
            "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2",
            str(final_tmp),
        ],
        cwd=ROOT,
        check=True,
    )
    final_tmp.replace(OUTPUT)

    final_dur = probe_duration(OUTPUT)
    size_mb = OUTPUT.stat().st_size / (1024 * 1024)
    print(f"\nDONE! Output: {OUTPUT} | Duration: {final_dur:.2f}s ({int(final_dur)//60}:{int(final_dur)%60:02d}) | Size: {size_mb:.2f} MB")

    lines = [
        f"{int(t)//60:02d}:{int(t)%60:02d}  {label}"
        for t, label in timeline_rows
    ]
    (TEMP / "timeline.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\nTIMELINE:\n" + "\n".join(lines))


if __name__ == "__main__":
    main()
