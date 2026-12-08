#!/usr/bin/env bash
# Pruebas de humo de Certkit-Blackforge. No requieren root ni internet.
#   ./tests/run.sh
# Carga el script generado con "source" (main no se ejecuta) y alimenta las respuestas por stdin.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/build.sh" >/dev/null

# shellcheck source=/dev/null
source "$ROOT/Certkit-Blackforge-i18n.sh"
set +e +u +o pipefail
trap - INT

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK" || exit 1

PASS=0 FAIL=0
ok()   { PASS=$((PASS+1)); printf '  \033[32mPASS\033[0m %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  \033[31mFAIL\033[0m %s\n' "$1"; }
check() { local name="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi; }
check_not() { local name="$1"; shift; if "$@" >/dev/null 2>&1; then bad "$name"; else ok "$name"; fi; }
perm600() { [[ "$(stat -c '%a' "$1")" == "600" ]]; }

echo "== Validaciones"
check "dominio normal válido"          is_valid_domain www.ejemplo.com
check "wildcard válido"                is_valid_domain '*.ejemplo.com'
check_not "dominio inválido rechazado" is_valid_domain 'mal dominio!!'
check "entero positivo"                is_positive_integer 42
check_not "cero rechazado"             is_positive_integer 0
v="$(printf 'malo.txt\nbueno.key\n' | validate_input '> ' '.key' 2>/dev/null)"
check "validate_input no mezcla errores en el valor" test "$v" = "bueno.key"
s="$(printf 'MX\n\n\nAcme/Labs\n\n\n' | build_subject www.ejemplo.com 2>/dev/null)"
check "build_subject arma y escapa el DN" test "$s" = '/C=MX/O=Acme\/Labs/CN=www.ejemplo.com'

echo "== EOF en prompts (Ctrl-D) no se cuelga"
check_not "prompt_required aborta con EOF" timeout 5 bash -c "$(declare -f prompt_required); prompt_required x < /dev/null"
check_not "create_csr aborta con EOF a mitad" timeout 10 bash -c "source '$ROOT/Certkit-Blackforge-i18n.sh'; set +e; printf 'eof.ejemplo.com\n\n\n' | create_csr"

echo "== run_action: un error no termina el programa"
out="$( (printf 'dominio inválido!!\n' | run_action create_csr; echo SIGUE) 2>&1 )"
check "regresa al menú tras error" grep -q SIGUE <<< "$out"

echo "== CSR"
printf '*.ejemplo.com\n\n\nMX\nCDMX\nCDMX\nAcme\nTI\na@b.c\n' | run_action create_csr >/dev/null 2>&1
check "CSR wildcard generada"  openssl req -in '*.ejemplo.com.csr' -noout -verify
check "llave CSR con 600"      perm600 '*.ejemplo.com.key'
printf 'web.ejemplo.com\n2\nalt.ejemplo.com\nMX\nCDMX\nCDMX\nAcme\nTI\na@b.c\n' | run_action create_csr_san >/dev/null 2>&1
check "CSR SAN incluye ambos DNS" bash -c "openssl req -in web.ejemplo.com.csr -noout -text | grep -q 'DNS:alt.ejemplo.com'"

echo "== CA local, self-signed y mTLS"
printf 'Test Root CA\n\n2048\n%s/ca\nMX\n\n\n\n\n\n' "$WORK" | create_local_ca_root >/dev/null 2>&1
check "CA con CA:TRUE" bash -c "openssl x509 -in ca/ca_root.crt -noout -ext basicConstraints | grep -q 'CA:TRUE'"
check "llave CA con 600" perm600 ca/ca_root.key
printf 'www.ejemplo.com\n\n2048\n%s/ss\n\n\n\n\n\n\n' "$WORK" | create_self_signed_server >/dev/null 2>&1
check "self-signed con SAN" bash -c "openssl x509 -in ss/www.ejemplo.com.crt -noout -ext subjectAltName | grep -q 'DNS:www.ejemplo.com'"
printf '%s/ca/ca_root.crt\n%s/ca/ca_root.key\nuser01\n\n2048\n%s/cl\n\n\n\n\n\n\n' "$WORK" "$WORK" "$WORK" | create_client_cert_mtls >/dev/null 2>&1
check "cert mTLS firmado por la CA" openssl verify -CAfile ca/ca_root.crt cl/user01.crt
check "cert mTLS con clientAuth" bash -c "openssl x509 -in cl/user01.crt -noout -ext extendedKeyUsage | grep -q 'Client Authentication'"

echo "== PEM"
cp cl/user01.key k.key; cp cl/user01.crt c.cer; cp ca/ca_root.crt r.cer; cp ca/ca_root.crt i.cer
printf 'k.key\nc.cer\ni.cer\nr.cer\n' | create_pem >/dev/null 2>&1
check "PEM con llave + 3 certificados" bash -c "[[ \$(grep -c 'BEGIN CERTIFICATE' certificado.pem) == 3 ]] && grep -q 'PRIVATE KEY' certificado.pem"

echo "== Post-cuántico (híbrido dual-stack)"
if pq_supported; then
  printf '1\npq.ejemplo.com\napi.ejemplo.com,10.0.0.5\n\n\n2\n%s/pq\ns\n' "$WORK" | menu_pq_hybrid > pq.log 2>&1
  check "cadena clásica ECDSA verifica" openssl verify -CAfile pq/classic/ca.crt pq/classic/server.crt
  check "cadena ML-DSA-65 verifica"     openssl verify -CAfile pq/pq/ca.crt pq/pq/server.crt
  check "cert PQ usa ML-DSA-65"         bash -c "openssl x509 -in pq/pq/server.crt -noout -text | grep -q 'Signature Algorithm: ML-DSA-65'"
  check "SAN con DNS e IP"              bash -c "openssl x509 -in pq/pq/server.crt -noout -ext subjectAltName | grep -q 'IP Address:10.0.0.5'"
  check "handshake: ML-DSA + X25519MLKEM768" bash -c "grep -q 'Peer signature type: mldsa65' pq.log && grep -q 'X25519MLKEM768' pq.log"
  check "handshake: cliente clásico ECDSA"   grep -q 'ecdsa_secp384r1_sha384' pq.log
  check "llaves PQ con 600" bash -c "$(declare -f perm600); perm600 pq/pq/server.key && perm600 pq/classic/ca.key"
else
  echo "  SKIP (OpenSSL < 3.5: $(openssl version))"
fi

echo ""
echo "Resultado: $PASS pasaron, $FAIL fallaron"
(( FAIL == 0 ))
