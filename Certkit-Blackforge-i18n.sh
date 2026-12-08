#!/bin/bash

set -euo pipefail
IFS=$'\n\t'

# Runner (we require root, so no sudo is needed)
SUDO=""

# Colors
PURPLE=$(tput setaf 125 2>/dev/null || true) # Definir un color púrpura
RED=$(tput setaf 1 2>/dev/null || true) # Definir un color rojo
GREEN=$(tput setaf 2 2>/dev/null || true) # Definir un color verde
WHITE=$(tput setaf 7 2>/dev/null || true) # Definir un color blanco
CYAN=$(tput setaf 5 2>/dev/null || true) # Definir un color cian
YELLOW=$(tput setaf 3 2>/dev/null || true) # Definir un color amarillo
BLUE=$(tput setaf 4 2>/dev/null || true) # Definir un color azul
RESET=$(tput sgr0 2>/dev/null || true) # Restablecer todos los colores


# UI Language (default Spanish). Choose at startup.
LANG_UI="es"

function choose_language() {
  clear || true
  echo -e "${PURPLE}Certkit-Blackforge${RESET}"
  echo -e "${CYAN}Author: – ラストドラゴン  (@Bl4ckd34thz) | X: https://x.com/bl4ckd34thz${RESET}"
  echo ""
  echo -e "${YELLOW}[1]${RESET} Español"
  echo -e "${YELLOW}[2]${RESET} English"
  echo ""
  read -r -p "Selecciona idioma / Select language [1-2] (default=1): " _lang || true
  case "${_lang:-1}" in
    2|en|EN|english|English) LANG_UI="en" ;;
    *) LANG_UI="es" ;;
  esac
}

# Text helper (minimal i18n)
function ui() {
  # usage: ui "es text" "en text"
  if [[ "${LANG_UI}" == "en" ]]; then
    printf "%s" "$2"
  else
    printf "%s" "$1"
  fi
}


# Función para manejar la señal INT (Ctrl-C)
function ctrl_c() {
  printf "
${YELLOW}[*]${RESET} ${BLUE}$(ui 'Finalizando ejecución del programa...' 'Ending program execution...')${RESET}
"
  tput cnorm 2>/dev/null || true
  exit 0
}

trap ctrl_c INT

# Función para verificar y descargar dependencias
function detect_pkg_manager() {
  # Returns package manager command name via echo: apt-get, dnf, yum, pacman, zypper, apk, emerge, brew, unknown
  if command -v apt-get >/dev/null 2>&1; then echo "apt-get"; return; fi
  if command -v dnf >/dev/null 2>&1; then echo "dnf"; return; fi
  if command -v yum >/dev/null 2>&1; then echo "yum"; return; fi
  if command -v pacman >/dev/null 2>&1; then echo "pacman"; return; fi
  if command -v zypper >/dev/null 2>&1; then echo "zypper"; return; fi
  if command -v apk >/dev/null 2>&1; then echo "apk"; return; fi
  if command -v emerge >/dev/null 2>&1; then echo "emerge"; return; fi
  if command -v brew >/dev/null 2>&1; then echo "brew"; return; fi
  echo "unknown"
}

function install_packages() {
  local pm="$1"; shift
  local pkgs=("$@")

  case "$pm" in
    apt-get)
      ${SUDO}apt-get update -y >/dev/null 2>&1 || true
      ${SUDO}apt-get install -y "${pkgs[@]}"
      ;;
    dnf)
      ${SUDO}dnf install -y "${pkgs[@]}"
      ;;
    yum)
      ${SUDO}yum install -y "${pkgs[@]}"
      ;;
    pacman)
      ${SUDO}pacman -Sy --noconfirm "${pkgs[@]}"
      ;;
    zypper)
      ${SUDO}zypper -n install "${pkgs[@]}"
      ;;
    apk)
      ${SUDO}apk add --no-cache "${pkgs[@]}"
      ;;
    emerge)
      ${SUDO}emerge --quiet "${pkgs[@]}"
      ;;
    brew)
      brew install "${pkgs[@]}"
      ;;
    *)
      return 1
      ;;
  esac
}

# Traduce un comando al nombre de paquete según el gestor de paquetes
function pkg_name_for() {
  local pm="$1" program="$2"
  case "$program:$pm" in
    nc:dnf|nc:yum)                 echo "nc" ;;
    nc:pacman)                     echo "openbsd-netcat" ;;
    nc:*)                          echo "netcat-openbsd" ;;
    java:dnf|java:yum|java:zypper) echo "java-17-openjdk-headless" ;;
    java:pacman)                   echo "jre-openjdk-headless" ;;
    java:apk)                      echo "openjdk17-jre-headless" ;;
    java:*)                        echo "default-jre-headless" ;;
    keytool:*)                     pkg_name_for "$pm" java ;;
    base64:*)                      echo "coreutils" ;;
    *)                             echo "$program" ;;
  esac
}

