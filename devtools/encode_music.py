"""Encodes the music loop as OGG Vorbis (v4, Section 3.2: 96 to 128 kbps).

The track itself is written by tools/gen_audio.py as a mono WAV (play-test 10: 52 bars, 115.6 s)
(tools/music_src/music.wav). This script turns it into audio/music.ogg with
Blender's built-in FFmpeg, so no other encoder has to be installed:

    python3 tools/gen_audio.py
    /Applications/Blender.app/Contents/MacOS/Blender -b --python devtools/encode_music.py

Any other Vorbis encoder does the same job, for example:

    ffmpeg -i tools/music_src/music.wav -ar 44100 -c:a libvorbis -b:a 112k audio/music.ogg

The loop flag is not in the file: it is set by the Godot importer
(audio/music.ogg.import, loop=true).
"""
import os
import sys
import wave

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "music_src", "music.wav")
DST = os.path.join(ROOT, "audio", "music.ogg")
RATE = 44100
KBPS = 112

with wave.open(SRC, "rb") as w:
    frames, src_rate = w.getnframes(), w.getframerate()

# A bar at 108 bpm lasts 20/9 s. At 9 frames per second that is a
# whole number of frames, so the mixdown has exactly the length of the loop.
FPS = 9
length = frames * FPS / src_rate
if abs(length - round(length)) > 1e-6:
    sys.exit("music.wav is %.4f frames long at %d fps; pick another FPS" % (length, FPS))

scene = bpy.context.scene
scene.render.fps = FPS
scene.render.fps_base = 1.0
scene.frame_start = 1
scene.frame_end = int(round(length))
if scene.sequence_editor is None:
    scene.sequence_editor_create()
strips = scene.sequence_editor.strips if hasattr(scene.sequence_editor, "strips") else scene.sequence_editor.sequences
strips.new_sound("music", SRC, 1, 1)
bpy.ops.sound.mixdown(filepath=DST, check_existing=False, container="OGG", codec="VORBIS", format="F32",
    channels="MONO", mixrate=RATE, bitrate=KBPS, accuracy=64)
size = os.path.getsize(DST)
print("wrote %s: %d bytes, %.1f kbps average" % (DST, size, size * 8 / (frames / src_rate) / 1000))
