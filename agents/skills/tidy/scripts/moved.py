"""moved.py OLD NEW [PATH]: lines lost or added between two commits or trees, wherever they moved

Imports are left out, PATH counts from the top of the repo."""
import collections
import re
import subprocess
import sys


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True).stdout.decode(
        "utf-8", "replace"
    )


def lines_of(tree, path):
    names = git("ls-tree", "-r", "-z", "--name-only", "--full-tree", tree, path).split("\0")
    count = collections.Counter()
    for name in filter(None, names):
        text = git("show", f"{tree}:{name}")
        if name.endswith(".rs"):
            text = re.sub(r"(?ms)^\s*(pub(\([^)]*\))? )?(use|mod) [^;{]*(\{[^;]*\})?;", "", text)
        for line in text.split("\n"):
            line = re.sub(r"^pub(\(.*?\))? ", "", line.strip())
            if line and not re.match(r"(import|from) ", line):
                count[line] += 1
    return count


def main():
    old, new = sys.argv[1:3]
    path = sys.argv[3] if len(sys.argv) > 3 else "."
    before, after = lines_of(old, path), lines_of(new, path)
    if not before or not after:
        sys.exit(f"no files at {path} in {old if not before else new}")

    for title, left in (("lost", before - after), ("added", after - before)):
        print(f"{title}: {sum(left.values())}")
        for line, times in left.items():
            print(f"  {times}x {line}")


main()