# Verifica que exista un comando; si no, intenta instalarlo. Uso: ensure_command <cmd> [paquete]
function ensure_command() {
  local program="$1" pkg="${2:-}"
  command -v "$program" >/dev/null 2>&1 && return 0

  local pm
  pm="$(detect_pkg_manager)"
  if [[ "$pm" == "unknown" ]]; then
    printf "${RED}%s '%s'.${RESET}\n" "$(ui 'No pude detectar el gestor de paquetes. Instala manualmente' 'Could not detect the package manager. Install manually')" "$program" >&2
    return 1
  fi
  [[ -z "$pkg" ]] && pkg="$(pkg_name_for "$pm" "$program")"

  printf "${YELLOW}[*]${RESET}${CYAN} %s ${RESET}${BLUE}%s${RESET}${YELLOW}...${RESET}\n" "$(ui 'Instalando' 'Installing')" "$pkg" >&2
  if ! install_packages "$pm" "$pkg" >/dev/null 2>&1 || ! command -v "$program" >/dev/null 2>&1; then
    printf "${RED}%s '%s' (%s).${RESET}\n" "$(ui 'No se pudo instalar' 'Could not install')" "$pkg" "$pm" >&2
    return 1
  fi
}

# Dependencias base. Java/keytool es opcional: se instala solo al entrar al menú Keytool.
function dependencies() {
  tput civis 2>/dev/null || true
  clear || true

  local deps_cmds=("openssl" "curl" "nc" "base64")

  printf "${YELLOW}[*]${RESET} ${BLUE}%s${RESET}\n" "$(ui 'Comprobando programas necesarios...' 'Checking required programs...')"

  for program in "${deps_cmds[@]}"; do
    printf "${YELLOW}[*]${RESET}${BLUE} Tool${RESET}${PURPLE} %s${RESET}${BLUE}...${RESET}" "$program"
    if command -v "$program" >/dev/null 2>&1; then
      printf " ${GREEN}(%s)${RESET}\n" "$(ui 'Instalado' 'Installed')"
      continue
    fi
    printf " ${RED}(%s)${RESET}\n" "$(ui 'No instalado' 'Not installed')"
    if ! ensure_command "$program"; then
      tput cnorm 2>/dev/null || true
      exit 1
    fi
    printf "    ${GREEN}(%s)${RESET}\n" "$(ui 'Instalado' 'Installed')"
  done
}

