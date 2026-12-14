"""Chuyển đổi và nâng cấp video cutscene cho Web (H.264/AAC MP4) và Desktop (HD OGV) qua Blender VSE.

Chạy:
  "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python tools/build_cutscenes.py
"""
import os
import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DIR = os.path.join(ROOT, "assets", "cuscene")


def encode_video(src_name: str, dst_name: str, out_w: int, out_h: int, fps: int,
                 fmt: str = "MPEG4", vcodec: str = "H264", acodec: str = "AAC",
                 crf: str = "HIGH") -> None:
    src = os.path.join(DIR, src_name)
    dst = os.path.join(DIR, dst_name)
    if not os.path.exists(src):
        raise FileNotFoundError(src)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = out_w
    sc.render.resolution_y = out_h
    sc.render.resolution_percentage = 100
    sc.render.fps = fps
    sc.render.fps_base = 1.0
    sc.render.use_sequencer = True

    sc.sequence_editor_create()
    se = sc.sequence_editor
    mv = se.strips.new_movie("video", src, 1, 1)
    el = mv.elements[0]
    if el.orig_width > 0 and el.orig_height > 0:
        mv.transform.scale_x = float(out_w) / float(el.orig_width)
        mv.transform.scale_y = float(out_h) / float(el.orig_height)

    try:
        se.strips.new_sound("audio", src, 2, 1)
    except Exception:
        pass

    sc.frame_start = 1
    sc.frame_end = max(1, int(mv.frame_duration))

    sc.render.image_settings.media_type = "VIDEO"
    sc.render.image_settings.file_format = "FFMPEG"
    sc.render.filepath = dst

    ff = sc.render.ffmpeg
    ff.format = fmt
    ff.codec = vcodec
    ff.constant_rate_factor = crf
    ff.ffmpeg_preset = "GOOD"
    ff.audio_codec = acodec
    ff.audio_bitrate = 128
    ff.audio_mixrate = 48000
    ff.audio_channels = "STEREO"

    bpy.ops.render.render(animation=True)
    sz = os.path.getsize(dst) if os.path.exists(dst) else 0
    print(f"ENCODED {dst_name}: {out_w}x{out_h}@{fps}fps frames={sc.frame_end} size={sz/1e6:.2f} MB")


def main() -> None:
    # 4 bản MP4 H.264/AAC giải mã bằng phần cứng trình duyệt cho Web (PC & Mobile)
    encode_video("Cuscene_Sword.mp4", "Cuscene_Sword_web.mp4", 1280, 720, 30, "MPEG4", "H264", "AAC", "MEDIUM")
    encode_video("Cut_Scene_Fan.ogv", "Cut_Scene_Fan_web.mp4", 960, 540, 24, "MPEG4", "H264", "AAC", "HIGH")
    encode_video("Cut_Scene_Gun.ogv", "Cut_Scene_Gun_web.mp4", 960, 540, 24, "MPEG4", "H264", "AAC", "HIGH")
    encode_video("Cut_Scene_Hammer.ogv", "Cut_Scene_Hammer_web.mp4", 960, 540, 24, "MPEG4", "H264", "AAC", "HIGH")

    # Nâng lại bản Kiếm Desktop OGV lên HD 1280x720 (trước đây bị hạ xuống 960x540)
    encode_video("Cuscene_Sword.mp4", "Cuscene_Sword.ogv", 1280, 720, 30, "OGG", "THEORA", "VORBIS", "HIGH")


if __name__ == "__main__":
    main()
