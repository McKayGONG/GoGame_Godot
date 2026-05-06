"""Convert 血泪篇 (Blood and Tears) 101weiqi coordinate data to GDScript arrays."""
from __future__ import annotations
import sys, os
sys.stdout.reconfigure(encoding='utf-8')

# 10 games from 101weiqi.com /book/xuelei/
# Handicap: 3 stones at dd(3,3), jj(9,9), pp(15,15)
# White (黄龙士) moves first

games_raw = [
    # Game 1 (17814) - 251 moves
    ["eq", "co", "eo", "cl", "nq", "qm", "qk", "qe", "oc", "qc", "oe", "mc", "kc", "ic", "ld", "md", "me", "mb", "qb", "pc", "pd", "qd", "pb", "kb", "qh", "rb", "ra", "sb", "rf", "qg", "jb", "le", "jc", "ob", "nb", "oa", "na", "ne", "mf", "nf", "of", "nd", "od", "og", "pf", "qf", "pg", "rg", "oh", "ng", "ke", "ib", "ia", "ha", "ja", "gc", "nh", "mg", "lf", "lg", "kg", "jf", "kf", "li", "cf", "pi", "ph", "lq", "no", "lo", "jq", "jo", "kn", "ko", "mm", "pr", "or", "qo", "qr", "ps", "lr", "mr", "mq", "kr", "lp", "kq", "kp", "jp", "mp", "hq", "jr", "ls", "js", "ks", "pq", "pk", "qj", "nn", "ns", "nr", "oq", "iq", "mn", "mo", "on", "nm", "nl", "om", "pm", "ol", "pl", "ok", "oo", "nj", "pj", "mi", "cq", "ce", "be", "bd", "bf", "ci", "ef", "ec", "ei", "bq", "cn", "bn", "cp", "do", "bp", "en", "bo", "cm", "fn", "fo", "ep", "fm", "gn", "go", "em", "dn", "gm", "fl", "ho", "gp", "gl", "pn", "ql", "op", "np", "gk", "fk", "el", "ek", "dl", "hk", "gj", "hj", "gi", "hi", "gh", "hh", "gg", "ni", "ml", "ll", "mk", "ch", "di", "dh", "bh", "lk", "lj", "jh", "il", "hl", "ge", "de", "cd", "fe", "dg", "gd", "ff", "jn", "in", "he", "gf", "fd", "ee", "ed", "hd", "ip", "io", "im", "jm", "hn", "hm", "id", "im", "eg", "hc", "hf", "fc", "ee", "cg", "eh", "bg", "df", "qq", "rq", "rp", "qp", "nc", "pa", "qq", "oj", "nk", "qp", "hg", "ig", "qq", "os", "rr", "qp", "ie", "if", "qq", "qs", "ir", "qp", "dk", "fj", "qq", "sq", "sp", "qp", "ih", "ii", "qq", "ms", "is", "qp", "fi", "ej", "qq", "po", "sr", "qn", "rn", "rm"],
    # Game 2 (16743) - 214 moves
    ["qf", "ec", "of", "mc", "qp", "kq", "fq", "gp", "fp", "fo", "eo", "ep", "go", "fn", "hp", "gn", "ho", "fr", "gr", "eq", "gq", "nq", "cl", "ci", "dn", "cn", "co", "do", "bn", "en", "cm", "cd", "cq", "cp", "bp", "dm", "dl", "cn", "bo", "el", "ek", "fk", "fl", "em", "ej", "gk", "kc", "ne", "ce", "bd", "ee", "be", "cf", "cg", "dg", "dh", "bg", "ch", "bf", "fh", "fj", "gj", "gi", "fi", "bj", "bi", "hi", "ik", "gl", "hl", "gg", "cj", "ck", "gh", "hh", "hg", "hf", "ig", "ji", "ff", "gf", "fg", "fe", "ge", "he", "gd", "hd", "fd", "ei", "eh", "ak", "hc", "ic", "dd", "de", "bh", "jg", "ef", "qc", "pc", "qd", "pe", "pf", "qe", "re", "qb", "rb", "rc", "rd", "ra", "sb", "ob", "ij", "hk", "kj", "jk", "er", "dr", "fs", "qm", "dq", "qr", "op", "np", "pn", "qn", "qj", "po", "oo", "pp", "oq", "pq", "or", "lo", "om", "pm", "on", "pk", "lm", "km", "kl", "jm", "ln", "kn", "lp", "kp", "mo", "ko", "pj", "ki", "if", "ol", "lj", "ib", "hb", "gc", "jb", "mg", "oe", "nd", "nf", "mf", "le", "me", "dn", "eo", "qk", "nl", "ml", "mk", "lk", "mp", "nm", "jh", "ih", "oh", "rl", "rm", "qo", "ro", "ok", "pl", "in", "im", "mr", "no", "mn", "nr", "ns", "lr", "hn", "hm", "jr", "mq", "qs", "qq", "rs", "rr", "ms", "jq", "ir", "ps", "ga", "fb", "kh", "qh", "ph", "pi", "pg", "oj", "qi", "oi", "mj", "nk"],
    # Game 3 (70291) - 182 moves (Chen Zuode commentary)
    ["qf", "ec", "of", "mc", "pp", "kq", "fq", "qn", "mq", "nq", "np", "mr", "oq", "nr", "mp", "or", "qq", "iq", "fo", "cm", "qk", "oo", "op", "pk", "ql", "om", "pj", "oj", "pm", "pg", "pf", "pl", "qm", "pn", "pi", "oi", "ph", "nl", "nn", "on", "kc", "re", "oc", "od", "nc", "nd", "mb", "pc", "pb", "qb", "ob", "rf", "rg", "rh", "qg", "pa", "md", "me", "lc", "cd", "ck", "pr", "ll", "lm", "mm", "ln", "ml", "no", "mo", "mn", "nm", "mj", "kl", "ko", "jp", "kp", "rn", "ro", "qo", "mk", "rp", "il", "jk", "ij", "kj", "ki", "ik", "hk", "kn", "lo", "jl", "hm", "in", "jo", "dn", "cn", "jn", "go", "hp", "ho", "hn", "gn", "gm", "km", "jm", "lj", "io", "gp", "gq", "ip", "fn", "hq", "fp", "hp", "cq", "bk", "bj", "bl", "cj", "bp", "cf", "hc", "dc", "db", "ed", "eb", "bq", "cp", "dq", "bn", "dd", "cc", "ce", "ef", "gd", "gi", "sf", "rc", "gh", "fi", "gc", "gb", "hd", "fc", "fd", "ic", "fh", "hh", "ei", "hg", "ff", "ej", "eh", "be", "bf", "bd", "do", "ap", "gl", "hl", "fj", "gj", "fk", "dl", "aj", "ek", "el", "em", "fm", "fl", "qe", "qd", "el", "rm", "so", "fl", "po", "ol", "el", "am", "se", "rd"],
    # Game 4 (70292) - 231 moves (Chen Zuode commentary)
    ["pq", "kq", "fq", "cm", "ck", "ce", "dc", "ch", "cd", "de", "gc", "hq", "fo", "eq", "er", "dr", "fr", "ho", "hr", "iq", "cr", "ds", "dn", "co", "cn", "bn", "do", "cp", "ep", "dq", "dm", "cl", "dl", "dk", "bk", "bl", "ci", "bi", "dj", "ek", "dh", "cg", "al", "bm", "fj", "bj", "cj", "ej", "ei", "fk", "gj", "gk", "hk", "gm", "fm", "gl", "hj", "gn", "fn", "gp", "fp", "fh", "fi", "lc", "qf", "qh", "of", "oh", "qj", "oj", "qm", "ic", "qd", "pc", "rh", "rg", "qg", "pg", "qi", "ph", "rf", "pf", "mq", "qo", "qp", "ri", "sg", "rp", "rq", "pp", "qq", "ql", "pm", "pl", "om", "rm", "rn", "rl", "rj", "ro", "qn", "po", "ol", "pk", "no", "sn", "pe", "oe", "qe", "np", "mp", "oq", "or", "mo", "nn", "lo", "lk", "mk", "ll", "lj", "mj", "mi", "kj", "nj", "li", "ki", "mj", "ir", "lj", "gr", "ne", "nl", "ok", "nr", "nq", "op", "mr", "nm", "on", "mm", "nk", "ml", "mn", "lm", "ln", "km", "kn", "lh", "ni", "mh", "pj", "oi", "ji", "kh", "jk", "od", "jm", "jf", "ng", "nh", "mc", "mb", "lb", "kc", "nb", "md", "ma", "nd", "hb", "ib", "pb", "qc", "nc", "fb", "fc", "eb", "ec", "gb", "hc", "ha", "db", "be", "bd", "ad", "ac", "ae", "bb", "dg", "ie", "je", "id", "jd", "qb", "rb", "rd", "qa", "ob", "rc", "kr", "jr", "lq", "ks", "lr", "jo", "in", "io", "ff", "kp", "eg", "ef", "fg", "fe", "jh", "gh", "eh", "if", "hg", "hf", "gf", "hd", "ge", "he", "aj", "bh", "am", "an", "ak", "ai", "di", "bp", "kb"],
    # Game 5 (17818) - 156 moves
    ["fq", "oq", "qi", "qk", "qf", "re", "rf", "qe", "of", "mc", "qm", "pj", "qp", "qq", "rq", "qr", "pp", "op", "ql", "rk", "lq", "po", "pn", "qo", "ro", "pq", "rp", "oo", "ol", "pi", "mn", "mr", "mq", "lr", "kr", "nr", "rr", "qn", "rn", "om", "nl", "kq", "jr", "kp", "ni", "pg", "pf", "nh", "oh", "oi", "mh", "ng", "mi", "og", "qh", "ph", "ne", "nd", "me", "ri", "rh", "ok", "nk", "mg", "lg", "lf", "mf", "kg", "lh", "si", "lo", "iq", "ir", "hq", "hr", "nm", "mm", "no", "rl", "sk", "lp", "pk", "pm", "ls", "kf", "le", "md", "nc", "kd", "gq", "gr", "fp", "jq", "jp", "gp", "go", "ip", "hp", "io", "hn", "eq", "in", "jo", "ep", "cj", "kc", "ld", "jc", "dd", "ch", "cm", "bn", "cf", "fc", "ej", "bf", "be", "df", "cg", "bg", "ce", "ci", "eh", "dj", "di", "dk", "ck", "dh", "ei", "dg", "el", "ed", "de", "ee", "db", "je", "jd", "id", "ie", "fk", "ek", "dr", "hd", "ic", "ef", "eg", "ff", "fg", "gf", "he", "if", "gi", "gj", "gg", "hf", "hj"],
    # Game 6 (17819) - 290 moves
    ["cd", "qo", "fq", "cm", "jq", "qj", "nc", "oc", "nd", "kc", "qh", "qf", "oh", "oe", "kd", "jd", "lc", "ke", "ld", "jc", "nf", "ne", "mf", "fc", "ql", "pk", "pl", "me", "le", "lf", "kf", "lg", "je", "nk", "ol", "ok", "oo", "pq", "pp", "qq", "qp", "rp", "oq", "or", "nr", "nq", "op", "mr", "pr", "ns", "rq", "qr", "rr", "ps", "ro", "mh", "ck", "rk", "qe", "qd", "re", "rf", "ob", "pb", "qb", "rd", "kh", "lj", "lh", "mg", "kg", "li", "hc", "hd", "gd", "gc", "id", "ic", "he", "hb", "fd", "hd", "mi", "ng", "hc", "ed", "ec", "hd", "mj", "mk", "hc", "rn", "sp", "hd", "kj", "ki", "hc", "dc", "eb", "hd", "of", "og", "hc", "dd", "gb", "hd", "pf", "pg", "hc", "fp", "fb", "gq", "cc", "mo", "eq", "gp", "dq", "cq", "cr", "ep", "gr", "hr", "fr", "rl", "mn", "no", "qn", "br", "bq", "cp", "ar", "gs", "bs", "ce", "be", "bf", "cf", "cg", "de", "df", "hq", "iq", "hp", "ip", "ho", "jr", "io", "ln", "jp", "ir", "lm", "km", "kn", "lo", "jm", "kl", "ko", "kq", "jl", "hj", "kk", "ll", "jk", "ji", "gk", "hk", "gl", "dk", "dj", "ek", "ij", "ii", "hi", "cj", "lk", "gi", "hh", "gj", "ml", "ci", "dg", "ce", "ik", "ni", "cf", "ef", "ch", "ce", "cl", "ee", "bg", "cf", "bi", "dh", "bj", "di", "dm", "dl", "bm", "cn", "bn", "em", "db", "nb", "fj", "bh", "dn", "co", "ej", "en", "fk", "do", "bo", "bp", "ap", "hl", "gn", "gh", "hm", "fn", "kp", "lq", "eh", "gg", "eg", "gf", "ei", "ch", "mb", "qm", "na", "pn", "on", "pa", "od", "pc", "bd", "nn", "nm", "rs", "hs", "oa", "fs", "nb", "md", "pe", "ob", "ai", "bk", "nb", "ma", "ih", "hg", "ig", "hf", "if", "ie", "mm", "nl", "sr", "lp", "mq", "sn", "sm", "pm", "so", "fe", "ff", "sn", "fm", "gm", "so", "go", "fo", "sn", "bb", "cb", "so", "af", "ag", "sn", "rm", "ae", "mn", "aj", "ah", "fl", "el", "il", "jf"],
    # Game 7 (17820) - moves
    ["dq", "oc", "fc", "jc", "fe", "cg", "qe", "oe", "qc", "qb", "rb", "pc", "qd", "qj", "nq", "iq", "no", "qm", "ci", "lq", "lo", "pr", "or", "oq", "nr", "oo", "qr", "qs", "gq", "nn", "mn", "mm", "np", "nm", "lm", "kn", "ln", "kp", "jn", "ko", "km", "jm", "in", "jl", "ip", "hq", "hp", "jq", "lk", "gr", "fq", "ck", "fr", "gs", "ei", "ek", "eg", "cd", "db", "ef", "ff", "dg", "dh", "fg", "eh", "bh", "bi", "ee", "gg", "cn", "bf", "bg", "fk", "fl", "gk", "ej", "gl", "fj", "gj", "fi", "fh", "gi", "hi", "hh", "ii", "jh", "ji", "ki", "kj", "ih", "jk", "ik", "ij", "gm", "fm", "el", "hm", "gn", "fn", "li", "nk", "cb", "df", "de", "dc", "cc", "cf", "be", "je", "gd", "fd", "ie", "if", "jf", "id", "ke", "he", "kd", "jg", "kf", "ns", "lr", "ps", "os", "fs", "hr", "ps", "hl", "hj", "os", "rs", "pq", "ps", "rq", "gh", "fo", "go", "en", "hn", "bq", "ai", "af", "bl", "cl", "qh", "qi", "ph", "kg", "bm", "bn", "pb", "ob", "qa", "rh", "rg", "ri", "of", "nf", "pk", "ql", "qq", "qp", "rr", "rp", "cm", "dm", "bk", "cq", "do", "dn", "ib", "ic", "hc", "jb", "oa", "nb", "ng", "pf", "og", "pe", "qg", "mg", "mh", "mf", "gb", "da", "cr", "br", "dr", "eo", "cp", "bp", "bs", "em", "ja", "ka", "ia", "jd", "ig", "ie", "hd", "eb", "ec", "ni", "mi", "mj", "nh", "nj", "mk", "lj"],
    # Game 8 (17821) - moves
    ["dc", "oq", "fq", "cm", "jq", "ic", "nc", "ce", "gc", "cc", "cb", "bc", "dd", "eb", "db", "gb", "fc", "fb", "ch", "de", "fe", "dh", "dg", "cg", "di", "eh", "bg", "cf", "ci", "ef", "fg", "eg", "cd", "bd", "bf", "be", "hc", "hb", "id", "jc", "jd", "kd", "ne", "lc", "kb", "kc", "jf", "ke", "pf", "hf", "if", "he", "ff", "hg", "hd", "ck", "dk", "ei", "ej", "gi", "fj", "gh", "jh", "gj", "lf", "kf", "kg", "lg", "lh", "mg", "mh", "ng", "qc", "nh", "kj", "ph", "lb", "jb", "mc", "cj", "dj", "fp", "me", "ka", "nb", "la", "mb", "ea", "gp", "go", "ep", "fo", "eo", "eq", "dq", "er", "en", "gq", "cp", "do", "dn", "co", "cn", "bo", "bn", "bp", "ji", "lq", "qk", "qd", "qf", "pc", "rc", "rd", "pb", "qg", "rg", "rh", "rf", "mj", "qi", "qh", "qn", "of", "oe", "pe", "sd", "se", "sc", "qp", "oj", "re", "oc", "pg", "sf", "nj", "oi", "ni", "pp", "pq", "rp", "ig", "jg", "qo", "ro", "pn", "po", "qq", "pm", "kk", "jk", "lk", "ij", "on", "om", "qm", "rn", "nm", "nn", "oo", "ql", "km", "jm", "jn", "im", "ge", "kn", "ln", "ko", "io", "no", "op", "lm", "kl", "mp", "mm", "mq", "mr", "lr", "kr", "kq", "ls", "lp", "lr", "jo", "in", "mn", "lo", "mo", "ln", "ip", "jr", "gr", "hp", "fr", "hr", "dr", "cq", "es", "cr", "cs", "br", "fd", "bb", "ba", "ab", "lo", "ol", "pl", "ll", "ml", "ln", "ja", "ia", "lm", "nl", "nk", "ln", "iq", "hq", "lm", "mk", "ok", "ln", "fi", "fh", "lm", "ml", "rq", "rr", "sr", "qr", "oh", "og", "ri", "sh", "od", "ln", "si", "gs", "gl", "lm"],
    # Game 9 (17801) - 211 moves
    ["cf", "co", "eq", "oc", "fc", "ee", "ic", "ci", "ef", "ff", "eg", "fd", "ec", "ce", "df", "dc", "gd", "ge", "ed", "de", "fe", "bf", "bg", "fd", "be", "bd", "af", "fe", "ck", "cj", "bk", "ej", "dk", "fh", "ek", "bh", "fg", "gg", "eh", "ei", "fi", "gh", "fj", "cg", "ad", "ac", "ah", "ae", "bf", "ai", "bj", "ag", "ad", "kc", "hd", "ae", "dj", "di", "bi", "hb", "jc", "kb", "gb", "cq", "eo", "jq", "nq", "qm", "qe", "qc", "oe", "qg", "nc", "nb", "qi", "ph", "ql", "rl", "qk", "pm", "ol", "oj", "ok", "nj", "qq", "pq", "pr", "or", "qr", "oq", "ro", "np", "rn", "rm", "pi", "oi", "od", "pc", "mc", "mb", "kd", "ld", "lc", "ke", "jd", "me", "rg", "rf", "pg", "qh", "oh", "re", "mp", "mo", "no", "nn", "oo", "po", "mn", "lo", "on", "om", "nm", "op", "nh", "mk", "ml", "nd", "lf", "le", "mf", "jo", "kl", "kk", "jl", "nk", "nl", "kf", "kg", "lg", "lh", "mg", "nf", "kh", "lj", "lk", "jg", "jh", "ki", "ji", "jf", "mh", "mi", "li", "je", "lb", "lh", "dh", "ad", "li", "iq", "ip", "hq", "lh", "cr", "dr", "dq", "br", "cp", "bq", "jr", "kq", "er", "bp", "ds", "bm", "kn", "kr", "rh", "qf", "ko", "lp", "kp", "jp", "db", "cb", "eb", "ae", "ah", "jb", "ib", "hp", "hj", "bb", "dm", "dp", "do", "hl", "bs", "ao", "cn", "bn", "ep", "cp", "ln", "mq", "ik", "rj", "ri", "rk", "ir"],
    # Game 10 (17822) - moves
    ["qf", "qo", "oq", "ec", "of", "mc", "ql", "qq", "oo", "jq", "fq", "mq", "mo", "cm", "kc", "me", "hc", "cd", "cf", "ch", "ir", "iq", "jr", "hq", "hr", "gq", "gr", "fp", "eq", "ep", "kq", "pr", "or", "kp", "lp", "lq", "kr", "ko", "io", "mn", "ln", "lo", "mp", "lm", "kn", "jp", "km", "im", "kl", "il", "gp", "hp", "cl", "bm", "dm", "dl", "cn", "bn", "co", "cp", "bo", "dn", "em", "ck", "el", "dk", "bp", "cr", "go", "ho", "hn", "en", "gm", "ib", "ic", "jb", "kb", "hb", "ld", "md", "gc", "gb", "fc", "fb", "ed", "dd", "dc", "eb", "ee", "df", "qc", "pc", "qd", "pe", "pf", "qe", "re", "qb", "rb", "rc", "rd", "ra", "sc", "ob", "ek", "gl", "fm", "ge", "he", "hf", "gf", "ie", "fd", "hd", "jc", "de", "ff", "kf", "hg", "ig", "ih", "hh", "gg", "jh", "ii", "ji", "jg", "if", "hi", "gi", "gh", "mi", "lf", "lg", "ke", "jf", "hk", "oi", "ci", "di", "dh", "cg", "dj", "cj", "ei", "bi", "dg", "di", "cc", "bf", "ci", "ce", "rr", "rm", "rl", "qr", "rn", "ro", "ik", "qi", "qn", "rg", "rf", "pn", "pm", "sn", "qm", "po", "on", "np", "no", "op", "nq", "pp", "mr", "ef", "fe", "di", "rq", "rp", "ci", "om", "lr", "fo", "gn", "di", "bq", "br", "ci", "jk", "jl", "di", "dr", "cq", "ci", "ol", "pj", "pi", "nk", "ok", "rj", "mk", "ri", "di", "bd", "cb", "ci", "qg", "be", "di", "eg", "cf", "ci", "bh", "rh", "ng", "qh", "pg", "og", "ph", "sg", "ml", "nh", "oh", "mg", "nf", "mf", "ne", "le", "mh", "oj", "nj", "qj", "ni"],
]