# Ejecuta una opción del menú sin que un error (con set -e) cierre todo el programa
function run_action() {
  local rc=0
  "$@" || rc=$?
  if (( rc != 0 )); then
    echo -e "\n${RED}[!]${RESET} $(ui 'La operación terminó con error' 'The operation failed') (rc=$rc)."
  fi
  echo ""
  echo -e "${YELLOW}$(ui 'Presiona Enter para ver el menú de nuevo.' 'Press Enter to show the menu again.')${RESET}"
  return 0
}
##########################################################################################################################################################################################################
center_print() {
    local term_width
    term_width=$(tput cols 2>/dev/null || echo 80)

    while IFS= read -r line; do
        local clean_line
        clean_line=$(echo -e "$line" | sed 's/\x1B\[[0-9;]*[a-zA-Z]//g')

        local line_length=${#clean_line}
        if (( line_length < term_width )); then
            local padding=$(( (term_width - line_length) / 2 ))
            printf "%*s%s\n" "$padding" "" "$line"
        else
            echo -e "$line"
        fi
    done
}

function ascii_start() {
    clear

    local RESET="\033[0m"
    local GREEN_HACKER="\033[38;5;46m"
    local CYAN="\033[36m"
    local PURPLE="\033[35m"

    echo -e "${GREEN_HACKER}"

    center_print << 'EOF'
 ______________________________________________
 < Tool: Certkit-Blackforge >
 < Script Author: – ラストドラゴン @Bl4ckD34thz >
 < Version: 4.0 >
 ______________________________________________

⠀⠀⠀⠀⠀⠀⠀⣀⣤⣴⣶⣶⣶⣿⣿⣿⣷⣶⣶⣶⣤⣄⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⣠⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣶⣤⡀⠀⠀⠀⠀
⠀⠀⠀⣠⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣄⠀⠀⠀
⠀⣠⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣷⡀⠀
⢰⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣷⡀
⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣇
⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿
⣿⣿⡏⠉⠙⠿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠿⠋⠉⠉⣿⣿
⢻⣿⡇⠀⠀⠀⠈⠙⠻⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠟⠋⠀⠀⠀⠀⢀⣿⡇
⠘⣿⣷⡀⠀⠀⠀⠀⠀⠀⠉⠛⠿⢿⣿⣿⣿⠿⠛⠋⠀⠀⠀⠀⠀⠀⢀⣼⣿⠃
⠀⠹⣿⣿⣶⣦⣤⣀⣀⣀⣀⣀⣤⣶⠟⡿⣷⣦⣄⣀⣀⣀⣠⣤⣤⣶⣿⣿⡟⠀
⠀⠀⣨⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠏⠀⡇⠸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠃⠀
⠀⢈⣿⣿⣿⣿⣿⡿⠿⠿⣿⣿⣷⠀⣼⣷⠀⣸⣿⣿⣿⡿⠿⠿⠿⣿⣿⣿⡇⠀
⠀⠘⣿⣿⣿⡟⠋⠀⠀⠰⣿⣿⣿⣷⣿⣿⣷⣿⣿⣿⣿⡇⠀⠀⠀⣿⣿⠟⠁⠀
⠀⠀⠈⠉⠀⠈⠁⠀⠀⠘⣿⣿⢿⣿⣿⢻⣿⡏⣻⣿⣿⠃⠀⠀⠀⠈⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣿⣿⡇⣿⣿⢸⣿⡇⣿⣿⡇⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣿⣿⡇⣿⣿⢸⣿⡇⣿⣿⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⣿⡇⣿⣿⢸⣿⡇⣿⣿⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⣿⡇⣿⣿⢸⣿⠃⣿⣿⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠸⣿⡇⣿⣿⢸⣿⠀⣿⣿⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠿⠇⢿⡿⢸⡿⠀⠿⠟⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀

Certkit-Blackforge
Author: – ラストドラゴン (@Bl4ckd34thz) | X: https://x.com/bl4ckd34thz
EOF

    echo -e "${RESET}"
    MenuCert
}
##########################################################################################################################################################################################################

function MenuCert() {
  local options_es=(
    "Crear Certificado Keytool"
    "Crear Request para Certificados (.key y .csr)"
    "Crear Request para Certificados SAN (.key y .csr)"
    "Crear Certificado Self-Signed (Servidor)"
    "Crear CA Local (Root)"
    "Crear Certificado Cliente (mTLS)"
    "Crear Certificado P12 (.p12)"
    "Crear certificado PFX (.pfx)"
    "Crear Certificado PEM (.pem)"
    "Firmar Certificado con Let's Encrypt"
    "Wildcard Let's Encrypt (DNS-01)"
    "Certificados híbridos post-cuánticos (ML-DSA + ECDSA)"
    "Salir"
  )

  local options_en=(
    "Create Keytool Certificate"
    "Create CSR Request (.key and .csr)"
    "Create CSR Request with SAN (.key and .csr)"
    "Create Self-Signed Server Certificate"
    "Create Local Root CA"
    "Create Client Certificate (mTLS)"
    "Create P12 (.p12)"
    "Create PFX (.pfx)"
    "Create PEM (.pem)"
    "Sign CSR with Let's Encrypt"
    "Let's Encrypt Wildcard (DNS-01)"
    "Post-quantum hybrid certificates (ML-DSA + ECDSA)"
    "Exit"
  )

  local options=()
  if [[ "${LANG_UI}" == "en" ]]; then
    options=("${options_en[@]}")
    PS3="Select an option: "
  else
    options=("${options_es[@]}")
    PS3="Selecciona una opción: "
  fi

  echo -e "${YELLOW}"
  echo -e "  ************************************************************************************************************"
  if [[ "${LANG_UI}" == "en" ]]; then
    echo -e "                                   Hello! Welcome to Certkit-Blackforge."
    echo -e "                                     Select an option to continue..."
  else
    echo -e "                                   ¡Hola! Te damos la bienvenida a Certkit-Blackforge."
    echo -e "                                     Selecciona una opción para continuar..."
  fi
  echo -e "  ************************************************************************************************************"
  echo -e "${RESET}"

  select opt in "${options[@]}"; do
    case "${REPLY}" in
      1) clear; run_action MenuCertKeytool ;;
      2) run_action create_certificate_request ;;
      3) run_action create_request_sam ;;
      4) run_action create_self_signed_server ;;
      5) run_action create_local_ca_root ;;
      6) run_action create_client_cert_mtls ;;
      7) run_action CreateFileP12 ;;
      8) run_action create_cert_pfx ;;
      9) run_action CreatePemFile ;;
      10) run_action sign_certificate_request ;;
      11) run_action le_wildcard_dns01 ;;
      12) run_action menu_pq_hybrid ;;
      13) exit 0 ;;
      *)
        if [[ "${LANG_UI}" == "en" ]]; then
          echo "Error: \"${REPLY}\" is not a valid option."
        else
          echo "Error: \"${REPLY}\" no es una opción válida."
        fi
        ;;
    esac
  done
}
##########################################################################################################################################################################################################



