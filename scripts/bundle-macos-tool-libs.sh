#!/usr/bin/env bash
# Copy Homebrew-linked dylibs next to bundled i2pd-tools and rewrite load paths.
# Usage: ./scripts/bundle-macos-tool-libs.sh "/path/to/I2P Daemon GUI.app/Contents/Resources/tools"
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

bundle_deps() {
  local target="$1"
  is_mach_o "$target" || return 0

  local dep base dest_id
  while IFS= read -r dep; do
    [[ -z "$dep" ]] && continue
    case "$dep" in
      /opt/homebrew/*|/usr/local/*) ;;
      *) continue ;;
    esac
    if [[ ! -f "$dep" ]]; then
      echo "⚠️  Пропуск отсутствующей библиотеки: $dep" >&2
      continue
    fi

    base="$(basename "$dep")"
    dest_id="@loader_path/lib/${base}"

    if [[ ! -f "${LIB_DIR}/${base}" ]]; then
      cp -fL "$dep" "${LIB_DIR}/${base}"
      chmod 755 "${LIB_DIR}/${base}"
      xattr -cr "${LIB_DIR}/${base}" 2>/dev/null || true
      install_name_tool -id "$dest_id" "${LIB_DIR}/${base}" 2>/dev/null || true
      bundle_deps "${LIB_DIR}/${base}"
    fi

    install_name_tool -change "$dep" "$dest_id" "$target" 2>/dev/null || true
  done < <(otool -L "$target" | tail -n +2 | awk '{print $1}' | grep -E '^/(opt/homebrew|usr/local)/' || true)
}

echo "📦 Встраивание Homebrew-библиотек в ${LIB_DIR}..."

for entry in "${TOOLS_DIR}"/*; do
  [[ -f "$entry" ]] || continue
  [[ "$(basename "$entry")" == "lib" ]] && continue
  is_mach_o "$entry" || continue
  echo "   • $(basename "$entry")"
  bundle_deps "$entry"
done

echo "✅ Библиотеки встроены"