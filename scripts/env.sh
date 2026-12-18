#!/bin/bash
# Build environment for the OnePlus 3/3T (msm8996) NetHunter kernel, v3.
# Source this before build.sh / package-boot.sh.  Linux / WSL2 only.
#
# Set these to your checkout before sourcing (or edit the defaults):
#   KSRC   = path to the kernel source (arvedviehweger/android_kernel_oneplus_msm8996,
#            branch op3-22.2, with this repo's patches applied)
#   OUT    = build output dir (kept out of the source tree)
#   CLANG  = path to an AOSP/Lineage prebuilt clang >= 19 (this kernel needs clang 19)
#
# The reference build used AOSP clang-r536225 (clang 19.0.1), LLVM=1 LLVM_IAS=1,
# the same compiler family as the LineageOS 22.2 ROM kernel.

: "${KSRC:=$HOME/op3t/kernel}"
: "${OUT:=$HOME/op3t/out}"
: "${CLANG:=$HOME/op3t/clang-r536225}"

export ARCH=arm64 SUBARCH=arm64
export KBUILD_BUILD_USER=nobody
export KBUILD_BUILD_HOST=op3t-nethunter
export PATH="$CLANG/bin:/usr/bin:/bin"
# no git credential prompts, ever
export GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never

# The tree's Makefile supports a full-LLVM build (clang, ld.lld, llvm-*).
MAKEFLAGS_K="LLVM=1 LLVM_IAS=1 CC=clang HOSTCC=gcc HOSTCXX=g++ \
CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-gnu- \
CROSS_COMPILE_ARM32=arm-linux-gnueabi-"

kmake() { make -C "$KSRC" O="$OUT" $MAKEFLAGS_K "$@"; }
export -f kmake
echo "KSRC=$KSRC"
echo "OUT=$OUT"
echo "CLANG=$CLANG  ($("$CLANG/bin/clang" --version 2>/dev/null | head -1))"