function MenuCertKeytool() {
clear
ensure_command keytool || return 1
local PS3="Selecciona una operación: "

echo -e "${PURPLE}************************************************************************************************************
                                   ¡Hola! En este apartado podras crear certificados (.jks/.keystore).
                                   Para crear el certificado debes ir por pasos del 1,2,3,4,5
                                     Selecciona una opción para continuar...
Descripcion de funciones...

(1) Generar .jks|.keystore las dos extensiones son iguales, considera renombrar al final
(2) Generar csr del .jks
(3) Conocer la ruta completa de java cacerts
(4) Ingresar certificado a cacerts
(5) Sobreescribir certificado

************************************************************************************************************${RESET}"
    
    select opt in "Crear" "Csr" "Ruta" "Cacert" "Sobreescribir" "Menú principal" "Salir";
    do
        case $opt in
            "Crear")
                run_action CrearKeytool
                ;;

            "Csr")
                run_action GenerarSolicitud
                ;;

            "Ruta")
                run_action RutaCacerts
                ;;

            "Cacert")
                run_action InsertarCertificados
                ;;

            "Sobreescribir")
                run_action SobreescribirCertificado
                ;;

            "Menú principal")
                break
                ;;

            "Salir")
                exit 0
                ;;

            *)
                echo "$REPLY no es una operación válida"
                ;;
        esac
    done
}


