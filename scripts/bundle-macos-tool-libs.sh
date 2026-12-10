#!/usr/bin/env bash
# Copy Homebrew-linked dylibs into tools/lib and rewrite load paths.
# Executables in tools/ load @loader_path/lib/<name>.
# Dylibs inside tools/lib load siblings as @loader_path/<name>.
# Usage: ./scripts/bundle-macos-tool-libs.sh "/path/to/.../Contents/Resources/tools"
set -euo pipefail

TOOLS_DIR="${1:?tools directory required}"
LIB_DIR="${TOOLS_DIR}/lib"

if [[ ! -d "$TOOLS_DIR" ]]; then
  echo "❌ Нет каталога: $TOOLS_DIR" >&2
  exit 1
fi

mkdir -p "$LIB_DIR"

is_mach_o() {
  file "$1" 2>/dev/null | grep -q 'Mach-O'
}

# Absolute Homebrew path, or a previous wrong @loader_path/lib/ from inside lib/.
needs_rewrite() {
  case "$1" in
    /usr/lib/*|/System/*) return 1 ;;
    /opt/homebrew/*|/usr/local/*|@loader_path/*|@rpath/*) return 0 ;;
    *) return 1 ;;
  esac
}

resolve_source() {
  local dep="$1"
  local base
  base="$(basename "$dep")"
  if [[ -f "$dep" ]]; then
    printf '%s' "$dep"
    return 0
  fi
  if [[ -e "${LIB_DIR}/${base}" ]]; then
    printf '%s' "${LIB_DIR}/${base}"
    return 0
  fi
  for candidate in \
    "/opt/homebrew/opt/boost/lib/${base}" \
    "/opt/homebrew/opt/openssl@3/lib/${base}" \
    "/usr/local/opt/boost/lib/${base}" \
    "/usr/local/opt/openssl@3/lib/${base}"
  do
    if [[ -e "$candidate" ]]; then
      printf '%s' "$candidate"
      return 0
    fi
  done
  for root in /opt/homebrew/opt /usr/local/opt; do
    [[ -d "$root" ]] || continue
    local hit
    hit="$(find "$root" -name "$base" \( -type f -o -type l \) 2>/dev/null | head -1 || true)"
    if [[ -n "$hit" ]]; then
      printf '%s' "$hit"
      return 0
    fi
  done
  return 1
}

bundle_deps() {
  local target="$1"
  local prefix="$2"
  is_mach_o "$target" || return 0

  local dep base dest_id src
  while IFS= read -r dep; do
    [[ -z "$dep" ]] && continue
    needs_rewrite "$dep" || continue
    base="$(basename "$dep")"
    dest_id="${prefix}/${base}"

    if [[ ! -f "${LIB_DIR}/${base}" ]]; then
      if ! src="$(resolve_source "$dep")"; then
        echo "⚠️  Не найдена библиотека: $dep" >&2
        continue
      fi
      cp -fL "$src" "${LIB_DIR}/${base}"
      chmod 755 "${LIB_DIR}/${base}"
      xattr -cr "${LIB_DIR}/${base}" 2>/dev/null || true
      install_name_tool -id "@loader_path/${base}" "${LIB_DIR}/${base}" 2>/dev/null || true
      bundle_deps "${LIB_DIR}/${base}" "@loader_path"
    fi
    install_name_tool -id "@loader_path/${base}" "${LIB_DIR}/${base}" 2>/dev/null || true

    if [[ "$dep" != "$dest_id" ]]; then
      install_name_tool -change "$dep" "$dest_id" "$target" 2>/dev/null || true
    fi
  done < <(otool -L "$target" | tail -n +2 | awk '{print $1}')
}

echo "📦 Встраивание Homebrew-библиотек в ${LIB_DIR}..."

for entry in "${TOOLS_DIR}"/*; do
  [[ -f "$entry" ]] || continue
  is_mach_o "$entry" || continue
  echo "   • $(basename "$entry")"
  bundle_deps "$entry" "@loader_path/lib"
done

if [[ -d "$LIB_DIR" ]]; then
  for lib in "$LIB_DIR"/*; do
    [[ -f "$lib" ]] || continue
    bundle_deps "$lib" "@loader_path"
  done
fi

echo "🔐 Ad-hoc подпись утилит и библиотек..."
sign_macho() {
  local f="$1"
  is_mach_o "$f" || return 0
  codesign --force --sign - "$f"
}
if [[ -d "$LIB_DIR" ]]; then
  for lib in "$LIB_DIR"/*; do
    [[ -f "$lib" ]] || continue
    sign_macho "$lib"
  done
fi
for entry in "${TOOLS_DIR}"/*; do
  [[ -f "$entry" ]] || continue
  sign_macho "$entry"
done

echo "✅ Библиотеки встроены и подписаны"