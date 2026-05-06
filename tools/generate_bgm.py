"""
生成古琴风格背景音乐 (WAV格式)
使用 Karplus-Strong 拨弦合成 + 中国五声音阶

BGM列表:
- bgm_menu.wav    主菜单/世界地图 — 悠远空灵
- bgm_game.wav    对弈中 — 沉稳内敛
- bgm_tense.wav   读秒紧张 — 节奏加快
"""
from __future__ import annotations

import struct
import wave
import math
import random
import os

SAMPLE_RATE = 44100
OUTPUT_DIR = os.path.join(os.path.dirname(__file__), "assets", "audio")

# 中国五声音阶 (宫商角徵羽) — 多个八度
# C D E G A
PENTATONIC_FREQS = {
    "C3": 130.81, "D3": 146.83, "E3": 164.81, "G3": 196.00, "A3": 220.00,
    "C4": 261.63, "D4": 293.66, "E4": 329.63, "G4": 392.00, "A4": 440.00,
    "C5": 523.25, "D5": 587.33, "E5": 659.25, "G5": 783.99, "A5": 880.00,
}


def write_wav(filename, samples, sample_rate=SAMPLE_RATE):
    path = os.path.join(OUTPUT_DIR, filename)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        for s in samples:
            s = max(-1.0, min(1.0, s))
            wf.writeframes(struct.pack("<h", int(s * 32767)))
    size_kb = os.path.getsize(path) / 1024
    print(f"  -> {filename} ({size_kb:.0f} KB, {len(samples)/sample_rate:.1f}s)")


def karplus_strong(freq, duration, decay=0.996, brightness=0.5):
    """Karplus-Strong 拨弦合成 — 模拟古琴音色"""
    n_samples = int(SAMPLE_RATE * duration)
    period = int(SAMPLE_RATE / freq)
    if period < 2:
        period = 2

    # 初始噪声缓冲（模拟拨弦瞬间）
    buf = [random.uniform(-1, 1) for _ in range(period)]

    samples = []
    for i in range(n_samples):
        idx = i % period
        # 低通滤波 + 衰减
        next_idx = (idx + 1) % period
        new_val = decay * (brightness * buf[idx] + (1 - brightness) * buf[next_idx])
        buf[idx] = new_val
        samples.append(new_val)

    return samples


def guqin_note(freq, duration, volume=0.3, vibrato_depth=0.003, vibrato_rate=5.0):
    """古琴单音: 拨弦 + 揉弦(vibrato) + 自然衰减"""
    raw = karplus_strong(freq, duration, decay=0.9985, brightness=0.45)
    n = len(raw)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # 揉弦 — 轻微频率调制（通过相位偏移模拟）
        vib = 1.0 + vibrato_depth * math.sin(2 * math.pi * vibrato_rate * t)
        # 自然衰减包络
        env = math.exp(-t * 0.8) * min(t / 0.005, 1.0)
        out.append(raw[i] * env * volume * vib)
    return out


def mix_into(target, source, start_sample):
    """将 source 混入 target，从 start_sample 开始"""
    for i in range(len(source)):
        idx = start_sample + i
        if idx >= len(target):
            break
        target[idx] += source[i]


def add_reverb(samples, delay_ms=80, decay=0.3, repeats=4):
    """简易回声混响"""
    out = list(samples)
    delay = int(SAMPLE_RATE * delay_ms / 1000)
    for r in range(1, repeats + 1):
        d = delay * r
        gain = decay ** r
        for i in range(len(samples)):
            if i + d < len(out):
                out[i + d] += samples[i] * gain
    # 归一化
    peak = max(abs(s) for s in out) if out else 1.0
    if peak > 0.95:
        scale = 0.9 / peak
        out = [s * scale for s in out]
    return out


