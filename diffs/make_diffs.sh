#!/bin/bash
# Regenerate diffs/*.diff (except libfibre.diff) from pristine upstream sources.
#
#   diffs/make_diffs.sh [--check]
#
# Clones STAMP 0.9.10 (github.com/kozyraki/stamp, commit 9222e27) and TinySTM 1.0.5
# (github.com/patrickmarlier/tinystm, tag v1.0.5) into a temporary directory and diffs them
# against this tree. --check only reports whether the shipped diffs are up to date.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/.." && pwd)"
STAMP_GIT=https://github.com/kozyraki/stamp
STAMP_COMMIT=9222e2707e598448d90112991a3a90544469d4b4
TINYSTM_GIT=https://github.com/patrickmarlier/tinystm
TINYSTM_TAG=v1.0.5
CHECK=0; [[ ${1:-} == --check ]] && CHECK=1

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
git clone -q "$STAMP_GIT" "$T/stamp-src" && git -C "$T/stamp-src" checkout -q "$STAMP_COMMIT"
git clone -q "$TINYSTM_GIT" "$T/tinystm-src" && git -C "$T/tinystm-src" checkout -q "$TINYSTM_TAG"
mkdir "$T/w" && cd "$T/w"
ln -s "$T/stamp-src" stamp-0.9.10; ln -s "$ROOT" pandora
ln -s "$T/tinystm-src" tinystm-1.0.5; ln -s "$ROOT/tinySTM-1.0.5" tinySTM-1.0.5

# workloads and lib: build files and inputs are left out (diffs/README.md)
printf '%s\n' 'Makefile*' '*.mk' 'inputs' '*.o' '*.a' '*.so' '.git' '.gitignore' > exclude
# TinySTM: build configuration only; architecture/vendor subtrees and build output left out
printf '%s\n' 'asf' 'atomic_ops' 'abi' 'test' 'test-asf' 'doc' 'lib' '*.o' '*.a' '*.so' '.git' \
  '.gitignore' > exclude-tinystm
udiff() { diff "$@" || (( $? <= 1 )); }   # diff exits 1 when files differ
strip_dates() { sed -E 's/^(--- |\+\+\+ )([^\t]*)\t.*/\1\2/'; }

gen() {  # gen <name>: print the diff for diffs/<name>.diff
  case $1 in
    tinystm)
      echo "# TinySTM 1.0.5 (github.com/patrickmarlier/tinystm, tag $TINYSTM_TAG) -> PANDORA's tinySTM-1.0.5."
      echo "# Build configuration only; asf/, atomic_ops/, abi/, test/ and doc/ are excluded; see diffs/README.md."
      udiff -ruN -X exclude-tinystm tinystm-1.0.5 tinySTM-1.0.5 | strip_dates ;;
    *)
      echo "# $1: STAMP 0.9.10 (github.com/kozyraki/stamp, commit ${STAMP_COMMIT:0:7}) -> PANDORA."
      echo "# Build files (Makefile*, *.mk) and input files are excluded; see diffs/README.md."
      udiff -ruN -X exclude "stamp-0.9.10/$1/" "pandora/$1/" | strip_dates ;;
  esac
}

stale=0
for n in genome intruder kmeans labyrinth ssca2 vacation yada lib tinystm; do
  if (( CHECK )); then
    if gen "$n" | cmp -s - "$HERE/$n.diff"; then echo "  $n.diff up to date"
    else echo "  $n.diff OUT OF DATE"; stale=1; fi
  else
    gen "$n" > "$HERE/$n.diff"; echo "  wrote diffs/$n.diff"
  fi
done
exit $stale
