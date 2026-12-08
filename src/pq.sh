# shellcheck shell=bash
# Certificados híbridos post-cuánticos (ML-DSA + ECDSA; compuestos vía oqs-provider)

function pq_supported() {
  openssl list -signature-algorithms 2>/dev/null | grep -q 'ML-DSA-65'
}

# Lista algoritmos compuestos/híbridos que expone oqs-provider (si está instalado)
function pq_composite_algs() {
  openssl list -signature-algorithms -provider default -provider oqsprovider 2>/dev/null \
    | grep -i '@ oqsprovider' \
    | grep -ioE '\b(p256|p384|p521|rsa3072|ed25519|ed448|bp256|bp384)_mldsa[0-9]+\b|\bmldsa[0-9]+_(p256|p384|p521|rsa[0-9a-z]+|ed25519|ed448|bp256|bp384)[a-z0-9_]*\b' \
    | sort -u || true
}

# Emite: CA raíz + certificado de servidor (SAN) con el algoritmo indicado. Uso:
#   pq_issue_chain <dir> <genpkey-args> <cn> <sans_csv> <days_ca> <days_leaf> <ca_name> [extra openssl args...]
function pq_issue_chain() {
  local dir="$1" alg="$2" cn="$3" sans="$4" days_ca="$5" days_leaf="$6" ca_name="$7"; shift 7
  local -a extra=("$@")
  local -a gen md=()
  IFS=' ' read -r -a gen <<< "$alg"
  [[ "$alg" == *"ec_paramgen_curve:P-384"* ]] && md=(-sha384)   # ML-DSA no usa digest externo

  mkdir -p "$dir"
  ( umask 077
    openssl genpkey "${extra[@]}" "${gen[@]}" -out "$dir/ca.key"
    openssl genpkey "${extra[@]}" "${gen[@]}" -out "$dir/server.key" )

  openssl req "${extra[@]}" "${md[@]}" -x509 -new -key "$dir/ca.key" -out "$dir/ca.crt" -days "$days_ca" \
    -subj "/O=${ca_name}/CN=${ca_name}" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -addext "subjectKeyIdentifier=hash" || return 1

  openssl req "${extra[@]}" "${md[@]}" -new -key "$dir/server.key" -out "$dir/server.csr" -subj "/CN=${cn}" || return 1

  local san_ext="" d
  local IFS=','
  for d in $sans; do
    d="${d// /}"
    [[ -z "$d" ]] && continue
    if [[ "$d" =~ ^[0-9.]+$ || "$d" == *:* ]]; then san_ext+="IP:${d},"; else san_ext+="DNS:${d},"; fi
  done
  san_ext="${san_ext%,}"

  openssl x509 "${extra[@]}" "${md[@]}" -req -in "$dir/server.csr" -CA "$dir/ca.crt" -CAkey "$dir/ca.key" -CAcreateserial \
    -out "$dir/server.crt" -days "$days_leaf" \
    -extfile <(printf "basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid\nsubjectAltName=%s\n" "$san_ext") \
    >/dev/null 2>&1 || return 1

  cat "$dir/server.crt" "$dir/ca.crt" > "$dir/fullchain.pem"
  openssl verify "${extra[@]}" -CAfile "$dir/ca.crt" "$dir/server.crt" >/dev/null || return 1
}

function pq_ask_common() {
  PQ_CN="$(prompt_required "$(ui 'Common Name (CN) ej: www.ejemplo.com' 'Common Name (CN) e.g. www.example.com')")"
  if ! is_valid_domain "$PQ_CN"; then
    echo -e "${RED}$(ui 'Dominio inválido.' 'Invalid domain.')${RESET}"; return 1
  fi
  PQ_SANS="$(prompt_default "$(ui 'SANs extra separados por coma (DNS o IP)' 'Extra SANs, comma separated (DNS or IP)')" "")"
  PQ_SANS="${PQ_CN}${PQ_SANS:+,${PQ_SANS}}"
  PQ_DAYS="$(prompt_default "$(ui 'Días de validez del certificado' 'Certificate validity (days)')" '365')"
  PQ_CA_NAME="$(prompt_default "$(ui 'Nombre de la CA' 'CA name')" 'Blackforge PQ Root CA')"
  is_positive_integer "$PQ_DAYS" || { echo -e "${RED}$(ui 'Días inválidos.' 'Invalid days.')${RESET}"; return 1; }
}

