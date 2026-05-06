"""Validate tsumego.json for data integrity issues that could cause Godot runtime errors."""
from __future__ import annotations
import json
import sys

REQUIRED_KEYS = {"stones", "answers", "answer", "first_player", "board_size", "hint", "tower"}
VALID_BOARD_SIZES = {9, 13, 19}
VALID_COLORS = {1, 2}
VALID_FIRST_PLAYER = {1, 2}


def main():
    with open("data/tsumego.json", "r", encoding="utf-8") as f:
        data = json.load(f)

    print(f"Total problems: {len(data)}")
    print("=" * 70)

    issues_found = 0

    for i, problem in enumerate(data):
        problem_id = problem.get("id", f"index={i}")
        title = problem.get("title", "???")
        prefix = f"Problem #{problem_id} ({title})"

        # Check 4: Missing keys
        missing = REQUIRED_KEYS - set(problem.keys())
        if missing:
            print(f"[MISSING KEYS] {prefix}: missing {missing}")
            issues_found += 1

        board_size = problem.get("board_size")

        # Check 5: Invalid board_size
        if board_size not in VALID_BOARD_SIZES:
            print(f"[BAD BOARD_SIZE] {prefix}: board_size={board_size}")
            issues_found += 1

        # Check 6: Invalid first_player
        fp = problem.get("first_player")
        if fp not in VALID_FIRST_PLAYER:
            print(f"[BAD FIRST_PLAYER] {prefix}: first_player={fp}")
            issues_found += 1

        stones = problem.get("stones", [])

        # Check 3: Empty stones array
        if not stones:
            print(f"[EMPTY STONES] {prefix}: stones array is empty")
            issues_found += 1

        if board_size and isinstance(board_size, int):
            max_coord = board_size - 1
            for si, stone in enumerate(stones):
                if len(stone) != 3:
                    print(f"[BAD STONE FORMAT] {prefix}: stone[{si}]={stone} (expected [row,col,color])")
                    issues_found += 1
                    continue

                row, col, color = stone

                # Check 1: Coordinates outside board_size range
                if row < 0 or row > max_coord:
                    print(f"[OUT OF BOUNDS] {prefix}: stone[{si}] row={row} outside 0-{max_coord}")
                    issues_found += 1
                if col < 0 or col > max_coord:
                    print(f"[OUT OF BOUNDS] {prefix}: stone[{si}] col={col} outside 0-{max_coord}")
                    issues_found += 1

                # Check 2: Invalid color
                if color not in VALID_COLORS:
                    print(f"[BAD COLOR] {prefix}: stone[{si}] color={color}")
                    issues_found += 1

        # Check 7: Empty answers array
        answers = problem.get("answers", [])
        if not answers:
            print(f"[EMPTY ANSWERS] {prefix}: answers array is empty")
            issues_found += 1

        # Also check answer coordinates are within board range
        answer = problem.get("answer")
        if answer and board_size and isinstance(board_size, int):
            max_coord = board_size - 1
            if len(answer) >= 2:
                ar, ac = answer[0], answer[1]
                if ar < 0 or ar > max_coord:
                    print(f"[ANSWER OUT OF BOUNDS] {prefix}: answer row={ar} outside 0-{max_coord}")
                    issues_found += 1
                if ac < 0 or ac > max_coord:
                    print(f"[ANSWER OUT OF BOUNDS] {prefix}: answer col={ac} outside 0-{max_coord}")
                    issues_found += 1

        # Check answers entries too
        for ai, ans in enumerate(answers):
            if board_size and isinstance(board_size, int) and len(ans) >= 2:
                max_coord = board_size - 1
                ar, ac = ans[0], ans[1]
                if ar < 0 or ar > max_coord:
                    print(f"[ANSWERS[{ai}] OUT OF BOUNDS] {prefix}: row={ar} outside 0-{max_coord}")
                    issues_found += 1
                if ac < 0 or ac > max_coord:
                    print(f"[ANSWERS[{ai}] OUT OF BOUNDS] {prefix}: col={ac} outside 0-{max_coord}")
                    issues_found += 1

    print("=" * 70)
    if issues_found == 0:
        print("No issues found. All problems pass validation.")
    else:
        print(f"Total issues found: {issues_found}")

    return 1 if issues_found else 0


if __name__ == "__main__":
    sys.exit(main())
