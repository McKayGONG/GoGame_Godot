"""
生成环境音效 (WAV格式) — 用于对话场景背景氛围
- ambient_wind.wav   风声 (带通滤波白噪声, 山水/旅途/书房等)
- ambient_rain.wav   雨声 (白噪声+低通滤波, 战斗/戏剧等)
- ambient_waves.wav  海浪声 (低频正弦波叠加, 海上/日本等)
"""
from __future__ import annotations

import struct
import wave
import math
import random
import os

SAMPLE_RATE = 44100
OUTPUT_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "assets", "audio")


def write_wav(filename, samples, sample_rate=SAMPLE_RATE):
    """写入16bit单声道WAV"""
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    path = os.path.join(OUTPUT_DIR, filename)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        for s in samples:
            s = max(-1.0, min(1.0, s))
            wf.writeframes(struct.pack("<h", int(s * 32767)))
    print(f"  -> {path}")


def gen_ambient_wind():
    """风声 — 带通滤波白噪声 + 缓慢起伏"""
    dur = 15.0  # 15秒循环
    n = int(SAMPLE_RATE * dur)
    samples = []
    # 简易IIR低通+高通模拟带通
    lp_prev = 0.0
    hp_prev = 0.0
    hp_out = 0.0
    random.seed(42)
    for i in range(n):
        t = i / SAMPLE_RATE
        # 白噪声源
        noise = random.uniform(-1, 1)
        # 低通 (截止~800Hz)
        lp_alpha = 0.11
        lp_prev = lp_prev + lp_alpha * (noise - lp_prev)
        # 高通 (截止~100Hz)
        hp_alpha = 0.985
        hp_out = hp_alpha * (hp_out + lp_prev - hp_prev)
        hp_prev = lp_prev
        # 缓慢起伏包络
        env = 0.5 + 0.3 * math.sin(2 * math.pi * 0.15 * t) + 0.2 * math.sin(2 * math.pi * 0.07 * t)
        # 循环淡入淡出 (首尾0.5s)
        fade = 1.0
        if t < 0.5:
            fade = t / 0.5
        elif t > dur - 0.5:
            fade = (dur - t) / 0.5
        samples.append(hp_out * env * fade * 0.35)
    return samples


def gen_ambient_rain():
    """雨声 — 低通滤波白噪声 + 偶尔的滴答"""
    dur = 15.0
    n = int(SAMPLE_RATE * dur)
    samples = []
    lp_prev = 0.0
    random.seed(123)
    for i in range(n):
        t = i / SAMPLE_RATE
        noise = random.uniform(-1, 1)
        # 低通 (截止~2000Hz, 更柔和)
        lp_alpha = 0.22
        lp_prev = lp_prev + lp_alpha * (noise - lp_prev)
        # 雨滴: 随机短脉冲
        drip = 0.0
        if random.random() < 0.0003:
            drip = random.uniform(0.3, 0.6)
        # 缓慢起伏
        env = 0.6 + 0.2 * math.sin(2 * math.pi * 0.1 * t) + 0.15 * math.sin(2 * math.pi * 0.23 * t)
        # 循环淡入淡出
        fade = 1.0
        if t < 0.5:
            fade = t / 0.5
        elif t > dur - 0.5:
            fade = (dur - t) / 0.5
        samples.append((lp_prev * env + drip) * fade * 0.3)
    return samples


def gen_ambient_waves():
    """海浪声 — 多层低频正弦波 + 噪声冲刷"""
    dur = 20.0  # 20秒循环(海浪周期较长)
    n = int(SAMPLE_RATE * dur)
    samples = []
    lp_prev = 0.0
    random.seed(456)
    for i in range(n):
        t = i / SAMPLE_RATE
        # 海浪主节奏: 多个慢正弦叠加
        wave1 = math.sin(2 * math.pi * 0.08 * t)  # ~12.5s 周期
        wave2 = 0.5 * math.sin(2 * math.pi * 0.13 * t + 1.2)  # ~7.7s
        wave3 = 0.3 * math.sin(2 * math.pi * 0.21 * t + 2.5)  # ~4.8s
        wave_env = (wave1 + wave2 + wave3 + 1.8) / 3.6  # 归一化到 0~1 附近
        wave_env = max(0, wave_env)
        # 噪声冲刷 (随海浪起伏)
        noise = random.uniform(-1, 1)
        lp_alpha = 0.15
        lp_prev = lp_prev + lp_alpha * (noise - lp_prev)
        # 混合: 低频隆隆 + 噪声冲刷
        low_rumble = 0.3 * math.sin(2 * math.pi * 50 * t) * wave_env * 0.15
        surf = lp_prev * wave_env
        # 循环淡入淡出
        fade = 1.0
        if t < 1.0:
            fade = t / 1.0
        elif t > dur - 1.0:
            fade = (dur - t) / 1.0
        samples.append((surf * 0.5 + low_rumble) * fade * 0.35)
    return samples


if __name__ == "__main__":
    print("生成环境音效...")

    print("ambient_wind.wav (风声)")
    write_wav("ambient_wind.wav", gen_ambient_wind())

    print("ambient_rain.wav (雨声)")
    write_wav("ambient_rain.wav", gen_ambient_rain())

    print("ambient_waves.wav (海浪)")
    write_wav("ambient_waves.wav", gen_ambient_waves())

    print("完成!")