function pq_dual_stack() {
  echo -e "${CYAN}=== $(ui 'Híbrido dual-stack: ECDSA P-384 + ML-DSA' 'Dual-stack hybrid: ECDSA P-384 + ML-DSA') ===${RESET}"
  if ! pq_supported; then
    echo -e "${RED}$(ui 'Tu OpenSSL no soporta ML-DSA. Se requiere OpenSSL >= 3.5 (tienes:' 'Your OpenSSL lacks ML-DSA. OpenSSL >= 3.5 required (you have:')${RESET} $(openssl version))"
    return 1
  fi
  pq_ask_common || return 1

  echo ""
  echo -e "$(ui 'Nivel de seguridad ML-DSA:' 'ML-DSA security level:')"
  echo -e "  ${YELLOW}[1]${RESET} ML-DSA-44 (NIST nivel 2)"
  echo -e "  ${YELLOW}[2]${RESET} ML-DSA-65 (NIST nivel 3) $(ui '<- recomendado' '<- recommended')"
  echo -e "  ${YELLOW}[3]${RESET} ML-DSA-87 (NIST nivel 5)"
  local lvl mldsa
  read -r -p "> [2]: " lvl || true
  case "${lvl:-2}" in 1) mldsa="ML-DSA-44" ;; 3) mldsa="ML-DSA-87" ;; *) mldsa="ML-DSA-65" ;; esac

  local out_dir
  out_dir="$(prompt_default "$(ui 'Directorio de salida' 'Output directory')" "$(pwd)/pq_hybrid_${PQ_CN//\*/wildcard}")"
  mkdir -p "$out_dir"

  echo -e "${YELLOW}[*]${RESET} $(ui 'Generando cadena clásica (ECDSA P-384)...' 'Issuing classic chain (ECDSA P-384)...')"
  pq_issue_chain "$out_dir/classic" "-algorithm EC -pkeyopt ec_paramgen_curve:P-384" \
    "$PQ_CN" "$PQ_SANS" 3650 "$PQ_DAYS" "${PQ_CA_NAME} (ECDSA)" || return 1

  echo -e "${YELLOW}[*]${RESET} $(ui 'Generando cadena post-cuántica' 'Issuing post-quantum chain') (${mldsa})..."
  pq_issue_chain "$out_dir/pq" "-algorithm ${mldsa}" \
    "$PQ_CN" "$PQ_SANS" 3650 "$PQ_DAYS" "${PQ_CA_NAME} (${mldsa})" || return 1

  # Ejemplos de configuración de servidor
  cat > "$out_dir/SERVER-CONFIG.txt" <<EOF
# Certkit-Blackforge - $(ui 'certificado híbrido post-cuántico' 'post-quantum hybrid certificate') (${PQ_CN})
# classic/  -> ECDSA P-384   (clientes actuales / legacy clients)
# pq/       -> ${mldsa}      (clientes con soporte ML-DSA / ML-DSA capable clients)

## $(ui 'Prueba rápida con OpenSSL' 'Quick test with OpenSSL') (>= 3.5)
openssl s_server -accept 8443 -www \\
  -cert  pq/server.crt      -key  pq/server.key      -cert_chain  pq/ca.crt \\
  -dcert classic/server.crt -dkey classic/server.key -dcert_chain classic/ca.crt \\
  -groups X25519MLKEM768:X25519

openssl s_client -connect localhost:8443 -CAfile pq/ca.crt -sigalgs ${mldsa,,} -groups X25519MLKEM768 </dev/null
openssl s_client -connect localhost:8443 -CAfile classic/ca.crt -sigalgs ecdsa_secp384r1_sha384 </dev/null

## nginx (>= 1.27 compilado con OpenSSL >= 3.5)
ssl_protocols TLSv1.3;
ssl_certificate     ${out_dir}/pq/fullchain.pem;
ssl_certificate_key ${out_dir}/pq/server.key;
ssl_certificate     ${out_dir}/classic/fullchain.pem;
ssl_certificate_key ${out_dir}/classic/server.key;
ssl_ecdh_curve X25519MLKEM768:X25519:secp384r1;

## Apache httpd (mod_ssl con OpenSSL >= 3.5)
SSLCertificateFile    ${out_dir}/pq/fullchain.pem
SSLCertificateKeyFile ${out_dir}/pq/server.key
SSLCertificateFile    ${out_dir}/classic/fullchain.pem
SSLCertificateKeyFile ${out_dir}/classic/server.key
SSLOpenSSLConfCmd Groups X25519MLKEM768:X25519:secp384r1

# $(ui 'NOTA: los navegadores aún no confían en CAs ML-DSA; hoy la cadena PQ es para clientes/servicios internos.' 'NOTE: browsers do not trust ML-DSA CAs yet; today the PQ chain is for internal clients/services.')
EOF

  echo -e "${GREEN}$(ui 'Listo' 'Done'):${RESET} ${BLUE}$out_dir${RESET}"
  echo -e "  classic/  ca.crt server.crt server.key fullchain.pem  (ECDSA P-384)"
  echo -e "  pq/       ca.crt server.crt server.key fullchain.pem  (${mldsa})"
  echo -e "  SERVER-CONFIG.txt  (nginx / Apache / openssl s_server)"
  echo ""
  local t
  read -r -p "$(ui '¿Probar handshake TLS 1.3 híbrido en local ahora? [s/N]: ' 'Test a local hybrid TLS 1.3 handshake now? [y/N]: ')" t || true
  [[ "$t" =~ ^[sSyY]$ ]] && pq_selftest "$out_dir" "$mldsa"
  return 0
}

