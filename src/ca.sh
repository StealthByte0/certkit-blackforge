# shellcheck shell=bash
# CA local, certificados self-signed y de cliente (mTLS)

function create_self_signed_server() {
  echo -e "${CYAN}=== Certificado Self-Signed (Servidor) ===${RESET}"
  local cn days key_size out_dir
  cn="$(prompt_required 'Common Name (CN) ej: www.ejemplo.com')"
  days="$(prompt_default 'Días de validez' '365')"
  key_size="$(prompt_default 'Tamaño de llave RSA' '2048')"
  out_dir="$(prompt_default 'Directorio de salida' "$(pwd)/selfsigned_${cn}")"
  mkdir -p "$out_dir"

  local key="$out_dir/${cn}.key"
  local crt="$out_dir/${cn}.crt"

  openssl genrsa -out "$key" "$key_size"
  chmod 600 "$key"

  # Subject interactivo (C, ST, L, O, OU, emailAddress)
  local subj
  subj="$(build_subject "${cn}" '' '')"

  # Los navegadores modernos ignoran el CN: el SAN es obligatorio
  openssl req -new -x509 -key "$key" -out "$crt" -days "$days" -sha256 -subj "$subj" \
    -addext "subjectAltName=DNS:${cn}" \
    -addext "basicConstraints=critical,CA:FALSE" \
    -addext "keyUsage=critical,digitalSignature,keyEncipherment" \
    -addext "extendedKeyUsage=serverAuth"

  echo -e "${GREEN}Listo:${RESET}"
  echo -e "  - Key:  ${BLUE}$key${RESET}"
  echo -e "  - Cert: ${BLUE}$crt${RESET}"
}

function create_local_ca_root() {
  echo -e "${CYAN}=== Crear CA Local (Root) ===${RESET}"
  local name days key_size out_dir
  name="$(prompt_required 'Nombre de la CA (ej: Blackforge Root CA)')"
  days="$(prompt_default 'Días de validez' '3650')"
  key_size="$(prompt_default 'Tamaño de llave RSA' '4096')"
  out_dir="$(prompt_default 'Directorio de salida' "$(pwd)/ca_root")"
  mkdir -p "$out_dir"

  local key="$out_dir/ca_root.key"
  local crt="$out_dir/ca_root.crt"

  openssl genrsa -out "$key" "$key_size"
  chmod 600 "$key"

  # Subject interactivo (C, ST, L, O, OU, emailAddress)
  local subj
  subj="$(build_subject "${name}" "$name" 'PKI')"

  # Cert CA con basicConstraints CA:TRUE
  openssl req -x509 -new -nodes -key "$key" -sha256 -days "$days" -out "$crt" \
    -subj "$subj" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -addext "subjectKeyIdentifier=hash"

  echo -e "${GREEN}Listo:${RESET} CA Root creada:"
  echo -e "  - Key:  ${BLUE}$key${RESET}"
  echo -e "  - Cert: ${BLUE}$crt${RESET}"
}

function create_client_cert_mtls() {
  echo -e "${CYAN}=== Certificado Cliente (mTLS) firmado por CA local ===${RESET}"
  local ca_crt ca_key cn days out_dir key_size
  ca_crt="$(prompt_required 'Ruta CA Root cert (ca_root.crt)')"
  ca_key="$(prompt_required 'Ruta CA Root key  (ca_root.key)')"
  cn="$(prompt_required 'CN del cliente (ej: usuario01)')"
  days="$(prompt_default 'Días de validez' '825')"
  key_size="$(prompt_default 'Tamaño de llave RSA' '2048')"
  out_dir="$(prompt_default 'Directorio de salida' "$(pwd)/client_${cn}")"
  mkdir -p "$out_dir"

  local key="$out_dir/${cn}.key"
  local csr="$out_dir/${cn}.csr"
  local crt="$out_dir/${cn}.crt"

  [[ -f "$ca_crt" && -f "$ca_key" ]] || { echo -e "${RED}Error:${RESET} No existe $ca_crt o $ca_key"; return 1; }

  openssl genrsa -out "$key" "$key_size"
  chmod 600 "$key"

  # Subject interactivo (C, ST, L, O, OU, emailAddress)
  local subj
  subj="$(build_subject "${cn}" '' 'Clients')"

  openssl req -new -key "$key" -out "$csr" -subj "$subj"

  # Firmar con EKU clientAuth
  openssl x509 -req -in "$csr" -CA "$ca_crt" -CAkey "$ca_key" -CAcreateserial \
    -out "$crt" -days "$days" -sha256 \
    -extfile <(printf "basicConstraints=CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=clientAuth\nsubjectKeyIdentifier=hash")

  echo -e "${GREEN}Listo:${RESET}"
  echo -e "  - Key:  ${BLUE}$key${RESET}"
  echo -e "  - CSR:  ${BLUE}$csr${RESET}"
  echo -e "  - Cert: ${BLUE}$crt${RESET}"
}
