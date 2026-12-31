#!/bin/sh
# link canonical files in this folder into each harness; real files are backed up to .bak first
# re-running is the sync: links already correct are left alone, wrong links are repointed
set -eu

agents_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ref_files="UNSLOP.md RTK.md MEMORY_INSTRUCTIONS.md TIGERSTYLE.md"

link_into() { # link_into <dest_dir> <main_name>
  dest_dir=$1
  main_name=$2

  link "$agents_dir/AGENTS.md" "$dest_dir/$main_name"
  for ref_file in $ref_files; do
    link "$agents_dir/$ref_file" "$dest_dir/$ref_file"
  done
}

link() { # link <src> <dest>
  src=$1
  dest=$2

  if [ ! -e "$src" ]; then
    echo "missing canonical file: $src" >&2
    exit 1
  fi

  mkdir -p "$(dirname -- "$dest")"

  if [ -L "$dest" ]; then
    if [ "$(readlink "$dest")" = "$src" ]; then
      echo "ok $dest"
      return
    fi

    rm "$dest"
    ln -s "$src" "$dest"
    echo "relinked $dest -> $src"
    return
  fi

  if [ -e "$dest" ]; then
    bak="$dest.bak"
    bak_number=1
    while [ -e "$bak" ]; do
      bak="$dest.bak.$bak_number"
      bak_number=$((bak_number + 1))
    done

    mv "$dest" "$bak"
    echo "backup $dest -> $bak"
  fi

  ln -s "$src" "$dest"
  echo "linked $dest -> $src"
}

# opencode reads AGENTS.md in its config dir; claude reads the same file as CLAUDE.md
# refs sit beside the main file in both dirs so @FILE resolves
link_into "$HOME/.config/opencode" AGENTS.md
link_into "$HOME/.claude" CLAUDE.md

# opencode also discovers skills under ~/.claude/skills, so one link covers both harnesses
for skill in "$agents_dir"/skills/*/; do
  [ -d "$skill" ] || continue

  link "${skill%/}" "$HOME/.claude/skills/$(basename -- "$skill")"
done
