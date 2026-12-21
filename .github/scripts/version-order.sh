#!/usr/bin/env bash

# SPDX-FileCopyrightText: Distronode Corporation
#
# SPDX-License-Identifier: BSD-2-Clause

#
# Say how a candidate version compares with the version a recipe names now:
#
#   .github/scripts/version-order.sh <current> <candidate>
#
# Prints `same`, `newer` (the candidate is newer, or the recipe names none yet) or
# `older`. A version is `X.Y` or `X.Y.Z`, each part at most nine digits, and a missing
# third part counts as 0. district-ai's cask adds `,<build>`: then both sides carry a
# build, the version decides first and the build number breaks a tie. <current> may be
# empty. Anything else is refused.
#
# Called by the three bump workflows before they write a recipe: `older` is an error
# there, because a release that moved back needs a person, never an automatic
# downgrade.
set -euo pipefail

die() {
  echo "FATAL - $*" >&2
  exit 1
}

[ "$#" = "2" ] || die "usage: version-order.sh <current> <candidate>"
form='^[0-9]{1,9}(\.[0-9]{1,9}){1,2}(,[0-9]{1,9})?$'
[[ "$2" =~ $form ]] || die "candidate '$2' is not a version."
if [ -z "$1" ]; then
  echo newer
  exit 0
fi
[[ "$1" =~ $form ]] || die "current '$1' is not a version."
if [[ "$1" == *,* ]]; then build_current=yes; else build_current=no; fi
if [[ "$2" == *,* ]]; then build_candidate=yes; else build_candidate=no; fi
[ "$build_current" = "$build_candidate" ] || die "'$1' and '$2' do not both carry a build number."

# parts <version>: the major, minor, patch and build numbers, a missing one as 0.
parts() {
  local version="${1%%,*}" build=0 major minor patch
  [[ "$1" == *,* ]] && build="${1#*,}"
  IFS=. read -r major minor patch <<<"$version"
  echo "$((10#$major)) $((10#$minor)) $((10#${patch:-0})) $((10#$build))"
}

read -r -a current <<<"$(parts "$1")"
read -r -a candidate <<<"$(parts "$2")"
for i in 0 1 2 3; do
  if ((candidate[i] > current[i])); then
    echo newer
    exit 0
  fi
  if ((candidate[i] < current[i])); then
    echo older
    exit 0
  fi
done
echo same
