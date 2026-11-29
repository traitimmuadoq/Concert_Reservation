#!/usr/bin/env python3
"""Generate studio-quality Vietnamese neural voiceover and exact sentence timing
for the Encore product walkthrough video using Microsoft Neural TTS (edge-tts).

Run via:
    uvx --from edge-tts python3 tool/generate_voiceover.py
"""

import asyncio
import hashlib
import json
from pathlib import Path
import subprocess
import sys

import edge_tts

ROOT = Path(__file__).resolve().parents[1]
VOICE_DIR = ROOT / "tmp" / "showcase" / "voice"
MANIFEST_PATH = VOICE_DIR / "voice_manifest.json"

VOICE = "vi-VN-HoaiMyNeural"
RATE = "+7%"
PITCH = "+0Hz"


# Complete 5-chapter product walkthrough script.
# Each segment has:
#   - id: stable cache key
#   - beats: list of (spoken_text, subtitle_text) pairs in natural Vietnamese.
#     spoken_text is optimized for smooth Vietnamese pronunciation;
#     subtitle_text is clean editorial display text shown live in sync with speech.
NARRATION_PLAN = [
    {
        "id": "00_intro",
        "beats": [
            (
                "Xin chào các bạn!",
                "Xin chào các bạn!",
            ),
            (
                "Chào mừng đến với Encore, ứng dụng chọn chỗ và khám phá không gian sân khấu ba chiều cho đêm nhạc Đêm ngoài tần số.",
                "Chào mừng đến với Encore — ứng dụng chọn chỗ và khám phá sân khấu 3D cho đêm nhạc Đêm ngoài tần số.",
            ),
        ],
    },
    {
        "id": "01_act1_card",
        "beats": [
            (
                "Bắt đầu từ sơ đồ hai trăm vị trí trực quan và các thao tác tương tác cốt lõi.",
                "Bắt đầu từ sơ đồ 200 vị trí trực quan và các thao tác tương tác cốt lõi.",
            ),
        ],
    },
    {
        "id": "02_overview_legend",
        "beats": [
            (
                "Ngay khi mở ứng dụng, toàn bộ sân khấu, lối đi và ba khu vực Standing, VIP, Standard hiện ra rõ ràng trên một sơ đồ duy nhất.",
                "Toàn bộ sân khấu, lối đi và 3 khu Standing, VIP, Standard hiện rõ trên một sơ đồ duy nhất.",
            ),
            (
                "Mở bảng Chú thích để xem ngay ý nghĩa màu sắc và số chỗ còn trống của từng hạng vé.",
                "Mở bảng Chú thích để xem ngay trạng thái ghế và số chỗ còn trống của từng khu.",
            ),
        ],
    },
    {
        "id": "03_pinch_zoom",
        "beats": [
            (
                "Dùng hai ngón tay phóng to mượt mà ngay tại khu vực bạn muốn quan sát kỹ hơn.",
                "Phóng to mượt mà bằng hai ngón tay ngay tại khu vực bạn muốn quan sát kỹ hơn.",
            ),
        ],
    },
    {
        "id": "04_pan_minimap",
        "beats": [
            (
                "Vuốt nhẹ một ngón tay để di chuyển quanh khán đài.",
                "Vuốt nhẹ một ngón tay để di chuyển quanh khán đài.",
            ),
            (
                "Khi phóng sâu, bản đồ thu nhỏ tự động xuất hiện ở góc phải giúp bạn luôn nắm rõ vị trí đang xem.",
                "Khi phóng sâu, bản đồ thu nhỏ tự hiện ở góc phải giúp bạn định vị tức thì.",
            ),
        ],
    },
    {
        "id": "05_select_feedback",
        "beats": [
            (
                "Chạm vào ghế trống để thêm vào lựa chọn, hoặc chạm lại một lần nữa để bỏ chọn dễ dàng.",
                "Chạm vào ghế trống để chọn, hoặc chạm lại lần nữa để bỏ chọn dễ dàng.",
            ),
            (
                "Nếu bạn chạm vào vị trí đã có người đặt hay đang tạm khóa, ghế sẽ rung nhẹ kèm thông báo ngay lập tức.",
                "Chạm vào ghế đã đặt hoặc tạm khóa sẽ có hiệu ứng rung nhẹ kèm thông báo ngay lập tức.",
            ),
        ],
    },
    {
        "id": "06_act2_card",
        "beats": [
            (
                "Tiếp theo là bộ lọc khu vực, cuống vé đồng bộ và chế độ màn hình ngang.",
                "Tiếp theo là bộ lọc khu vực, cuống vé đồng bộ và chế độ màn hình ngang.",
            ),
        ],
    },
    {
        "id": "07_filter_sheet",
        "beats": [
            (
                "Chọn nhanh một hạng vé trên thanh lọc để làm nổi bật riêng khu vực bạn quan tâm.",
                "Chọn nhanh hạng vé trên thanh lọc để làm nổi bật riêng khu vực bạn quan tâm.",
            ),
            (
                "Kéo cuống vé ở dưới lên để xem đầy đủ các ghế đã chọn, tổng tiền và đồng hồ giữ chỗ năm phút.",
                "Kéo cuống vé lên để xem danh sách ghế đã chọn, tổng tiền và đồng hồ giữ chỗ 05:00.",
            ),
            (
                "Chạm vào một ghế trong danh sách, sơ đồ sẽ lập tức di chuyển và khoanh sáng đúng vị trí đó.",
                "Chạm vào một ghế trong danh sách — sơ đồ lập tức di chuyển và khoanh sáng vị trí đó.",
            ),
            (
                "Nếu lỡ tay xóa nhầm, nút Hoàn tác hiện ra ngay tại chỗ để khôi phục chỉ bằng một chạm.",
                "Xóa nhầm một ghế? Nút Hoàn tác xuất hiện ngay tại chỗ để khôi phục bằng 1 chạm.",
            ),
            (
                "Còn khi kết hợp bộ lọc không có vị trí phù hợp, ứng dụng thông báo rõ ràng kèm nút xóa lọc nhanh.",
                "Khi bộ lọc không có kết quả phù hợp, ứng dụng thông báo rõ và gợi ý xóa lọc nhanh.",
            ),
        ],
    },
    {
        "id": "08_reset_view",
        "beats": [
            (
                "Khi đang phóng to, nhấn nút tâm ngắm ở góc phải để thu sơ đồ về toàn cảnh mượt mà, vẫn giữ nguyên bộ lọc và ghế đã chọn.",
                "Nhấn nút tâm ngắm để thu sơ đồ về toàn cảnh mượt mà, vẫn giữ nguyên bộ lọc và ghế đã chọn.",
            ),
        ],
    },
    {
        "id": "09_rotate_to_land",
        "beats": [
            (
                "Và khi bạn xoay ngang chiếc điện thoại?",
                "Và khi bạn xoay ngang chiếc điện thoại?",
            ),
        ],
    },
    {
        "id": "10_landscape",
        "beats": [
            (
                "Bố cục tự chuyển sang hai cột rộng rãi: sơ đồ bên trái, danh sách vé bên phải, giữ nguyên mọi lựa chọn và mức phóng.",
                "Bố cục tự chuyển thành 2 cột rộng rãi: sơ đồ bên trái, danh sách vé bên phải, giữ nguyên trạng thái.",
            ),
        ],
    },
    {
        "id": "11_back_portrait",
        "beats": [
            (
                "Xoay lại màn hình dọc, mọi thứ trở về liền mạch mà không hề mất dữ liệu.",
                "Xoay lại màn hình dọc, mọi thứ trở về liền mạch không hề mất dữ liệu.",
            ),
        ],
    },
    {
        "id": "12_act3_card",
        "beats": [
            (
                "Để chọn được vị trí đẹp nhanh hơn, Encore mang đến hai tính năng gợi ý thông minh.",
                "Để chọn được vị trí đẹp nhanh hơn, Encore tích hợp hai công cụ gợi ý thông minh.",
            ),
        ],
    },
    {
        "id": "13_heatmap",
        "beats": [
            (
                "Bật nút Tầm nhìn để xem toàn bộ hai trăm vị trí đổi màu theo độ đẹp góc nhìn hướng về sân khấu.",
                "Bật chế độ Tầm nhìn để xem ngay điểm góc nhìn của 200 vị trí theo thang màu trực quan.",
            ),
        ],
    },
    {
        "id": "14_smart_finder",
        "beats": [
            (
                "Đi xem đêm nhạc cùng bạn bè? Mở tính năng gợi ý nhóm ghế và chọn số lượng người.",
                "Đi xem concert cùng bạn bè? Mở gợi ý nhóm ghế và chọn số người mong muốn.",
            ),
            (
                "Hệ thống tự tìm cụm ba ghế liền kề đẹp nhất cùng hàng rồi phóng thẳng tới vị trí ấy.",
                "Ứng dụng tự chọn cụm 3 ghế liền kề đẹp nhất cùng hàng (VP-A03 đến VP-A05) và phóng thẳng tới nơi.",
            ),
        ],
    },
    {
        "id": "15_act4_card",
        "beats": [
            (
                "Và đây là điểm nhấn đặc biệt nhất của Encore: bước hẳn vào không gian sân vận động ba chiều trước khi quyết định đặt vé!",
                "Và đây là điểm nhấn đặc biệt nhất của Encore: bước vào sân vận động 3D thực tế trước khi đặt vé!",
            ),
        ],
    },
    {
        "id": "16_3d_pov",
        "beats": [
            (
                "Chỉ với một chạm, bạn đã ngồi ngay tại ghế VIP A04 ở góc nhìn thực tế.",
                "Chỉ với 1 chạm, bạn đã ngồi ngay tại ghế VP-A04 ở đúng tầm mắt thực tế (+2.6 m).",
            ),
            (
                "Kéo ngón tay để xoay đầu nhìn quanh khán đài: thấy rõ sàn diễn chữ T, màn hình LED chuyển động theo nhịp nhạc, hai màn hình trực tiếp bên cánh và la bàn góc nhìn ở góc trên phải.",
                "Kéo xoay đầu nhìn quanh: thấy sàn catwalk, màn LED sóng âm, 2 màn IMAG phát trực tiếp và radar góc nhìn.",
            ),
        ],
    },
    {
        "id": "17_3d_atmo",
        "beats": [
            (
                "Thú vị hơn, bạn có thể thử ngay ba khoảnh khắc ánh sáng khác nhau của đêm diễn.",
                "Bạn có thể chuyển đổi tức thì giữa 3 khoảnh khắc ánh sáng của đêm diễn.",
            ),
            (
                "Chế độ Mở màn sáng rõ toàn bộ kiến trúc sân vận động và các lối đi.",
                "Chế độ Mở màn bật sáng rõ kiến trúc khán đài, vòm mái và các lối đi.",
            ),
            (
                "Chế độ Đang diễn tắt đèn khán đài, bật lên dàn đèn sân khấu quét sáng đầy sống động.",
                "Chế độ Đang diễn tắt đèn khán đài, bật lên 8 luồng đèn sân khấu quét ngang không gian.",
            ),
            (
                "Còn khi bật chế độ Cao trào, cả sân vận động bùng nổ với pháo sáng, hoa giấy bay và biển lightstick rực rỡ xung quanh những vị trí đã có khán giả.",
                "Bật Cao trào Encore: cả khán đài bùng nổ pháo sáng, hoa giấy 3D và biển lightstick rực rỡ!",
            ),
        ],
    },
    {
        "id": "18_3d_zones",
        "beats": [
            (
                "Phân vân giữa các hạng vé? Chạm ngay nút Standing để xuống sát sân khấu, cảm nhận góc ngước nhìn đầy năng lượng ngay trước ca sĩ.",
                "Phân vân giữa các hạng vé? Chạm Standing để xuống sát sàn diễn, ngước nhìn trực diện ca sĩ.",
            ),
            (
                "Tiếp đó, nhảy một chạm lên khán đài Standard trên cao để bao quát trọn sân khấu và thấy rõ ba ghế VIP bạn đang chọn phát sáng ở bên dưới.",
                "Nhảy 1 chạm lên khán đài Standard trên cao: bao quát toàn sân khấu và thấy rõ 3 ghế VIP sáng bên dưới.",
            ),
            (
                "Bạn cũng có thể dùng bốn phím mũi tên để di chuyển sang ghế kế bên hoặc tiến lên hàng trước ngay trong không gian ba chiều.",
                "Dùng 4 phím mũi tên bước sang ghế kế bên hoặc tiến lên hàng trước ngay trong 3D.",
            ),
        ],
    },
    {
        "id": "19_3d_orbit",
        "beats": [
            (
                "Chuyển sang chế độ Toàn cảnh ba chiều để xoay tự do ba trăm sáu mươi độ quanh cả sân vận động, ngắm trọn hai trăm ghế bậc thang, hệ thống giàn đèn và cột sáng ghế đang chọn.",
                "Chuyển sang Toàn cảnh 3D để xoay tự do 360° quanh sân vận động, ngắm trọn 200 ghế và giàn đèn.",
            ),
            (
                "Muốn thử một chỗ ngồi khác? Chạm thẳng vào ghế đó ngay trong mô hình ba chiều, góc nhìn sẽ tự động bay vòng cung xuống ngồi vào đúng vị trí ấy.",
                "Chạm thẳng vào bất kỳ ghế nào ngay trong 3D — camera tự động bay vòng cung xuống ngồi thử!",
            ),
        ],
    },
    {
        "id": "20_3d_tour",
        "beats": [
            (
                "Bạn cũng có thể bật chế độ Bay tham quan để camera tự lượn một vòng điện ảnh quanh khán đài, rồi chạm màn hình bất cứ lúc nào để tự điều khiển.",
                "Bật Bay tham quan để camera tự lượn quanh khán đài như góc quay flycam — chạm bất cứ lúc nào để tự lái.",
            ),
        ],
    },
    {
        "id": "21_3d_compare",
        "beats": [
            (
                "Và nếu vẫn còn đắn đo giữa hai chỗ ngồi, tính năng So sánh hai ghế sẽ chia đôi màn hình đặt hai góc nhìn cạnh nhau kèm huy hiệu Đẹp hơn.",
                "Còn phân vân giữa 2 ghế? Chế độ So sánh đặt hai góc nhìn 3D cạnh nhau kèm huy hiệu ĐẸP HƠN.",
            ),
            (
                "Chỉ cần kéo xoay màn hình, cả hai góc nhìn sẽ di chuyển đồng bộ để bạn dễ dàng chọn ra vị trí ưng ý nhất.",
                "Kéo xoay màn hình, cả hai góc nhìn 3D chuyển động đồng bộ để bạn quyết định tự tin.",
            ),
        ],
    },
    {
        "id": "22_act5_card",
        "beats": [
            (
                "Sau khi đã ưng ý với góc nhìn, hãy hoàn tất bước kiểm tra và nhận vé điện tử.",
                "Sau khi đã ưng ý với góc nhìn, hãy hoàn tất bước kiểm tra và nhận vé điện tử.",
            ),
        ],
    },
    {
        "id": "23_search_review",
        "beats": [
            (
                "Bạn luôn có thể tìm nhanh bất kỳ ghế nào theo mã vị trí kèm điểm tầm nhìn tương ứng.",
                "Tìm nhanh bất kỳ ghế nào theo mã vị trí (VP-A04) kèm điểm tầm nhìn chi tiết.",
            ),
            (
                "Mở trang Kiểm tra vé để xem lại trọn vẹn danh sách ghế, hạng vé, thời gian giữ chỗ và tổng tiền trước khi xác nhận.",
                "Trang Kiểm tra vé tổng hợp rõ ràng hạng vé, vị trí, thời gian giữ chỗ và tổng số tiền.",
            ),
        ],
    },
    {
        "id": "24_ticket_qr",
        "beats": [
            (
                "Nhấn xác nhận, chiếc vé điện tử trượt ra từ khe in với hiệu ứng ánh kim cùng mã QR riêng biệt.",
                "Nhấn xác nhận: chiếc vé trượt ra như từ máy in với hiệu ứng ánh kim và mã QR riêng.",
            ),
            (
                "Vuốt nhẹ trên thẻ vé để nghiêng hiệu ứng nổi; bạn cũng có thể mở lại góc nhìn ba chiều hoặc hủy vé ngay tại đây.",
                "Vuốt nhẹ thẻ vé để nghiêng hiệu ứng nổi 3D; hỗ trợ mở lại góc nhìn 3D hoặc hủy vé bất cứ lúc nào.",
            ),
        ],
    },
    {
        "id": "25_persistence",
        "beats": [
            (
                "Khi đóng và mở lại ứng dụng, toàn bộ vé đã đặt cùng bộ đếm ngược tới ngày diễn vẫn được lưu giữ nguyên vẹn trong mục Vé của tôi.",
                "Mở lại ứng dụng: toàn bộ vé đã đặt và bộ đếm ngược đến ngày diễn vẫn lưu giữ nguyên vẹn.",
            ),
        ],
    },
    {
        "id": "26_outro",
        "beats": [
            (
                "Đó là toàn bộ hành trình chọn chỗ và khám phá sân khấu cùng Encore.",
                "Đó là toàn bộ hành trình chọn chỗ và khám phá sân khấu cùng Encore.",
            ),
            (
                "Cảm ơn các bạn đã dành thời gian theo dõi!",
                "Cảm ơn các bạn đã dành thời gian theo dõi!",
            ),
        ],
    },
]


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