# Levanta s_server con ambas cadenas en un puerto local y verifica cuál se negocia
function pq_selftest() {
  local dir="$1" mldsa="$2" port=$(( 20000 + RANDOM % 20000 ))
  ensure_command timeout coreutils || return 1

  ( cd "$dir" && exec openssl s_server -accept "127.0.0.1:$port" -naccept 2 -quiet \
      -cert pq/server.crt -key pq/server.key -cert_chain pq/ca.crt \
      -dcert classic/server.crt -dkey classic/server.key -dcert_chain classic/ca.crt \
      -groups X25519MLKEM768:X25519 ) >/dev/null 2>&1 &
  local srv=$!
  sleep 1

  local out ok=0
  echo -e "${YELLOW}[*]${RESET} $(ui 'Cliente PQ' 'PQ client') (${mldsa} + X25519MLKEM768):"
  out="$(timeout 10 openssl s_client -connect "127.0.0.1:$port" -servername "${PQ_CN//\*/test}" \
          -CAfile "$dir/pq/ca.crt" -sigalgs "${mldsa,,}" -groups X25519MLKEM768 </dev/null 2>&1 || true)"
  echo "$out" | grep -E 'Negotiated TLS1.3 group|Peer signature type|Verify return code' | sed 's/^/    /'
  echo "$out" | grep -q 'Verify return code: 0' || ok=1

  echo -e "${YELLOW}[*]${RESET} $(ui 'Cliente clásico' 'Classic client') (ECDSA):"
  out="$(timeout 10 openssl s_client -connect "127.0.0.1:$port" -servername "${PQ_CN//\*/test}" \
          -CAfile "$dir/classic/ca.crt" -sigalgs ecdsa_secp384r1_sha384:ecdsa_secp256r1_sha256 -groups X25519 </dev/null 2>&1 || true)"
  echo "$out" | grep -E 'Negotiated TLS1.3 group|Peer signature type|Verify return code' | sed 's/^/    /'
  echo "$out" | grep -q 'Verify return code: 0' || ok=1

  kill "$srv" 2>/dev/null || true
  wait "$srv" 2>/dev/null || true
  if (( ok == 0 )); then
    echo -e "${GREEN}$(ui 'Handshake híbrido OK en ambos tipos de cliente.' 'Hybrid handshake OK for both client types.')${RESET}"
  else
    echo -e "${RED}$(ui 'Alguna verificación falló, revisa la salida.' 'A verification failed, check the output.')${RESET}"
    return 1
  fi
}

