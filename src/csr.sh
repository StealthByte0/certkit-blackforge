# shellcheck shell=bash
# Solicitudes de certificado (CSR) simples y con SAN

function create_csr() {
 # Solicita al usuario información necesaria para generar un certificado
  read -p "Ingrese el nombre común (ej. www.ejemplo.com): " COMMON_NAME
  BITS_DEFAULT=2048
  read -p "Ingrese el número de bits [por defecto $BITS_DEFAULT]: " BITS
  BITS=${BITS:-$BITS_DEFAULT}
  ALGORITHM_DEFAULT=sha256
  read -p "Ingrese el algoritmo de cifrado [por defecto $ALGORITHM_DEFAULT]: " ALGORITHM
  ALGORITHM=${ALGORITHM:-$ALGORITHM_DEFAULT}

  # Valida que el nombre común sea un nombre de dominio válido
  if [[ -z "$COMMON_NAME" ]]; then
    echo -e "\033[31mError: se requiere el nombre común.\033[0m"
    return 1
  elif ! is_valid_domain "$COMMON_NAME"; then
    echo -e "\033[31mError: el nombre común no es un nombre de dominio válido.\033[0m"
    return 1
  fi

  # Verifica que los bits sean válidos
  if [[ ! "$BITS" =~ ^[0-9]+$ ]]; then
    echo -e "\033[31mError: el número de bits debe ser un entero positivo.\033[0m"
    return 1
  fi

  # Verifica que el algoritmo sea válido
  if [[ ! "$ALGORITHM" =~ ^(sha256|sha512)$ ]]; then
    echo -e "\033[31mError: el algoritmo de cifrado debe ser sha256 o sha512.\033[0m"
    return 1
  fi

  # Pedir Subject (DN) sin valores predefinidos
  collect_dn || return 1

  # Genera el certificado usando openssl
  if ! openssl req \
    -new \
    "-$ALGORITHM" \
    -nodes \
    -out "$COMMON_NAME.csr" \
    -newkey "rsa:$BITS" \
    -keyout "$COMMON_NAME.key" \
    -config <(printf "
[req]
default_bits = $BITS
prompt = no
default_md = $ALGORITHM
req_extensions = req_ext
distinguished_name = dn

[dn]
C=$DN_C
ST=$DN_ST
L=$DN_L
O=$DN_O
OU=$DN_OU
emailAddress=$DN_EMAIL
CN = $COMMON_NAME

[req_ext]
subjectAltName = @alt_names

[alt_names]
DNS.1 = $COMMON_NAME"); then
    echo -e "\033[31mError: no se pudo generar el certificado.\033[0m"
    return 1
  fi

chmod 600 "$COMMON_NAME.key"
echo -e "\033[32mCertificado generado exitosamente para $COMMON_NAME\033[0m"

echo -e "${RED}********************************************************************************************************${RESET} \n"
cat -- "$COMMON_NAME.csr"
echo -e "${RED}********************************************************************************************************${RESET} \n"
ls -la -- "$COMMON_NAME.csr" "$COMMON_NAME.key"
echo -e "${RED}********************************************************************************************************${RESET} \n"
 
}

# Función principal para crear un certificado SSL auto-firmado
function create_csr_san() {
  # Solicita la SAN principal y valida el nombre de dominio ingresado
  while true; do
    read -p "Ingresa el valor de la SAN principal: " san_principal
    if is_valid_domain "$san_principal"; then
      break
    else
      echo "Por favor, ingresa un nombre de dominio válido."
    fi
  done

  # Solicita el número de DNS y valida que sea un número entero positivo
  while true; do
    read -p "Ingresa el numero de dns: " dns_count
    if is_positive_integer "$dns_count"; then
      break
    else
      echo "Por favor, ingresa un número entero positivo."
    fi
  done

  # Construye la lista de Subject Alternative Names (SAN)
  alt_names="DNS.1=$san_principal"$'\n'
  for ((counter = 2; counter <= dns_count; counter++)); do
    while true; do
      read -p "Ingresa el valor del $counter dns: " dns_value
      if is_valid_domain "$dns_value"; then
        break
      else
        echo "Por favor, ingresa un nombre de dominio válido."
      fi
    done
    alt_names+="DNS.$counter=$dns_value"$'\n'
  done

  # Pedir Subject (DN) sin valores predefinidos
  collect_dn || return 1

  # Crea la configuración para OpenSSL
  openssl_config=$(cat <<-EOF
  [req]
  default_bits = 2048
  prompt = no
  default_md = sha256
  req_extensions = req_ext
  distinguished_name = dn
  [ dn ]
  C=$DN_C
  ST=$DN_ST
  L=$DN_L
  O=$DN_O
  OU=$DN_OU
  emailAddress=$DN_EMAIL
  CN = $san_principal
  [req_ext]
  subjectAltName = @alt_names
  [ alt_names ]
  $alt_names
EOF
  )

  # Crea el certificado SSL auto-firmado utilizando OpenSSL
  openssl req -new -sha256 -nodes -out "$san_principal.csr" -newkey rsa:2048 -keyout "$san_principal.key" -config <(echo "$openssl_config")
  chmod 600 "$san_principal.key"

  echo -e "${RED}********************************************************************************************************${RESET} \n"
  cat -- "$san_principal.csr"
  echo -e "${RED}********************************************************************************************************${RESET} \n"
  ls -la -- "$san_principal.csr" "$san_principal.key"
  echo -e "${RED}********************************************************************************************************${RESET} \n"
}