##########################################################################################################################################################################################################
function CrearKeytool() {
  read -p "Ingresa el nombre común (Common Name) Ej: www.ejemplo.com: " cn

  # Verificar si ya existe un archivo de almacén de claves con el mismo nombre
  if [[ -f "${cn}.jks" ]]; then
    read -p "El archivo ${cn}.jks ya existe. ¿Quieres sobrescribirlo? [s/n]: " confirm
    if [[ "${confirm}" != "s" ]]; then
      echo "No se creó el archivo de almacén de claves."
      return 1
    fi
  fi

  # Crear el archivo de almacén de claves
  keytool -genkeypair -alias "${cn}" -keyalg RSA -keystore "${cn}.jks" -keysize 2048 -storetype jks
  chmod 600 "${cn}.jks"

  echo -e "\033[32mEl archivo de almacén de claves se ha creado correctamente: ${cn}.jks\033[0m\n"
  ls -la -- "${cn}.jks"
}
##########################################################################################################################################################################################################
function GenerarSolicitud() {
  read -p "Ingresa el nombre común (Common Name) para generar la solicitud de certificado: " cn
  read -rs -p "Ingresa la contraseña que ingresaste cuando generaste el archivo .JKS: " password
  echo ""

  # Verificar si ya existe un archivo de solicitud de certificado con el mismo nombre
  if [[ -f "${cn}.csr" ]]; then
    read -p "El archivo ${cn}.csr ya existe. ¿Quieres sobrescribirlo? [s/n]: " confirm
    if [[ "${confirm}" != "s" ]]; then
      echo "No se generó la solicitud de certificado."
      return 1
    fi
  fi

  # Generar la solicitud de certificado
  keytool -certreq -alias "${cn}" -keystore "${cn}.jks" -file "${cn}.csr" -storepass "${password}"

  # Mostrar un mensaje de confirmación
  echo -e "\033[32mLa solicitud de certificado se ha generado correctamente: ${cn}.csr\033[0m\n"
  cat -- "${cn}.csr"

}
##########################################################################################################################################################################################################
function RutaCacerts() {
  echo "$(ui 'Buscando el archivo cacerts predeterminado de Java...' 'Searching for Java default cacerts file...')"
  sleep 1

  local found=0
  local -a candidates=()

  # Try JAVA_HOME first
  if [[ -n "${JAVA_HOME:-}" ]]; then
    candidates+=("${JAVA_HOME}/lib/security/cacerts")
    candidates+=("${JAVA_HOME}/jre/lib/security/cacerts")
  fi

  # Infer from java binary location
  local java_bin=""
  java_bin="$(command -v java 2>/dev/null || true)"
  if [[ -n "$java_bin" ]]; then
    local real_java=""
    real_java="$(readlink -f "$java_bin" 2>/dev/null || echo "$java_bin")"
    local jhome=""
    jhome="$(dirname "$(dirname "$real_java")")"
    candidates+=("${jhome}/lib/security/cacerts")
    candidates+=("${jhome}/jre/lib/security/cacerts")
  fi

  # Common distro locations
  candidates+=("/etc/ssl/certs/java/cacerts")
  candidates+=("/etc/pki/java/cacerts")

  # Glob common JVM trees (fast)
  for p in /usr/lib/jvm/*/lib/security/cacerts /usr/lib/jvm/*/jre/lib/security/cacerts            /usr/java/*/lib/security/cacerts /usr/local/java/*/lib/security/cacerts            /opt/java/*/lib/security/cacerts /opt/jdk*/lib/security/cacerts; do
    [[ -e "$p" ]] && candidates+=("$p")
  done

  # De-duplicate while preserving order
  local -a uniq=()
  local seen="|"
  for p in "${candidates[@]}"; do
    [[ -z "$p" ]] && continue
    # normalize consecutive spaces/newlines
    if [[ "$seen" != *"|$p|"* ]]; then
      uniq+=("$p")
      seen+="$p|"
    fi
  done

  echo ""
  echo "$(ui 'Rutas detectadas:' 'Detected paths:')"

  for p in "${uniq[@]}"; do
    if [[ -f "$p" ]]; then
      printf "  - %s
" "$p"
      found=1
    fi
  done

  # If nothing found, do a constrained find (avoid scanning entire / and avoid pipefail exits)
  if [[ $found -eq 0 ]]; then
    echo ""
    echo "$(ui 'No encontré cacerts en ubicaciones comunes. Probando búsqueda rápida en /usr/lib/jvm, /etc, /opt...' 'Not found in common locations. Trying a quick search under /usr/lib/jvm, /etc, /opt...')"

    # Constrain search roots to reduce time; never fail the script
    local results=""
    results="$(find /usr/lib/jvm /etc /opt /usr/java /usr/local/java -type f -name cacerts 2>/dev/null || true)"

    if [[ -n "$results" ]]; then
      echo "$(ui 'Encontrado:' 'Found:')"
      # Print line by line safely
      while IFS= read -r line; do
        [[ -n "$line" ]] && printf "  - %s
" "$line"
      done <<< "$results"
      found=1
    fi
  fi

  if [[ $found -eq 0 ]]; then
    echo ""
    echo "$(ui 'No se pudo encontrar el archivo cacerts. Si tienes JAVA_HOME, ejecútalo así: JAVA_HOME=/ruta/jvm ./Certkit-Blackforge-i18n.sh' 'Could not find cacerts. If you have JAVA_HOME, run: JAVA_HOME=/path/to/jvm ./Certkit-Blackforge-i18n.sh')"
  fi


  echo ""
  read -r -p "$(ui 'Presiona Enter para volver al menú...' 'Press Enter to return to the menu...')" _ || true
}


##########################################################################################################################################################################################################

function InsertarCertificados() {
    # Solicitar la ruta completa del archivo cacerts de Java por defecto
    read -rp "Ingresa la ruta completa del archivo cacerts de Java por defecto: " cacerts_path

    # Solicitar los nombres de los certificados y el Common Name
    read -rp "Ingresa el nombre sin extensión del certificado Root: " root_cert_name
    read -rp "Ingresa el nombre sin extensión del certificado CA: " ca_cert_name
    read -rp "Ingresa el nombre sin extensión del certificado firmado por la Entidad Certificadora: " signed_cert_name
    read -rp "Ingresa el Common Name del certificado: " cert_common_name
    read -rsp "Password de cacerts [changeit]: " cacerts_pass
    echo ""
    cacerts_pass="${cacerts_pass:-changeit}"

    # Importar los certificados al archivo cacerts usando el comando keytool
    for cert_name in "$root_cert_name" "$ca_cert_name" "$signed_cert_name"; do
        cert_file="${cert_name}.cer"
        if [ ! -f "$cert_file" ]; then
            echo "Error: El archivo $cert_file no existe."
            return 1
        fi

        keytool -importcert \
            -keystore "$cacerts_path" \
            -alias "$cert_name" \
            -file "$cert_file" \
            -storepass "$cacerts_pass" -noprompt || {
                echo "Error: No se pudo importar el certificado $cert_file."
                return 1
            }
    done
}
##########################################################################################################################################################################################################
function SobreescribirCertificado() {
    # Solicitar al usuario el Common Name del certificado
    read -rp "Ingresa el Common Name del certificado: " common_name
    read -rsp "Ingresa el password del jks: " pass_jks
    echo ""

    # Verificar si el archivo .cer existe
    if [ ! -f "$common_name.cer" ]; then
        echo "Error: el archivo $common_name.cer no existe."
        return 1
    fi

    # Verificar si el archivo .jks existe
    if [ ! -f "$common_name.jks" ]; then
        echo "Error: el archivo $common_name.jks no existe."
        return 1
    fi

    # Importar el certificado y sobrescribir el existente si ya existe
    if keytool -importcert \
        -trustcacerts \
        -alias "$common_name" \
        -file "$common_name.cer" \
        -keystore "$common_name.jks" \
        -storepass "$pass_jks" \
        -noprompt; then
        echo "La generación del certificado fue exitosa."
    else
        echo "Error: no se pudo generar el certificado."
        return 1
    fi


}

