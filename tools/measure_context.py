"""Measure fixed shared-template reading sets, not API or billing totals."""
import re
import subprocess
from functools import cache
from pathlib import Path

import tiktoken

ROOT = Path(__file__).resolve().parents[1]
BASE = "a414303c3534f446333d9309ba17915f76a32ce7"
TEMPLATE = "templates/AGENTS.md"
ENC = tiktoken.get_encoding("o200k_base")


@cache
def read(path, old=False):
    if old:
        return subprocess.check_output(["git", "show", BASE + ":" + path],
                                       cwd=ROOT).decode("utf-8-sig")
    return (ROOT / path).read_text(encoding="utf-8-sig")


def tokens(text):
    return len(ENC.encode_ordinary(text))


def blocks(text):
    matches = re.findall(r"(?ms)^<!-- ai-developer-playbook:([\w-]+) -->\n"
                         r"(.*?)^<!-- /ai-developer-playbook:\1 -->", text)
    result = {name: f"<!-- ai-developer-playbook:{name} -->\n{body}"
              f"<!-- /ai-developer-playbook:{name} -->" for name, body in matches}
    assert len(result) == len(matches) == text.count("<!-- ai-developer-playbook:")
    return result


def select(text, labels):
    header = text.split("<!-- ai-developer-playbook:", 1)[0]
    index = read("docs/Token_Saving.md").split("## 1. ", 1)[0]
    assert "## 共用範本任務索引" in index and "docs/Token_Saving.md" in header
    header += index
    rules = blocks(text)
    routes = dict(re.findall(r"(?m)^- (.+?) → (.+)$", header))
    selected = [header, rules["update-playbook"]]
    names = set()
    for label in labels:
        names.update(re.split(", |、", routes[label]))
    for name in sorted(names):
        if name in rules:
            selected.append(rules[name])
        else:
            heading = "## " + name + "\n"
            assert text.count("\n" + heading) == 1, name
            rest = text.split("\n" + heading)[1]
            selected.append(heading + re.split(r"\n(?:## |<!-- ai-developer-playbook:)", rest)[0])
    return "\n\n".join(selected)


VERIFY = "驗收 / Verification"
OUTPUT = "產檔或清理 / Output or cleanup"
DEV = ["需求至審查 / Requirements through review", "改碼或審查 / Code changes or review",
       "規格或紀錄 / Specs or records", "Preset", VERIFY, OUTPUT]
CODE = ("agents/core agents/explore agents/apply agents/testing agents/token-saving "
        "docs/security/README agents/code-comments")
CASES = {
    "QA": ([], ""),
    "Bug": (DEV, "presets/bug-fix " + CODE),
    "Feature": (DEV, "presets/new-feature agents/propose " + CODE),
    "SQL": (["資料存取 / Data access", "Preset", VERIFY],
            "presets/sql-change agents/core agents/sql agents/data-access "
            "docs/security/SQL_Manual_Execution docs/security/README"),
    "Weekly": (["週報 / Weekly", VERIFY, OUTPUT], "agents/weekly-report"),
    "Progress": (["進度或控版 / Progress or tracking", VERIFY, OUTPUT],
                 "agents/project-progress agents/core"),
    "Maintenance": ([], "agents/update-playbook"),
}


def measure():
    template = read(TEMPLATE)
    previous = read(TEMPLATE, True)
    current = blocks(template)
    assert set(blocks(previous)) <= set(current)
    assert "全域安全底線" in select(template, [])
    for name, (labels, files) in CASES.items():
        subset = select(template, labels)
        required = ["update-playbook"]
        if name in ("Bug", "Feature"):
            required += ["security-workflow", "code-comments", "main-specs", "document-maintenance"]
        if name == "Progress":
            required += ["project-progress", "document-maintenance"]
        if name in ("Progress", "Weekly"):
            required.append("weekly-report")
        for key in required:
            assert current[key] in subset, (name, key)
        if name == "SQL":
            assert "agents/data-access.md" in subset and "SQL_Manual_Execution" in files
        paths = [p + ".md" for p in files.split()]
        before = tokens(previous) + sum(tokens(read(p, True)) for p in paths)
        extra = sum(tokens(read(p)) for p in paths)
        after = tokens(subset) + extra
        print(f"::notice::{name} baseline={before} full={tokens(template)+extra} "
              f"selected={after} saving={1-after/before:.1%}")
        if after >= before:
            print(f"::warning::{name} no savings against reference")
    assert tokens(template) <= tokens(previous), "Review full template growth"
    seen = {}
    for folder, limit in [("agents", 3000), ("presets", 1500), ("templates", 2000)]:
        for path in sorted((ROOT / folder).glob("*.md")):
            content = path.read_text(encoding="utf-8-sig")
            size = len(content)
            for line_no, line in enumerate(content.splitlines(), 1):
                if len(line.strip()) < 80:
                    continue
                location = f"{path.relative_to(ROOT)}:{line_no}"
                first = seen.setdefault(line.strip(), location)
                if first != location:
                    print(f"Review repeated text: {first} and {location}")
            if size > limit:
                print(f"Review length: {path.name} {size} characters, target {limit}")


if __name__ == "__main__":
    measure()
