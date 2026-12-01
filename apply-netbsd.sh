#!/bin/sh
#
# apply-netbsd.sh - apply netbsd.patch to a ch32fun checkout.
#
# The point of this wrapper (instead of a plain `git apply`) is forward
# compatibility: it uses `git apply --3way`, which re-applies the patch as a
# 3-way merge using the blob hashes recorded inside netbsd.patch.  As a result
# the patch usually still applies when upstream has moved lines around or
# edited neighbouring code, and only produces conflict markers when upstream
# rewrote the exact lines the patch touches.
#
# Usage:
#     ./apply-netbsd.sh /path/to/ch32fun
#
# or, from inside a ch32fun checkout:
#
#     /path/to/apply-netbsd.sh
#
# It is safe to run twice: if the patch is already applied it does nothing.

set -eu

here=$(cd "$(dirname "$0")" && pwd)
patch_file="$here/netbsd.patch"
target=${1:-.}

if [ ! -f "$patch_file" ]; then
	echo "apply-netbsd.sh: netbsd.patch not found next to this script" >&2
	exit 1
fi

cd "$target"

if [ ! -f minichlink/minichlink.c ]; then
	echo "apply-netbsd.sh: '$target' does not look like a ch32fun checkout" >&2
	echo "                (expected minichlink/minichlink.c)" >&2
	exit 1
fi

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
	if git apply --reverse --check "$patch_file" >/dev/null 2>&1; then
		echo "netbsd.patch is already applied - nothing to do."
		exit 0
	fi

	echo "Applying netbsd.patch with 'git apply --3way' ..."
	if git apply --3way "$patch_file"; then
		echo "Done."
		exit 0
	fi

	echo >&2
	echo "Some hunks did not apply cleanly." >&2
	echo "Files containing '<<<<<<<' need to be resolved by hand." >&2
	echo "When you are happy with them:" >&2
	echo "    git add minichlink" >&2
	exit 1
fi

echo "Not a git checkout; falling back to 'patch -p1 --fuzz=3' ..."
if patch -p1 --fuzz=3 -i "$patch_file"; then
	echo "Done."
	exit 0
fi

echo "Apply failed; leftover changes are in *.rej files." >&2
exit 1