##########################################################################################################################################################################################################
# Función para validar si una cadena es un nombre de dominio válido
function is_valid_domain() {
  local domain="${1#\*.}"   # permite wildcard: *.dominio.com
  local regex="^(([a-zA-Z0-9]|[a-zA-Z0-9][a-zA-Z0-9\-]*[a-zA-Z0-9])\.)*([A-Za-z0-9]|[A-Za-z0-9][A-Za-z0-9\-]*[A-Za-z0-9])$"
  [[ $domain =~ $regex ]]
}

# Helpers para pedir datos (sin valores predefinidos/quemados)
function prompt_default() {
  local prompt="$1"
  local default="$2"
  local var
  read -r -p "$prompt [$default]: " var
  echo "${var:-$default}"
}

function prompt_required() {
  local prompt="$1"
  local var=""
  while [[ -z "$var" ]]; do
    read -r -p "$prompt: " var
  done
  echo "$var"
}

function collect_dn() {
  DN_C="$(prompt_default "C (Country)" "MX")"
  DN_ST="$(prompt_required "ST (State/Province)")"
  DN_L="$(prompt_required "L (Locality/City)")"
  DN_O="$(prompt_required "O (Organization)")"
  DN_OU="$(prompt_required "OU (Org Unit)")"
  DN_EMAIL="$(prompt_required "emailAddress")"
}

# Función para validar si una cadena es un número entero positivo
function is_positive_integer() {
  local number="$1"
  local regex="^[1-9][0-9]*$"
  [[ $number =~ $regex ]]
}

