"""Read-only check for one G27 delivery table. Never echo submitted values."""
import argparse
from pathlib import Path
import re


def schema():
    source = Path(__file__).resolve().parents[1] / "docs/security/敏感資料與稽核復原.md"
    block = source.read_text(encoding="utf-8").split("\n## 手動交付範本\n", 1)[1].split("\n## ", 1)[0]
    rows = [line.strip("|").split("|") for line in block.splitlines() if line.startswith("|")]
    fields = {key.strip(): value.strip() for key, value in rows[2:]}
    if len(fields) != 12 or len(rows) != 14:
        raise ValueError("invalid template")
    return fields


def check(text, fields):
    seen = set()
    errors = []
    for number, line in enumerate(text.splitlines(), 1):
        line = line.strip()
        if not line:
            continue
        if not (line.startswith("|") and line.endswith("|") and line.count("|") == 3):
            errors.append(f"格式錯誤 L{number}")
            continue
        key, value = (s.strip() for s in line[1:-1].split("|"))
        if (key, value) in (("欄位", "交付者填寫"), ("---", "---")):
            continue
        if key not in fields:
            errors.append(f"未知欄位 L{number}")
            continue
        if key in seen:
            errors.append("重複 " + key)
        seen.add(key)
        compact = re.sub(r"\s+", "", value).casefold()
        optional = key in {"備份保護", "復原紀錄可信度", "中斷續作"}
        if (not compact or compact in {"待填", "待確認", "todo", "tbd", "n/a", "-", "無"}
                or compact in {re.sub(r"\s+", "", v).casefold() for v in fields.values()}
                or (compact.startswith("不適用") and
                    not (optional and re.fullmatch(r"不適用[：:].+", compact)))):
            errors.append("未填妥 " + key)
    return errors + ["缺少 " + key for key in fields if key not in seen]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("table", type=Path)
    args = parser.parse_args()
    try:
        errors = check(args.table.read_text(encoding="utf-8-sig"), schema())
    except (OSError, ValueError, IndexError):
        print("無法讀取交付表或範本")
        return 2
    for error in errors:
        print(error)
    if not errors:
        print("欄位通過，仍須人工核實內容與授權")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
