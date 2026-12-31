"""shape.py FILES: hints about long lines, long functions and long runs of declarations"""
import re
import sys

WIDTH, LENGTH, RUN = 100, 70, 5
KINDS = {
    "declarations": re.compile(r"^(\s*)(pub(\(.*?\))? )?(let|const|static|val|var|local)\b(?!.*=>\s*\{$)"),
    "pushes": re.compile(r"^(\s*)[\w.]+\.(push|push_str|append|add)\(.*"),
    "fields": re.compile(r"^(\s+)(pub(\(.*?\))? )?\w+: .*,$"),
}
FN = re.compile(r"^(\s*)(pub(\(.*?\))? )?(async )?fn (\w+)")


def long_functions(lines):
    for start, line in enumerate(lines):
        found = FN.match(line)
        if not found:
            continue
        opening = next((l for l in lines[start:] if l.rstrip().endswith(("{", "{}", ";"))), "")
        if not opening.rstrip().endswith("{"):
            continue
        close = found[1] + "}"
        end = next((i for i in range(start, len(lines)) if lines[i] == close), start)
        if end - start + 1 > LENGTH:
            yield start, f"{found[5]} is {end - start + 1} lines long"


def long_runs(lines, kind):
    start = count = 0
    indent = ""
    for at, line in enumerate(lines + [""]):
        found = KINDS[kind].match(line)
        if found and (count == 0 or found[1] == indent):
            if count == 0:
                start, indent = at, found[1]
            count += 1
            continue
        inside = count and line.strip() and (
            line.startswith(indent + " ") or re.match(re.escape(indent) + r"[)}\]]\S", line)
        )
        if inside:
            continue
        is_parameters = kind == "fields" and start and lines[start - 1].rstrip().endswith("(")
        if count > RUN and not is_parameters:
            yield start, f"{count} {kind} in a row"
        count = 0


def main():
    for path in sys.argv[1:]:
        lines = open(path, encoding="utf-8", errors="replace").read().split("\n")
        hints = [(i, f"{len(l)} columns") for i, l in enumerate(lines) if len(l) > WIDTH]
        hints += long_functions(lines)
        for kind in KINDS:
            hints += long_runs(lines, kind)
        for at, what in sorted(hints):
            print(f"{path}:{at + 1}: {what}")


main()
