#!/bin/bash
# Apply this repo's patch series to a fresh op3-22.2 kernel checkout.
# Usage:  scripts/apply-patches.sh /path/to/kernel-source
# The source must be arvedviehweger/android_kernel_oneplus_msm8996 at branch
# op3-22.2 (the series is based on commit 96c1bdd7...). Nothing is pushed.
set -e
KSRC="${1:?usage: apply-patches.sh <kernel-source-dir>}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"   # repo root
export GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never

cd "$KSRC"
echo "Base commit:"; git --no-pager log --oneline -1

# Apply the whole series as git commits (one per patch).
git am --3way "$HERE"/patches/*.patch

# Make sure the config fragment is in the tree (patch 0012 adds it, but keep a
# copy in sync just in case the layout differs).
mkdir -p arch/arm64/configs/vendor/nethunter
cp "$HERE/config/nethunter.config" arch/arm64/configs/vendor/nethunter/nethunter.config

echo "Applied. HEAD:"; git --no-pager log --oneline -18