def gen_bgm_menu():
    """
    主菜单BGM — 悠远空灵的古琴曲
    ~45秒循环，慢节奏，大量留白
    旋律: 模拟《平沙落雁》风格
    """
    duration = 50.0
    n = int(SAMPLE_RATE * duration)
    track = [0.0] * n

    # 定义音符序列 — 空灵悠远
    # (音名, 起始拍, 时长秒, 音量)
    melody = [
        # 第一乐句 — 缓起
        ("C4", 0.0, 3.5, 0.28),
        ("E4", 2.0, 3.0, 0.22),
        ("G4", 4.5, 2.5, 0.25),
        ("A4", 7.0, 3.5, 0.30),
        ("G4", 9.5, 2.0, 0.20),

        # 留白 2秒

        # 第二乐句 — 上行
        ("C4", 13.0, 2.5, 0.25),
        ("D4", 15.0, 2.0, 0.22),
        ("E4", 17.0, 3.0, 0.28),
        ("G4", 19.5, 2.5, 0.25),
        ("C5", 22.0, 4.0, 0.30),

        # 留白

        # 第三乐句 — 下行回落
        ("A4", 27.5, 2.5, 0.25),
        ("G4", 29.5, 2.0, 0.22),
        ("E4", 31.5, 3.0, 0.28),
        ("D4", 34.0, 2.5, 0.22),
        ("C4", 36.5, 4.0, 0.25),

        # 留白

        # 低音点缀
        ("C3", 41.5, 4.0, 0.18),
        ("G3", 44.0, 3.5, 0.15),
        ("C4", 47.0, 3.0, 0.20),
    ]

    for note_name, start_beat, dur, vol in melody:
        freq = PENTATONIC_FREQS[note_name]
        note = guqin_note(freq, dur, volume=vol, vibrato_depth=0.003, vibrato_rate=4.5)
        start_s = int(start_beat * SAMPLE_RATE)
        mix_into(track, note, start_s)

    # 泛音点缀 — 模拟古琴泛音
    harmonics = [
        ("C5", 5.5, 1.5, 0.08),
        ("E5", 11.0, 1.2, 0.06),
        ("G5", 24.5, 1.5, 0.07),
        ("A5", 39.0, 1.0, 0.06),
    ]
    for note_name, start_beat, dur, vol in harmonics:
        freq = PENTATONIC_FREQS[note_name]
        h = karplus_strong(freq, dur, decay=0.998, brightness=0.7)
        env_h = []
        for i in range(len(h)):
            t = i / SAMPLE_RATE
            e = math.exp(-t * 1.5) * min(t / 0.002, 1.0)
            env_h.append(h[i] * e * vol)
        mix_into(track, env_h, int(start_beat * SAMPLE_RATE))

    track = add_reverb(track, delay_ms=100, decay=0.25, repeats=5)

    # 首尾淡入淡出
    fade_in = int(SAMPLE_RATE * 1.5)
    fade_out = int(SAMPLE_RATE * 3.0)
    for i in range(fade_in):
        track[i] *= i / fade_in
    for i in range(fade_out):
        track[-(i + 1)] *= i / fade_out

    write_wav("bgm_menu.wav", track)


def gen_bgm_game():
    """
    对弈BGM — 沉稳内敛
    ~60秒循环，更慢节奏，低音为主，空间感
    模拟静思冥想的氛围
    """
    duration = 65.0
    n = int(SAMPLE_RATE * duration)
    track = [0.0] * n

    # 低音沉吟为主
    melody = [
        # 开篇 — 低沉
        ("C3", 0.0, 4.0, 0.22),
        ("G3", 3.5, 3.5, 0.18),
        ("A3", 7.0, 3.0, 0.20),
        ("G3", 10.5, 4.0, 0.18),

        # 中音点缀
        ("C4", 15.0, 3.0, 0.22),
        ("E4", 18.5, 2.5, 0.18),
        ("D4", 21.0, 3.5, 0.20),

        # 留白

        # 低音沉思
        ("C3", 26.0, 4.5, 0.20),
        ("D3", 30.0, 3.0, 0.16),
        ("E3", 33.0, 3.5, 0.18),
        ("G3", 36.5, 4.0, 0.20),

        # 中高音一闪
        ("A4", 41.0, 2.5, 0.15),
        ("G4", 43.5, 3.0, 0.18),
        ("E4", 46.5, 3.5, 0.20),

        # 回落
        ("C4", 50.5, 3.0, 0.18),
        ("G3", 53.5, 4.0, 0.16),
        ("C3", 57.0, 5.0, 0.20),

        # 尾声
        ("G3", 62.0, 3.0, 0.12),
    ]

    for note_name, start_beat, dur, vol in melody:
        freq = PENTATONIC_FREQS[note_name]
        note = guqin_note(freq, dur, volume=vol, vibrato_depth=0.004, vibrato_rate=3.5)
        start_s = int(start_beat * SAMPLE_RATE)
        mix_into(track, note, start_s)

    # 稀疏泛音
    harmonics = [
        ("C5", 8.0, 1.8, 0.05),
        ("G5", 23.0, 1.2, 0.04),
        ("E5", 40.0, 1.5, 0.05),
        ("A5", 55.0, 1.0, 0.04),
    ]
    for note_name, start_beat, dur, vol in harmonics:
        freq = PENTATONIC_FREQS[note_name]
        h = karplus_strong(freq, dur, decay=0.998, brightness=0.7)
        env_h = []
        for i in range(len(h)):
            t = i / SAMPLE_RATE
            e = math.exp(-t * 1.8) * min(t / 0.002, 1.0)
            env_h.append(h[i] * e * vol)
        mix_into(track, env_h, int(start_beat * SAMPLE_RATE))

    track = add_reverb(track, delay_ms=120, decay=0.28, repeats=5)

    fade_in = int(SAMPLE_RATE * 2.0)
    fade_out = int(SAMPLE_RATE * 3.0)
    for i in range(fade_in):
        track[i] *= i / fade_in
    for i in range(fade_out):
        track[-(i + 1)] *= i / fade_out

    write_wav("bgm_game.wav", track)


