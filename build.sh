#!/usr/bin/env bash
# Construye el script distribuible (un solo archivo) a partir de los módulos en src/.
#
#   ./build.sh          genera Certkit-Blackforge-i18n.sh
#   ./build.sh --check  falla si el archivo generado no está al día con src/ (útil en CI)
set -euo pipefail

cd "$(dirname "$0")"
OUT="Certkit-Blackforge-i18n.sh"

# El orden importa solo para las variables globales (core.sh va primero)
MODULES=(core keytool csr ca formats letsencrypt pq main)

build() {
  printf '#!/bin/bash\n'
  printf '# =====================================================================\n'
  printf '#  Certkit-Blackforge - ARCHIVO GENERADO por build.sh, NO EDITAR.\n'
  printf '#  Edita los módulos en src/ y vuelve a correr ./build.sh\n'
  printf '# =====================================================================\n\n'
  printf 'set -euo pipefail\n'
  local m
  for m in "${MODULES[@]}"; do
    printf '\n# ----- src/%s.sh -----\n' "$m"
    grep -v '^# shellcheck shell=bash$' "src/$m.sh"
  done
  printf '\n# Ejecuta main solo si el archivo se corre directamente (no con "source", p. ej. en tests)\n'
  printf 'if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then\n  main "$@"\nfi\n'
}

# Verifica que todos los módulos existan y no queden fuera del build
for f in src/*.sh; do
  name="$(basename "$f" .sh)"
  [[ " ${MODULES[*]} " == *" $name "* ]] || { echo "build.sh: src/$name.sh no está en MODULES" >&2; exit 1; }
done

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
build > "$tmp"
bash -n "$tmp"

if [[ "${1:-}" == "--check" ]]; then
  if cmp -s "$tmp" "$OUT"; then
    echo "OK: $OUT está al día"
  else
    echo "ERROR: $OUT no corresponde a src/. Corre ./build.sh" >&2
    exit 1
  fi
else
  cp "$tmp" "$OUT"
  chmod +x "$OUT"
  echo "Generado $OUT ($(wc -l < "$OUT") líneas, ${#MODULES[@]} módulos)"
fi