# Función principal para crear un certificado SSL auto-firmado
function create_request_sam() {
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
  collect_dn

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
##########################################################################################################################################################################################################
function create_certificate_request() {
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
  collect_dn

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
##########################################################################################################################################################################################################
function validate_input() {
    local prompt="$1"
    local extension="$2"

    while true; do
        read -r -p "$prompt" file_name
        if [[ -n "$file_name" && "$file_name" == *"$extension" ]]; then
            echo "$file_name"
            break
        else
            echo -e "${RED}El nombre del archivo debe tener la extensión $extension y no estar vacío. Por favor, intenta de nuevo.${RESET}" >&2
        fi
    done
}

function create_cert_pfx() {
    echo -e "${RED}Advertencia:${RESET} Para crear un archivo .PFX, necesitas tener los siguientes archivos: primary.cer, key.key, root.cer y ca.cer. ¿Los tienes? Si es así, continúa...\n"

    pfx_name=$(validate_input "Introduce el nombre del archivo PFX (sin extensión): " "")
    private_key_file=$(validate_input "Introduce el nombre del archivo de la clave privada (con extensión .key): " ".key")
    cert_file=$(validate_input "Introduce el nombre del certificado firmado por la entidad certificadora (con extensión .cer): " ".cer")
    root_cert_file=$(validate_input "Introduce el nombre del archivo del certificado ROOT (con extensión .cer): " ".cer")
    ca_cert_file=$(validate_input "Introduce el nombre del archivo del certificado CA (con extensión .cer): " ".cer")

    if [[ -f "$private_key_file" && -f "$cert_file" && -f "$root_cert_file" && -f "$ca_cert_file" ]]; then
        # -certfile solo acepta un archivo: se concatena la cadena (CA intermedia + root)
        local chain_tmp
        chain_tmp="$(mktemp)"
        cat "$ca_cert_file" "$root_cert_file" > "$chain_tmp"
        if ! openssl pkcs12 -export -out "${pfx_name%.pfx}.pfx" -inkey "$private_key_file" -in "$cert_file" -certfile "$chain_tmp"; then
            rm -f "$chain_tmp"
            return 1
        fi
        rm -f "$chain_tmp"
        chmod 600 "${pfx_name%.pfx}.pfx"

        echo -e "${GREEN}El archivo ${pfx_name%.pfx}.pfx ha sido creado exitosamente.${RESET}"
    else
        echo -e "${RED}Error:${RESET} No se pudo encontrar uno o más de los archivos requeridos. Por favor, verifica los nombres de los archivos e intenta de nuevo."
        return 1
    fi
}
##########################################################################################################################################################################################################
function CreateFileP12() {
    echo -e "${RED}Warning:${RESET} Para crear un archivo .P12 necesitas tener los siguientes archivos (primario.cer llave.key root.cer ca.cer). ¿Ya los tienes? Si es así, continúa... :\n"

    read -p "Ingresa el solo nombre del certificado ROOT: " x1
    read -p "Ingresa el solo nombre del certificado CA: " x2
    read -p "Ingresa el Nombre de la llave privada .KEY: " x3
    read -p "Ingresa el Nombre del certificado firmado por la CA: " x4

    # Validaciones
    for file in "$x1.cer" "$x2.cer" "$x3.key" "$x4.cer"; do
        if [ ! -f "$file" ]; then
            echo -e "${RED}Error:${RESET} No se encontró el archivo $file. Por favor verifica que exista y vuelva a intentarlo."
            return 1
        fi
    done

    cat "$x2.cer" "$x1.cer" > ca-root.cer
    if openssl pkcs12 -export -inkey "$x3.key" -in "$x4.cer" -certfile ca-root.cer -out "$x4.p12"; then
        chmod 600 "$x4.p12"
        echo -e "${GREEN}Éxito:${RESET} El archivo ${x4}.p12 ha sido creado correctamente."
    else
        echo -e "${RED}Error:${RESET} Ocurrió un error al crear el archivo .P12. Por favor, verifica los archivos y vuelve a intentarlo."
        return 1
    fi
}

##########################################################################################################################################################################################################

function check_file_exists() {
    local file="$1"
    if [ ! -f "$file" ]; then
        echo -e "${RED}Error:${RESET} No se encontró el archivo $file. Por favor verifica que exista y vuelva a intentarlo."
        return 1
    fi
    return 0
}

function create_pem_file() {
    local privateKey="$1"
    local primaryCert="$2"
    local intermediateCert="$3"
    local rootCert="$4"
    local outputFile="$5"

    check_file_exists "$privateKey" || return 1
    check_file_exists "$primaryCert" || return 1
    check_file_exists "$intermediateCert" || return 1
    check_file_exists "$rootCert" || return 1

    cat "$privateKey" "$primaryCert" "$intermediateCert" "$rootCert" > "$outputFile"
    chmod 600 "$outputFile"
}

function CreatePemFile() {
    echo -e "${RED}Warning:${RESET} Para crear un archivo .Pem necesitas tener los siguientes archivos (${YELLOW}primario.cer llave.key root.cer ca.cer${RESET}) (${GREEN}¿Ya los tienes?${RESET}, si es así, continúa... \n"
    echo -e "${RED}Todos los nombres que ingreses deben ser con el nombre y la extensión de los certificados${RESET}\n"

    read -p "Ingresa el Nombre de la llave privada: " privateKey
    read -p "Ingresa el Nombre del certificado primario: " primaryCert
    read -p "Ingresa el Nombre del certificado intermedio CA: " intermediateCert
    read -p "Ingresa el Nombre del certificado raíz Root: " rootCert

    if create_pem_file "$privateKey" "$primaryCert" "$intermediateCert" "$rootCert" "certificado.pem"; then
        echo -e "${GREEN}Éxito:${RESET} El archivo .Pem ha sido creado correctamente."
    else
        echo -e "${RED}Error:${RESET} Ocurrió un error al crear el archivo .Pem. Por favor, verifica los archivos y vuelve a intentarlo."
        return 1
    fi

}
##########################################################################################################################################################################################################
function check_port_open() {
    local host="$1"
    local port="$2"

    if nc -z -w 5 "$host" "$port" >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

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

function sign_certificate_request() {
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

##########################################################################################################################################################################################################
# Nuevas funciones: tipos de certificados adicionales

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

  # Construir subject interactivo
  local C ST L O OU EMAIL
  C="$(prompt_default 'C (Country)' '')"
  ST="$(prompt_default 'ST (State/Province)' '')"
  L="$(prompt_default 'L (Locality/City)' '')"
  O="$(prompt_default 'O (Organization)' '')"
  OU="$(prompt_default 'OU (Org Unit)' '')"
  EMAIL="$(prompt_default 'emailAddress' '')"

  local subj="/CN=${cn}"
  [[ -n "$C" ]] && subj="/C=${C}${subj}"
  [[ -n "$ST" ]] && subj="/ST=${ST}${subj}"
  [[ -n "$L" ]] && subj="/L=${L}${subj}"
  [[ -n "$O" ]] && subj="/O=${O}${subj}"
  [[ -n "$OU" ]] && subj="/OU=${OU}${subj}"
  [[ -n "$EMAIL" ]] && subj="/emailAddress=${EMAIL}${subj}"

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

  local C ST L O OU EMAIL
  C="$(prompt_default 'C (Country)' '')"
  ST="$(prompt_default 'ST (State/Province)' '')"
  L="$(prompt_default 'L (Locality/City)' '')"
  O="$(prompt_default 'O (Organization)' "$name")"
  OU="$(prompt_default 'OU (Org Unit)' 'PKI')"
  EMAIL="$(prompt_default 'emailAddress' '')"

  local subj="/CN=${name}"
  [[ -n "$C" ]] && subj="/C=${C}${subj}"
  [[ -n "$ST" ]] && subj="/ST=${ST}${subj}"
  [[ -n "$L" ]] && subj="/L=${L}${subj}"
  [[ -n "$O" ]] && subj="/O=${O}${subj}"
  [[ -n "$OU" ]] && subj="/OU=${OU}${subj}"
  [[ -n "$EMAIL" ]] && subj="/emailAddress=${EMAIL}${subj}"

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

  local C ST L O OU EMAIL
  C="$(prompt_default 'C (Country)' '')"
  ST="$(prompt_default 'ST (State/Province)' '')"
  L="$(prompt_default 'L (Locality/City)' '')"
  O="$(prompt_default 'O (Organization)' '')"
  OU="$(prompt_default 'OU (Org Unit)' 'Clients')"
  EMAIL="$(prompt_default 'emailAddress' '')"

  local subj="/CN=${cn}"
  [[ -n "$C" ]] && subj="/C=${C}${subj}"
  [[ -n "$ST" ]] && subj="/ST=${ST}${subj}"
  [[ -n "$L" ]] && subj="/L=${L}${subj}"
  [[ -n "$O" ]] && subj="/O=${O}${subj}"
  [[ -n "$OU" ]] && subj="/OU=${OU}${subj}"
  [[ -n "$EMAIL" ]] && subj="/emailAddress=${EMAIL}${subj}"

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

##########################################################################################################################################################################################################
# Certificados híbridos post-cuánticos
#
#  Modo 1 (dual-stack, OpenSSL >= 3.5 nativo):
#    Para el mismo dominio se emiten DOS cadenas: una clásica (ECDSA P-384) y una PQ (ML-DSA, FIPS 204).
#    El servidor carga ambas; el cliente que anuncia ML-DSA recibe la cadena PQ y el resto la clásica.
#    El intercambio de llaves TLS 1.3 es híbrido (X25519MLKEM768, default en OpenSSL 3.5).
#  Modo 2 (compuesto, requiere oqs-provider):
#    Un solo certificado cuya llave/firma combina un algoritmo clásico y ML-DSA (draft IETF lamps-pq-composite).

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

##########################################################################################################################################################################################################
# Función Principal
main() {
  # Language selection
  choose_language

  # Verifica si el usuario es root
  if [ "$(id -u)" != "0" ]; then
    echo -e "${YELLOW}[*]${RESET} ${RED}$(ui 'Permiso denegado.' 'Permission denied.')${RESET} $(ui 'Debes ejecutar' 'You must run') ${PURPLE}Certkit-Blackforge${RESET} $(ui 'como root.' 'as root.')
"
    echo -e "    $(ui 'Ejemplo' 'Example'): ${CYAN}sudo ./Certkit-Blackforge-i18n.sh${RESET}
"
    exit 1
  fi

  # Limpia la pantalla
  clear

  # Instala las dependencias necesarias
  dependencies

  # Restaura la configuración del cursor
  tput cnorm 2>/dev/null || true

  # Ejecuta la función ascii_start
  ascii_start
}

# Llamada a la función principal
main