def gen_bgm_tense():
    """
    紧张BGM — 读秒/关键时刻
    ~30秒循环，节奏加快，低音脉动 + 高音急促
    """
    duration = 35.0
    n = int(SAMPLE_RATE * duration)
    track = [0.0] * n

    # 低音脉动 — 持续的节奏感
    pulse_notes = ["C3", "C3", "G3", "C3", "C3", "G3", "A3", "G3"]
    pulse_interval = 0.8  # 每拍间隔
    for i, pn in enumerate(pulse_notes * 4):  # 重复4轮
        freq = PENTATONIC_FREQS[pn]
        start = i * pulse_interval
        if start * SAMPLE_RATE >= n:
            break
        note = karplus_strong(freq, 0.6, decay=0.994, brightness=0.4)
        env_note = []
        for j in range(len(note)):
            t = j / SAMPLE_RATE
            e = math.exp(-t * 3.0) * min(t / 0.003, 1.0) * 0.18
            env_note.append(note[j] * e)
        mix_into(track, env_note, int(start * SAMPLE_RATE))

    # 急促高音旋律
    melody = [
        ("E4", 0.5, 0.8, 0.20),
        ("G4", 1.5, 0.6, 0.18),
        ("A4", 2.3, 1.0, 0.22),
        ("G4", 3.8, 0.6, 0.18),
        ("E4", 4.8, 0.8, 0.20),

        ("C4", 6.5, 1.0, 0.22),
        ("D4", 7.8, 0.6, 0.18),
        ("E4", 8.8, 0.8, 0.20),
        ("G4", 10.0, 1.0, 0.22),

        ("A4", 12.0, 0.8, 0.20),
        ("C5", 13.2, 1.0, 0.25),
        ("A4", 14.8, 0.6, 0.18),
        ("G4", 15.8, 1.0, 0.22),

        ("E4", 17.5, 0.8, 0.20),
        ("G4", 18.8, 0.6, 0.18),
        ("A4", 19.8, 1.2, 0.25),

        ("G4", 21.5, 0.8, 0.20),
        ("E4", 22.8, 0.6, 0.18),
        ("D4", 23.8, 1.0, 0.22),
        ("C4", 25.2, 1.2, 0.20),

        ("E4", 27.0, 0.8, 0.18),
        ("G4", 28.2, 1.0, 0.22),
        ("A4", 29.8, 0.8, 0.20),
        ("C5", 31.0, 1.5, 0.25),
        ("A4", 33.0, 1.5, 0.18),
    ]

    for note_name, start_beat, dur, vol in melody:
        freq = PENTATONIC_FREQS[note_name]
        note = guqin_note(freq, dur, volume=vol, vibrato_depth=0.005, vibrato_rate=6.0)
        start_s = int(start_beat * SAMPLE_RATE)
        mix_into(track, note, start_s)

    track = add_reverb(track, delay_ms=60, decay=0.2, repeats=3)

    fade_in = int(SAMPLE_RATE * 0.5)
    fade_out = int(SAMPLE_RATE * 2.0)
    for i in range(fade_in):
        track[i] *= i / fade_in
    for i in range(fade_out):
        track[-(i + 1)] *= i / fade_out

    write_wav("bgm_tense.wav", track)


if __name__ == "__main__":
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    print("Generating guqin-style BGM...")
    gen_bgm_menu()
    gen_bgm_game()
    gen_bgm_tense()
    print("Done!")
