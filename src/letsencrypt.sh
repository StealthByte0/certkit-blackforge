# shellcheck shell=bash
# Let's Encrypt (ACME): firmar CSR y wildcard DNS-01

function ensure_acme_client() {
  # Prefer certbot; fallback to acme.sh
  if command -v certbot >/dev/null 2>&1; then
    echo "certbot"
    return 0
  fi

  local pm
  pm="$(detect_pkg_manager)"
  if [[ "$pm" != "unknown" ]]; then
    # Intentar instalar certbot por gestor de paquetes
    case "$pm" in
      apt-get) install_packages "$pm" "certbot" >/dev/null 2>&1 || true ;;
      dnf|yum) install_packages "$pm" "certbot" >/dev/null 2>&1 || true ;;
      pacman)  install_packages "$pm" "certbot" >/dev/null 2>&1 || true ;;
      zypper)  install_packages "$pm" "certbot" >/dev/null 2>&1 || true ;;
      apk)     install_packages "$pm" "certbot" >/dev/null 2>&1 || true ;;
    esac
  fi

  if command -v certbot >/dev/null 2>&1; then
    echo "certbot"
    return 0
  fi

  # Fallback: acme.sh (muy portable)
  if [[ -x "$HOME/.acme.sh/acme.sh" ]]; then
    echo "acme.sh"
    return 0
  fi

  if command -v curl >/dev/null 2>&1; then
    printf "${YELLOW}[*]${RESET} Instalando acme.sh en %s/.acme.sh ...\n" "$HOME" >&2
    curl -fsSL https://get.acme.sh | sh >/dev/null 2>&1 || return 1
    echo "acme.sh"
    return 0
  fi

  return 1
}

function le_sign_csr() {
  # Reemplazo: firmar CSR con Let's Encrypt (ACME)
  echo -n "Ingresa la ruta al archivo .csr (PEM o DER): "
  read -r csr_file

  if [ ! -f "$csr_file" ]; then
    echo -e "${RED}Error:${RESET} No se encontró el archivo $csr_file."
    return 1
  fi

  local acme
  acme="$(ensure_acme_client)" || {
    echo -e "${RED}Error:${RESET} No pude preparar un cliente ACME (certbot/acme.sh)."
    return 1
  }

  echo -e "${YELLOW}[*]${RESET} Cliente ACME seleccionado: ${BLUE}${acme}${RESET}"
  echo -e "${PURPLE}Nota:${RESET} Let's Encrypt validará el/los dominios del CSR (CN/SAN). Necesitas que el servidor sea accesible para el challenge HTTP-01 o usar webroot."
  echo

  local mode
  read -r -p "Modo de validación (1=standalone (abre puerto 80), 2=webroot): " mode
  mode="${mode:-1}"

  local out_dir
  out_dir="$(pwd)/letsencrypt_$(date +%Y%m%d_%H%M%S)"
  mkdir -p "$out_dir"

  local cert_path="$out_dir/cert.pem"
  local chain_path="$out_dir/chain.pem"
  local fullchain_path="$out_dir/fullchain.pem"

  if [[ "$acme" == "certbot" ]]; then
    local email
    email="$(prompt_required "Email para registro/avisos Let's Encrypt")"

    if [[ "$mode" == "2" ]]; then
      local webroot
      webroot="$(prompt_required "Ruta webroot (donde vive .well-known), ej. /var/www/html")"

      certbot certonly --non-interactive --agree-tos --email "$email" \
        --csr "$csr_file" --webroot -w "$webroot" \
        --cert-path "$cert_path" --chain-path "$chain_path" --fullchain-path "$fullchain_path"
    else
      # standalone
      certbot certonly --non-interactive --agree-tos --email "$email" \
        --csr "$csr_file" --standalone \
        --cert-path "$cert_path" --chain-path "$chain_path" --fullchain-path "$fullchain_path"
    fi
  else
    local acme_sh="$HOME/.acme.sh/acme.sh"
    chmod +x "$acme_sh" >/dev/null 2>&1 || true

    if [[ "$mode" == "2" ]]; then
      local webroot
      webroot="$(prompt_required "Ruta webroot (donde vive .well-known), ej. /var/www/html")"
      "$acme_sh" --signcsr --server letsencrypt --csr "$csr_file" -w "$webroot" --home "$HOME/.acme.sh" --cert-file "$cert_path" --ca-file "$chain_path" --fullchain-file "$fullchain_path"
    else
      "$acme_sh" --signcsr --server letsencrypt --csr "$csr_file" --standalone --home "$HOME/.acme.sh" --cert-file "$cert_path" --ca-file "$chain_path" --fullchain-file "$fullchain_path"
    fi
  fi

  if [[ -s "$fullchain_path" && -s "$cert_path" ]]; then
    echo -e "${GREEN}Éxito:${RESET} Certificados generados en: ${BLUE}$out_dir${RESET}"
    echo -e "  - Cert:       $cert_path"
    echo -e "  - Chain:      $chain_path"
    echo -e "  - Fullchain:  $fullchain_path"
  else
    echo -e "${RED}Error:${RESET} No se generaron los archivos esperados. Revisa la salida del cliente ACME."
    return 1
  fi
}

