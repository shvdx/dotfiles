"""order.py FILES: hints about types after functions, helpers above their first caller and
missing blank lines after a guard, Rust only"""
import re
import sys

ITEM = r"(pub(\(.*?\))? )?"
FN = re.compile(r"^(\s*)" + ITEM + r"(async )?(unsafe )?(extern \"C\" )?fn (?P<name>\w+)")
TYPE = re.compile(r"^" + ITEM + r"(struct|enum|trait|type|const|static) (?!fn )(\w+)")
STRING = re.compile(r'"(\\.|[^"\\])*"')

JUMP = re.compile(r"^\s+(return\b.*;|continue;|break;)$")
GUARD = re.compile(r"^\s+(let .* else|if .*) \{ (return|continue|break)\b.*\};?$")
MATCH_ARM = re.compile(r"[\w:(|_&{\"'].*=> ")


def functions(lines):
    for start, line in enumerate(lines):
        found = FN.match(line)
        if not found or line.rstrip().endswith(";"):
            continue
        end = next((i for i in range(start, len(lines)) if lines[i] == found[1] + "}"), start)
        body = STRING.sub('""', "\n".join(lines[start + 1 : end + 1]))
        is_helper = found[1] == "" and not line.startswith("pub")
        yield start, is_helper, found["name"], body


def late_types(lines):
    has_function = False
    for at, line in enumerate(lines):
        has_function = has_function or bool(FN.match(line) and not line.startswith(" "))
        found = TYPE.match(line)
        if found and has_function:
            yield at, f"{found[3]} {found[4]} comes after functions"


def early_helpers(lines):
    known = list(functions(lines))
    for start, is_helper, name, _ in known:
        if not is_helper:
            continue
        call = re.compile(r"(?<![\w.:])" + name + r"\b")
        callers = [other for other in known if other[2] != name and call.search(other[3])]
        if callers and callers[0][0] > start:
            at, _, caller, _ = callers[0]
            yield start, f"{name} is above its first caller {caller}, line {at + 1}"


def tight_guards(lines):
    for at, line in enumerate(lines[:-2]):
        after = at + 1
        if JUMP.match(line) and lines[after].strip() in ("}", "};"):
            after += 1
        elif not GUARD.match(line):
            continue
        text = lines[after].strip()
        if text and not text.startswith(("}", ")", "]", "|")) and not MATCH_ARM.match(text):
            yield after, f"no blank line after the guard: {text[:60]}"


def main():
    for path in sys.argv[1:]:
        lines = open(path, encoding="utf-8", errors="replace").read().split("\n")
        tests = (i for i, line in enumerate(lines) if line.startswith("mod tests"))
        code = lines[: next(tests, len(lines))]
        hints = [*late_types(code), *early_helpers(code), *tight_guards(lines)]
        for at, what in sorted(hints):
            print(f"{path}:{at + 1}: {what}")


main()
