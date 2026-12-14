#!/usr/bin/env bash
# Compiles one source-built target for one platform family into build/<TARGET>_<Family>/ following the
# shared-actions compile-script contract (the swift-box3d compile.sh, run once per target by Scripts/compile.sh).
# Target specifics live in the file named by BUILD_ENV (Scripts/volk.env, Scripts/spirv-reflect.env):
#   TARGET      binary target / module prefix, e.g. CBox3D (the module map in csrc/include names the module)
#   SOURCES     source globs relative to .upstream/src (C: *.c, C++: *.cpp/*.cc)
#   CSRC        the target's committed include folder (module map, umbrella header)
#   INCLUDES    include dirs relative to the repo root (.upstream/src/... or csrc/include)
#   DEFINES     -D flags, CFLAGS / CXXFLAGS extra flags, CSTD / CXXSTD language standards
#   HEADERS     "source:destination" pairs copied into the bundle's include/ (destination relative)
#   SHIM_SOURCES  extra sources relative to the repo root (csrc/*.c, csrc/*.cpp)
#   EXCLUDES    substrings; matching source paths are skipped
#   <NAME>_<family>  per-family additions to SOURCES, INCLUDES, DEFINES, or a replacement for EXCLUDES
#   prepare     optional function, run with the family as argument before compiling
#               (generate configuration headers from upstream, never commit them)
#   usage: compile.sh apple|linux|windows
set -euo pipefail
family="${1:?usage: compile.sh apple|linux|windows}"
SOURCES=(); INCLUDES=(); DEFINES=(); CFLAGS=(); CXXFLAGS=(); HEADERS=(); SHIM_SOURCES=(); EXCLUDES=(); CSTD=c11; CXXSTD=c++17
# shellcheck source=/dev/null
source "${BUILD_ENV:?BUILD_ENV must name a target file}"
TARGET="${TARGET:?$BUILD_ENV must set TARGET}"
CSRC="${CSRC:?$BUILD_ENV must set CSRC}"
if declare -F prepare >/dev/null; then prepare "$family"; fi
# Per-family additions (bash 3.2 compatible indirect expansion).
# shellcheck disable=SC2034 # v is read inside eval
append_family() { local name="$1_${family}[@]"; local v; for v in ${!name+"${!name}"}; do eval "$1+=(\"\$v\")"; done; }
append_family SOURCES; append_family INCLUDES; append_family DEFINES
excl="EXCLUDES_${family}[@]"; if declare -p "EXCLUDES_${family}" >/dev/null 2>&1; then EXCLUDES=(${!excl+"${!excl}"}); fi

case "$family" in
  apple) Family=Apple ;; linux) Family=Linux ;; windows) Family=Windows ;;
  *) echo "unknown family '$family'" >&2; exit 1 ;;
esac
out="build/${TARGET}_${Family}"
rm -rf "$out"; mkdir -p "$out/include"
cp -R "$CSRC/." "$out/include/"
for pair in ${HEADERS[@]+"${HEADERS[@]}"}; do
  src="${pair%%:*}"; dst="$out/include/${pair#*:}"
  mkdir -p "$(dirname "$dst")"
  if [ -d "$src" ]; then mkdir -p "$dst"; cp -R "$src/." "$dst/"; else cp "$src" "$dst"; fi
done

files=()
# "dir/**/name" patterns search dir recursively (bash 3.2 on macOS has no globstar); others are plain globs.
shopt -s nullglob
add_matches() {
  local pattern="$1" f
  if [[ "$pattern" == *"**/"* ]]; then
    while IFS= read -r f; do files+=("$f"); done < <(find "${pattern%%"/**/"*}" -type f -name "${pattern##*"/**/"}" | sort)
  else
    for f in $pattern; do files+=("$f"); done
  fi
}
for pattern in ${SOURCES[@]+"${SOURCES[@]}"}; do add_matches ".upstream/src/$pattern"; done
for pattern in ${SHIM_SOURCES[@]+"${SHIM_SOURCES[@]}"}; do add_matches "$pattern"; done
kept=()
for f in ${files[@]+"${files[@]}"}; do
  skip=0; for e in ${EXCLUDES[@]+"${EXCLUDES[@]}"}; do case "$f" in *"$e"*) skip=1 ;; esac; done
  [ "$skip" = 1 ] || kept+=("$f")
done
files=(${kept[@]+"${kept[@]}"})
[ ${#files[@]} -gt 0 ] || { echo "no sources matched" >&2; exit 1; }
include_flags=(); for i in ${INCLUDES[@]+"${INCLUDES[@]}"}; do include_flags+=("-I$i"); done
jobs=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

# compile_triple <triple folder> <clang target> <clang command prefix...>
compile_triple() {
  local triple="$1" target="$2"; shift 2
  local objdir="$out/.obj/$triple"; mkdir -p "$objdir" "$out/$triple"
  printf '%s\n' "${files[@]}" | xargs -P "$jobs" -I{} bash -c '
    src="$1"; shift; objdir="$1"; shift; target="$1"; shift
    obj="$objdir/$(echo "$src" | tr "/." "__").o"
    case "$src" in
      *.c) "$@" -x c -std="$CSTD_V" $CFLAGS_V -target "$target" -c "$src" -o "$obj" ;;
      *) "$@" -x c++ -std="$CXXSTD_V" $CXXFLAGS_V -target "$target" -c "$src" -o "$obj" ;;
    esac' _ {} "$objdir" "$target" "$@"
  if [ "$family" = windows ]; then
    llvm-lib "/out:$out/$triple/$TARGET.lib" "$objdir"/*.o
  else
    ar rcs "$out/$triple/lib$TARGET.a" "$objdir"/*.o
  fi
}
export CSTD_V="$CSTD" CXXSTD_V="$CXXSTD"
CFLAGS_V="${CFLAGS[*]:-}"; CXXFLAGS_V="${CXXFLAGS[*]:-}"; export CFLAGS_V CXXFLAGS_V
common=(-O3 -w ${DEFINES[@]+"${DEFINES[@]}"} "${include_flags[@]}")

case "$family" in
  apple)
    while read -r triple target sdk; do
      compile_triple "$triple" "$target" xcrun --sdk "$sdk" clang "${common[@]}"
    done <<'TRIPLES'
arm64-apple-macosx arm64-apple-macosx15.0 macosx
arm64-apple-ios arm64-apple-ios18.0 iphoneos
arm64-apple-ios-simulator arm64-apple-ios18.0-simulator iphonesimulator
arm64-apple-tvos arm64-apple-tvos26.0 appletvos
arm64-apple-tvos-simulator arm64-apple-tvos26.0-simulator appletvsimulator
arm64-apple-xros arm64-apple-xros26.0 xros
arm64-apple-xros-simulator arm64-apple-xros26.0-simulator xrsimulator
TRIPLES
    ;;
  linux) compile_triple x86_64-unknown-linux-gnu x86_64-unknown-linux-gnu clang -fPIC "${common[@]}" ;;
  windows) compile_triple x86_64-unknown-windows-msvc x86_64-unknown-windows-msvc clang -fms-runtime-lib=dll -D_CRT_SECURE_NO_WARNINGS "${common[@]}" ;;
esac
rm -rf "$out/.obj"
echo "compiled $out (${#files[@]} sources)"