async def synth_beat(
    sem: asyncio.Semaphore, text: str, out_mp3: Path, max_attempts: int = 25
) -> float:
    """Synthesize one sentence cleanly with caching and robust concurrent retries."""
    key = hashlib.sha256(f"{VOICE}|{RATE}|{PITCH}|{text}".encode("utf-8")).hexdigest()[:12]
    meta_path = out_mp3.with_suffix(".meta.json")
    if out_mp3.exists() and out_mp3.stat().st_size > 1000 and meta_path.exists():
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        if meta.get("hash") == key:
            return float(meta["duration"])

    last_err = None
    for attempt in range(1, max_attempts + 1):
        try:
            async with sem:
                comm = edge_tts.Communicate(text, VOICE, rate=RATE, pitch=PITCH)
                tmp_mp3 = out_mp3.with_suffix(".tmp.mp3")
                await comm.save(str(tmp_mp3))
            if tmp_mp3.exists() and tmp_mp3.stat().st_size > 800:
                tmp_mp3.replace(out_mp3)
                dur = probe_duration(out_mp3)
                meta_path.write_text(
                    json.dumps({"hash": key, "duration": dur, "text": text}, ensure_ascii=False, indent=2),
                    encoding="utf-8",
                )
                print(f"  OK {out_mp3.name}: {dur:.2f}s (try {attempt})", flush=True)
                return dur
        except Exception as exc:
            last_err = exc
        await asyncio.sleep(min(1.5, 0.35 + attempt * 0.12))

    raise RuntimeError(f"Failed to synthesize {out_mp3.name} after {max_attempts} attempts: {last_err}")


