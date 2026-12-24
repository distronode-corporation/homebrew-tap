#!/usr/bin/env bash

# SPDX-FileCopyrightText: Distronode Corporation
#
# SPDX-License-Identifier: BSD-2-Clause

#
# Say what a bump workflow has to do about its branch:
#
#   .github/scripts/bump-branch.sh <branch>
#
# Prints:
# - `absent`: origin has no such branch, so write the bump and push it.
# - `current`: the branch merges into HEAD without a conflict, so leave it alone.
# - `stale`: it does not, so write the bump again on HEAD. Every bump adds to the top of
#   CHANGELOG.md, so merging one leaves any other open bump in this state.
#
# A stale branch holding a commit that is neither the bump workflows' own nor exactly git's
# own merge of its two parents, as "Update branch" makes, is refused: writing the bump again
# would drop that change, so a person resolves it.
#
# Called by the three bump workflows before they write a recipe. It reads the origin/*
# refs of a full clone (`fetch-depth: 0`) and changes nothing.
set -euo pipefail

die() {
  echo "FATAL - $*" >&2
  exit 1
}

[ "$#" = "1" ] || die "usage: bump-branch.sh <branch>"
branch="$1"
ref="refs/remotes/origin/$branch"
bot="41898282+github-actions[bot]@users.noreply.github.com"

# A shallow clone has neither the other branches nor the history a merge needs.
[ "$(git rev-parse --is-shallow-repository)" = "false" ] || die "this is a shallow clone; check out with fetch-depth: 0."

if ! git show-ref --verify --quiet "$ref"; then
  echo absent
  exit 0
fi

# Exit status 0 is a clean merge, 1 a conflict, anything else no answer.
status=0
git merge-tree --write-tree HEAD "$ref" >/dev/null || status=$?
if [ "$status" = 0 ]; then
  echo current
  exit 0
fi
[ "$status" = 1 ] || die "git could not compare $branch with HEAD (status $status)."

commits="$(git rev-list "HEAD..$ref")"
for commit in $commits; do
  read -r email first second <<<"$(git log -1 --format='%ae %P' "$commit")"
  [ "$email" != "$bot" ] || continue
  if [ -n "$second" ] && tree="$(git merge-tree --write-tree "$first" "$second" 2>/dev/null)" &&
    [ "$tree" = "$(git rev-parse "$commit^{tree}")" ]; then
    continue
  fi
  die "$branch conflicts with HEAD and holds changes the bump workflows did not make (${commit:0:7}). Resolve the conflict by hand."
done
echo stale
