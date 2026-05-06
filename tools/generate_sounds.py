"""
生成围棋RPG游戏音效 (WAV格式)
音效列表:
- stone_place.wav   落子声 (石击木板)
- stone_capture.wav 提子声 (清脆扫落)
- timer_tick.wav    读秒滴答
- timer_urgent.wav  紧急读秒
- victory.wav       胜利音效
- defeat.wav        失败音效
- button_click.wav  按钮点击
- pass_move.wav     虚手/Pass声
"""
from __future__ import annotations

import struct
import wave
import math
import random
import os

SAMPLE_RATE = 44100
OUTPUT_DIR = os.path.join(os.path.dirname(__file__), "assets", "audio")


def write_wav(filename, samples, sample_rate=SAMPLE_RATE):
    """写入16bit单声道WAV"""
    path = os.path.join(OUTPUT_DIR, filename)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        for s in samples:
            s = max(-1.0, min(1.0, s))
            wf.writeframes(struct.pack("<h", int(s * 32767)))
    print(f"  -> {path}")


def envelope(t, attack, decay, sustain_level, release, total_dur):
    """ADSR包络"""
    if t < attack:
        return t / attack
    elif t < attack + decay:
        return 1.0 - (1.0 - sustain_level) * (t - attack) / decay
    elif t < total_dur - release:
        return sustain_level
    elif t < total_dur:
        return sustain_level * (total_dur - t) / release
    return 0.0


def gen_stone_place():
    """落子声 — 模拟棋子击打木板的清脆"啪"声"""
    dur = 0.12
    n = int(SAMPLE_RATE * dur)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # 主频: 衰减的中频冲击
        env = math.exp(-t * 45)  # 快速衰减
        # 混合几个频率模拟木板共振
        s = 0.6 * math.sin(2 * math.pi * 420 * t)
        s += 0.3 * math.sin(2 * math.pi * 680 * t)
        s += 0.2 * math.sin(2 * math.pi * 1100 * t)
        # 加一点噪声模拟冲击
        noise = (random.random() * 2 - 1) * math.exp(-t * 80)
        samples.append((s * env + noise * 0.3) * 0.7)
    write_wav("stone_place.wav", samples)


def gen_stone_capture():
    """提子声 — 多颗棋子被拿起的声音"""
    dur = 0.25
    n = int(SAMPLE_RATE * dur)
    samples = []
    # 3个快速连续的小敲击
    clicks = [0.0, 0.05, 0.09]
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for ct in clicks:
            dt = t - ct
            if dt >= 0:
                env = math.exp(-dt * 35)
                freq = 550 + (ct * 800)  # 每个稍高
                s += env * math.sin(2 * math.pi * freq * dt) * 0.35
                s += env * (random.random() * 2 - 1) * 0.08
        samples.append(max(-1.0, min(1.0, s * 0.7)))
    write_wav("stone_capture.wav", samples)


def gen_timer_tick():
    """读秒滴答 — 短促的"滴"声"""
    dur = 0.06
    n = int(SAMPLE_RATE * dur)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 50)
        s = math.sin(2 * math.pi * 800 * t) * env
        samples.append(s * 0.5)
    write_wav("timer_tick.wav", samples)


def gen_timer_urgent():
    """紧急读秒 — 更高更急的"嘀嘀"声"""
    dur = 0.15
    n = int(SAMPLE_RATE * dur)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # 两段急促的高频
        if t < 0.06:
            env = math.exp(-t * 40)
            s = math.sin(2 * math.pi * 1200 * t) * env
        elif t > 0.08 and t < 0.14:
            dt = t - 0.08
            env = math.exp(-dt * 40)
            s = math.sin(2 * math.pi * 1200 * dt) * env
        else:
            s = 0.0
        samples.append(s * 0.6)
    write_wav("timer_urgent.wav", samples)


def gen_victory():
    """胜利音效 — 上升大三和弦琶音"""
    dur = 1.2
    n = int(SAMPLE_RATE * dur)
    samples = []
    # C大三和弦琶音: C4(262) → E4(330) → G4(392) → C5(523)
    notes = [(262, 0.0), (330, 0.15), (392, 0.30), (523, 0.50)]
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for freq, start in notes:
            dt = t - start
            if dt >= 0:
                # 柔和包络
                env = math.exp(-dt * 2.5) * min(dt / 0.02, 1.0)
                s += math.sin(2 * math.pi * freq * dt) * env * 0.3
                s += math.sin(2 * math.pi * freq * 2 * dt) * env * 0.08  # 泛音
        samples.append(max(-1.0, min(1.0, s)))
    write_wav("victory.wav", samples)


def gen_defeat():
    """失败音效 — 下降小调"""
    dur = 1.0
    n = int(SAMPLE_RATE * dur)
    samples = []
    # 下行小三和弦: E4(330) → C4(262) → A3(220) → E3(165)
    notes = [(330, 0.0), (262, 0.18), (220, 0.36), (165, 0.55)]
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for freq, start in notes:
            dt = t - start
            if dt >= 0:
                env = math.exp(-dt * 3.0) * min(dt / 0.02, 1.0)
                s += math.sin(2 * math.pi * freq * dt) * env * 0.3
                s += math.sin(2 * math.pi * freq * 2 * dt) * env * 0.06
        samples.append(max(-1.0, min(1.0, s)))
    write_wav("defeat.wav", samples)


def gen_button_click():
    """按钮点击 — 极短的"咔"声"""
    dur = 0.04
    n = int(SAMPLE_RATE * dur)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 80)
        s = math.sin(2 * math.pi * 600 * t) * env
        s += (random.random() * 2 - 1) * env * 0.2
        samples.append(s * 0.4)
    write_wav("button_click.wav", samples)


def gen_pass_move():
    """虚手声 — 柔和的"嗒"声"""
    dur = 0.08
    n = int(SAMPLE_RATE * dur)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 40)
        s = math.sin(2 * math.pi * 350 * t) * env * 0.5
        s += math.sin(2 * math.pi * 500 * t) * env * 0.3
        samples.append(s * 0.5)
    write_wav("pass_move.wav", samples)


if __name__ == "__main__":
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    print("Generating game sound effects...")
    gen_stone_place()
    gen_stone_capture()
    gen_timer_tick()
    gen_timer_urgent()
    gen_victory()
    gen_defeat()
    gen_button_click()
    gen_pass_move()
    print("Done! All sounds saved to:", OUTPUT_DIR)