def concat_beats_to_segment(beat_mp3s: list[Path], out_wav: Path, pause_s: float = 0.24) -> list[tuple[float, float]]:
    """Concatenate per-sentence MP3s with natural breathing pauses into one clean WAV
    and return exact (start_s, end_s) timing for every beat!"""
    timings = []
    inputs = []
    filter_parts = []
    t = 0.0
    n = len(beat_mp3s)
    for i, mp3 in enumerate(beat_mp3s):
        dur = probe_duration(mp3)
        timings.append((round(t, 3), round(t + dur, 3)))
        inputs += ["-i", str(mp3)]
        if i < n - 1:
            filter_parts.append(
                f"[{i}:a]aformat=sample_rates=48000:channel_layouts=stereo,apad=pad_dur={pause_s:.3f}[a{i}]"
            )
            t += dur + pause_s
        else:
            filter_parts.append(
                f"[{i}:a]aformat=sample_rates=48000:channel_layouts=stereo[a{i}]"
            )
            t += dur

    concat_in = "".join(f"[a{i}]" for i in range(n))
    fc = ";".join(filter_parts) + f";{concat_in}concat=n={n}:v=0:a=1[out]"
    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
            *inputs,
            "-filter_complex", fc,
            "-map", "[out]",
            "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2",
            str(out_wav),
        ],
        check=True,
    )
    return timings


