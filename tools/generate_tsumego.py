"""
从 sanderland/tsumego 项目生成棋力塔死活题+手筋题JSON。
数据源: https://github.com/sanderland/tsumego (MIT License)
共 12000+ 题，组织为5座塔。

运行: python -X utf8 generate_tsumego.py
输出: data/tsumego.json
"""
from __future__ import annotations
import json, os, glob

SRC_BASE = r"C:\Users\ykgong\PhD\FightForIt\sanderland_tsumego\problems"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "tsumego.json")


def sgf_coord_to_rc(coord):
    """SGF坐标 'ba' -> (row=0, col=1). 第一字符=列, 第二字符=行"""
    col = ord(coord[0]) - ord('a')
    row = ord(coord[1]) - ord('a')
    return row, col


def determine_board_size(stones, answer_rc):
    """根据棋子和答案坐标确定最小棋盘: 9/13/19"""
    all_coords = [(s[0], s[1]) for s in stones]
    if answer_rc:
        all_coords.append(answer_rc)
    if not all_coords:
        return 9
    max_r = max(c[0] for c in all_coords)
    max_c = max(c[1] for c in all_coords)
    if max_r < 9 and max_c < 9:
        return 9
    elif max_r < 13 and max_c < 13:
        return 13
    else:
        return 19


def load_problem(filepath):
    """读取一个 sanderland JSON 文件，返回标准化题目 dict 或 None"""
    try:
        with open(filepath, "r", encoding="utf-8") as f:
            d = json.load(f)
    except Exception:
        return None

    # 解析棋子
    stones = []
    for coord in d.get("AB", []):
        if len(coord) == 2:
            r, c = sgf_coord_to_rc(coord)
            stones.append([r, c, 1])  # 黑
    for coord in d.get("AW", []):
        if len(coord) == 2:
            r, c = sgf_coord_to_rc(coord)
            stones.append([r, c, 2])  # 白

    # 解析正解
    sol = d.get("SOL", [])
    if not sol:
        return None
    first_move = sol[0]
    if len(first_move) < 2:
        return None

    fp_str = first_move[0]  # "B" or "W"
    first_player = 1 if fp_str == "B" else 2
    answer_coord = first_move[1]
    if len(answer_coord) != 2:
        return None

    ans_r, ans_c = sgf_coord_to_rc(answer_coord)
    answer = [ans_r, ans_c]

    # 多正解: 检查所有 SOL 条目中标记为 Correct 的
    answers = []
    for s in sol:
        if len(s) >= 3 and "Correct" in s[2] and len(s[1]) == 2:
            r, c = sgf_coord_to_rc(s[1])
            if [r, c] not in answers:
                answers.append([r, c])
    if not answers:
        answers = [answer]

    board_size = determine_board_size(stones, (ans_r, ans_c))

    # 过滤超出棋盘范围的答案
    answers = [[r, c] for r, c in answers if 0 <= r < board_size and 0 <= c < board_size]
    if not answers:
        return None  # 无有效答案，跳过此题
    hint = "黑先" if first_player == 1 else "白先"

    return {
        "stones": stones,
        "answers": answers,
        "answer": answers[0],
        "first_player": first_player,
        "board_size": board_size,
        "hint": hint,
    }


# ============================================================
# 塔定义: (tower_key, tower_name, difficulty, points_per_floor,
#           [(tier_dir, subcollection_glob), ...])
# ============================================================
TOWERS = [
    ("tsumego_beginner", "死活·入门", 1, 10, [
        ("1a. Tsumego Beginner", "*"),
    ]),
    ("tsumego_intermediate", "死活·进阶", 2, 15, [
        ("1b. Tsumego Intermediate", "*"),
    ]),
    ("tsumego_advanced", "死活·高段", 3, 20, [
        ("1c. Tsumego Advanced", "*"),
        ("1d. Hashimoto Utaro Tsumego", "*"),
    ]),
    ("tesuji", "手筋", 2, 15, [
        ("2a. Tesuji", "*"),
        ("2b. Lee Changho Tesuji", "*"),
    ]),
    ("tesuji_encyclopedia", "手筋百科", 3, 20, [
        ("2c. Great Tesuji Encyclopedia", "*"),
    ]),
]


# ============================================================
# 主流程
# ============================================================
ALL = []
tower_stats = {}
global_id = 0

for tower_key, tower_name, diff, pts, tier_specs in TOWERS:
    tower_problems = []
    for tier_dir, coll_glob in tier_specs:
        tier_path = os.path.join(SRC_BASE, tier_dir)
        if not os.path.isdir(tier_path):
            print(f"  警告: 目录不存在 {tier_dir}")
            continue
        # 遍历子集
        for coll_dir in sorted(os.listdir(tier_path)):
            coll_path = os.path.join(tier_path, coll_dir)
            if not os.path.isdir(coll_path):
                continue
            # 读取所有 JSON
            json_files = sorted(
                [f for f in os.listdir(coll_path) if f.endswith(".json")]
            )
            for jf in json_files:
                prob = load_problem(os.path.join(coll_path, jf))
                if prob is None:
                    continue
                prob["title"] = f"{tower_name}·第{len(tower_problems)+1}层"
                prob["category"] = "tsumego" if diff <= 3 and "手筋" not in tower_name else "tesuji"
                prob["difficulty"] = diff
                prob["points"] = pts
                prob["tower"] = tower_key
                tower_problems.append(prob)

    # 统计
    b_count = sum(1 for p in tower_problems if p["first_player"] == 1)
    w_count = sum(1 for p in tower_problems if p["first_player"] == 2)
    b9 = sum(1 for p in tower_problems if p["board_size"] == 9)
    b13 = sum(1 for p in tower_problems if p["board_size"] == 13)
    b19 = sum(1 for p in tower_problems if p["board_size"] == 19)
    tower_stats[tower_name] = {
        "total": len(tower_problems),
        "black": b_count, "white": w_count,
        "b9": b9, "b13": b13, "b19": b19,
    }

    ALL.extend(tower_problems)

# 重编号
for i, p in enumerate(ALL):
    p["id"] = i + 1

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8") as f:
    json.dump(ALL, f, ensure_ascii=False, indent=1)

total = len(ALL)
multi_ans = sum(1 for p in ALL if len(p["answers"]) > 1)
print("=== 棋力塔数据 ===")
print(f"数据源: sanderland/tsumego (MIT License)")
print()
for name, s in tower_stats.items():
    print(f"  {name}: {s['total']}题 (黑先{s['black']}/白先{s['white']}) "
          f"[9路{s['b9']} 13路{s['b13']} 19路{s['b19']}]")
print()
print(f"总计: {total} 题  多正解: {multi_ans}")
print(f"输出: {OUT}")
