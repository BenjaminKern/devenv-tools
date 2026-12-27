#!/usr/bin/env bash
# Clone a repository at an exact revision (tag, branch, or full commit SHA)
# without depending on a mutable default branch.
#
# Usage: clone_rev.sh <url> <dir> <rev>
set -euo pipefail

[[ $# -eq 3 ]] || {
  echo "Usage: $0 <url> <dir> <rev>" >&2
  exit 1
}

url="$1"
dir="$2"
rev="$3"

git init -q "$dir"
git -C "$dir" remote add origin "$url"
git -C "$dir" fetch -q --depth 1 origin "$rev"
git -C "$dir" checkout -q FETCH_HEAD
echo "$dir checked out at $(git -C "$dir" rev-parse HEAD)"