function pq_composite() {
  echo -e "${CYAN}=== $(ui 'Certificado compuesto (un solo cert clásico+PQ) vía oqs-provider' 'Composite certificate (single classic+PQ cert) via oqs-provider') ===${RESET}"
  local -a algs=()
  mapfile -t algs < <(pq_composite_algs)
  if (( ${#algs[@]} == 0 )); then
    echo -e "${RED}$(ui 'No encontré oqs-provider con algoritmos compuestos.' 'oqs-provider with composite algorithms not found.')${RESET}"
    echo -e "$(ui 'Instálalo desde' 'Install it from') https://github.com/open-quantum-safe/oqs-provider"
    echo -e "$(ui 'Nota: los certificados compuestos son un borrador IETF; casi ningún cliente los valida todavía. Para producción usa el modo dual-stack.' 'Note: composite certificates are an IETF draft; almost no client validates them yet. For production use dual-stack mode.')"
    return 1
  fi

  echo -e "$(ui 'Algoritmos compuestos disponibles:' 'Available composite algorithms:')"
  local i
  for i in "${!algs[@]}"; do echo -e "  ${YELLOW}[$((i+1))]${RESET} ${algs[$i]}"; done
  local pick
  read -r -p "> [1]: " pick || true
  pick="${pick:-1}"
  is_positive_integer "$pick" && (( pick <= ${#algs[@]} )) || { echo -e "${RED}$(ui 'Opción inválida.' 'Invalid option.')${RESET}"; return 1; }
  local alg="${algs[$((pick-1))]}"

  pq_ask_common || return 1
  local out_dir
  out_dir="$(prompt_default "$(ui 'Directorio de salida' 'Output directory')" "$(pwd)/pq_composite_${PQ_CN//\*/wildcard}_${alg}")"

  pq_issue_chain "$out_dir" "-algorithm ${alg}" "$PQ_CN" "$PQ_SANS" 3650 "$PQ_DAYS" "${PQ_CA_NAME} (${alg})" \
    -provider default -provider oqsprovider || return 1

  echo -e "${GREEN}$(ui 'Listo' 'Done'):${RESET} ${BLUE}$out_dir${RESET}  (ca.crt server.crt server.key fullchain.pem, ${alg})"
  echo -e "${YELLOW}$(ui 'Para usarlo, el servidor y el cliente deben cargar oqs-provider.' 'Server and client must load oqs-provider to use it.')${RESET}"
}

function menu_pq_hybrid() {
  echo -e "${CYAN}=== $(ui 'Certificados híbridos post-cuánticos' 'Post-quantum hybrid certificates') ===${RESET}"
  echo -e "OpenSSL: $(openssl version)"
  echo ""
  echo -e "  ${YELLOW}[1]${RESET} $(ui 'Dual-stack: CA + servidor ECDSA P-384 y ML-DSA (recomendado, OpenSSL >= 3.5)' 'Dual-stack: CA + server ECDSA P-384 and ML-DSA (recommended, OpenSSL >= 3.5)')"
  echo -e "  ${YELLOW}[2]${RESET} $(ui 'Compuesto: un solo certificado clásico+ML-DSA (experimental, oqs-provider)' 'Composite: single classic+ML-DSA certificate (experimental, oqs-provider)')"
  echo -e "  ${YELLOW}[3]${RESET} $(ui 'Volver' 'Back')"
  local c
  read -r -p "> " c || true
  case "$c" in
    1) pq_dual_stack ;;
    2) pq_composite ;;
    *) return 0 ;;
  esac
}