# Nuevas funciones: tipos de certificados adicionales

function le_wildcard_dns01() {
  echo -e "${CYAN}=== Wildcard Let's Encrypt (DNS-01) ===${RESET}"
  echo -e "${YELLOW}Nota:${RESET} Para wildcard (*.dominio.com) se requiere DNS-01. Aquí usamos ${GREEN}acme.sh${RESET}."

  ensure_command curl || return 1
  ensure_command socat || return 1

  # Instalar acme.sh si no existe
  if [[ ! -x "$HOME/.acme.sh/acme.sh" ]]; then
    curl -fsSL https://get.acme.sh | sh || return 1
  fi
  local acme_sh="$HOME/.acme.sh/acme.sh"
  local manual_flag="--yes-I-know-dns-manual-mode-enough-go-ahead-please"

  local domain out_dir
  domain="$(prompt_required 'Dominio wildcard (ej: *.ejemplo.com)')"
  out_dir="$(prompt_default 'Directorio de salida' "$(pwd)/letsencrypt_wildcard")"
  mkdir -p "$out_dir"

  echo -e "${YELLOW}acme.sh mostrará el/los registros TXT (_acme-challenge) que debes crear en tu DNS.${RESET}"

  # Paso 1: pedir el challenge (en modo manual acme.sh termina con código != 0 a propósito)
  "$acme_sh" --issue --server letsencrypt --dns -d "$domain" "$manual_flag" || true

  echo ""
  echo -e "${BLUE}Crea el/los TXT, espera a que propaguen (dig TXT _acme-challenge.<dominio>) y presiona Enter...${RESET}"
  read -r _ || true

  # Paso 2: validar y emitir
  if ! "$acme_sh" --renew --server letsencrypt -d "$domain" "$manual_flag"; then
    echo -e "${RED}Error:${RESET} Let's Encrypt no pudo validar el TXT. Revisa la propagación DNS e intenta de nuevo."
    return 1
  fi

  # Instalar cert a salida
  "$acme_sh" --install-cert -d "$domain" \
    --key-file "$out_dir/privkey.pem" \
    --fullchain-file "$out_dir/fullchain.pem" \
    --cert-file "$out_dir/cert.pem" \
    --ca-file "$out_dir/chain.pem"
  chmod 600 "$out_dir/privkey.pem"

  echo -e "${GREEN}Éxito:${RESET} Certificados en: ${BLUE}$out_dir${RESET}"
}

# Certificados híbridos post-cuánticos
#
#  Modo 1 (dual-stack, OpenSSL >= 3.5 nativo):
#    Para el mismo dominio se emiten DOS cadenas: una clásica (ECDSA P-384) y una PQ (ML-DSA, FIPS 204).
#    El servidor carga ambas; el cliente que anuncia ML-DSA recibe la cadena PQ y el resto la clásica.
#    El intercambio de llaves TLS 1.3 es híbrido (X25519MLKEM768, default en OpenSSL 3.5).
#  Modo 2 (compuesto, requiere oqs-provider):
#    Un solo certificado cuya llave/firma combina un algoritmo clásico y ML-DSA (draft IETF lamps-pq-composite).