def pos_to_rowcol(pos_str):
    """Convert 101weiqi 2-letter position to [row, col]"""
    col = ord(pos_str[0]) - ord('a')
    row = ord(pos_str[1]) - ord('a')
    return row, col

def convert_game(moves, game_num):
    """Convert a game's moves to GDScript array format.
    In handicap game, White moves first."""
    result = []
    for i, pos in enumerate(moves):
        row, col = pos_to_rowcol(pos)
        # White (黄龙士) = 2, Black (徐星友) = 1
        color = 2 if i % 2 == 0 else 1
        result.append(f"[{row},{col},{color}]")
    return result

# Generate GDScript output
print("# 血泪篇 十番棋 棋谱数据")
print("# 黄龙士(白) 让三子 vs 徐星友(黑)")
print("# 让子: (3,3), (9,9), (15,15)")
print("# 数据来源: 101weiqi.com /book/xuelei/")
print()
print("static func _xuelei_games():")
print("\treturn [")

for i, game_moves in enumerate(games_raw):
    total = len(game_moves)
    takeover = min(80, total - 20)  # Take over around move 80, leave at least 20 for playing
    if total < 100:
        takeover = max(40, total - 30)

    print(f"\t\t{{")
    print(f'\t\t\t"number": {i+1},')
    print(f'\t\t\t"title": "血泪篇 · 第{i+1}局",')
    print(f'\t\t\t"takeover_move": {takeover},')
    print(f'\t\t\t"total_moves": {total},')
    print(f'\t\t\t"moves": [')

    converted = convert_game(game_moves, i+1)
    # Print in rows of 10
    for j in range(0, len(converted), 10):
        chunk = converted[j:j+10]
        line = ", ".join(chunk)
        comma = "," if j + 10 < len(converted) else ""
        print(f"\t\t\t\t{line}{comma}")

    print(f'\t\t\t],')
    comma = "," if i < len(games_raw) - 1 else ""
    print(f"\t\t}}{comma}")

print("\t]")