async def main():
    VOICE_DIR.mkdir(parents=True, exist_ok=True)
    sem = asyncio.Semaphore(6)

    jobs = []
    for seg in NARRATION_PLAN:
        seg_id = seg["id"]
        for bi, (spoken, _sub) in enumerate(seg["beats"]):
            bp = VOICE_DIR / f"{seg_id}_b{bi}.mp3"
            jobs.append(synth_beat(sem, spoken, bp))

    print(f"Synthesizing {len(jobs)} voiceover beats concurrently (6 workers)...", flush=True)
    await asyncio.gather(*jobs)

    manifest = {}
    total_voice = 0.0
    for seg in NARRATION_PLAN:
        seg_id = seg["id"]
        beats = seg["beats"]
        beat_paths = [VOICE_DIR / f"{seg_id}_b{bi}.mp3" for bi in range(len(beats))]
        seg_wav = VOICE_DIR / f"{seg_id}.wav"
        timings = concat_beats_to_segment(beat_paths, seg_wav, pause_s=0.22)
        seg_dur = probe_duration(seg_wav)
        total_voice += seg_dur
        manifest[seg_id] = {
            "wav": str(seg_wav.relative_to(ROOT)),
            "duration": round(seg_dur, 3),
            "cues": [
                {
                    "start": st,
                    "end": en,
                    "spoken": beats[i][0],
                    "subtitle": beats[i][1],
                }
                for i, (st, en) in enumerate(timings)
            ],
        }

    MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"\nALL VOICE CLIPS READY! Total spoken time: {total_voice:.2f}s ({int(total_voice)//60}:{int(total_voice)%60:02d})")
    print(f"Manifest written to {MANIFEST_PATH}")


if __name__ == "__main__":
    asyncio.run(main())
