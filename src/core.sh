# shellcheck shell=bash
# Núcleo: colores, idioma, prompts, validaciones, dependencias y run_action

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
    # EOF (Ctrl-D o stdin cerrado): abortar en lugar de preguntar para siempre
    read -r -p "$prompt: " var || { echo "" >&2; return 1; }
  done
  echo "$var"
}

# Pide los campos del Subject y devuelve el DN listo para "openssl -subj".
# Uso: subj="$(build_subject <CN> [O por defecto] [OU por defecto])"
# Los prompts salen por stderr, así que funciona dentro de $(...).
function build_subject() {
  local cn="$1" def_o="${2:-}" def_ou="${3:-}"
  local -a keys=(C ST L O OU emailAddress)
  local -a labels=('C (Country)' 'ST (State/Province)' 'L (Locality/City)' 'O (Organization)' 'OU (Org Unit)' 'emailAddress')
  local -a defs=('' '' '' "$def_o" "$def_ou" '')
  local subj="" i v
  for i in "${!keys[@]}"; do
    v="$(prompt_default "${labels[$i]}" "${defs[$i]}")"
    [[ -z "$v" ]] && continue
    v="${v//\\/\\\\}"   # escapa \
    v="${v//\//\\/}"       # escapa / (separador de -subj)
    subj+="/${keys[$i]}=${v}"
  done
  cn="${cn//\//\\/}"
  printf '%s' "${subj}/CN=${cn}"
}

function collect_dn() {
  DN_C="$(prompt_default "C (Country)" "MX")"
  DN_ST="$(prompt_required "ST (State/Province)")" || return 1
  DN_L="$(prompt_required "L (Locality/City)")" || return 1
  DN_O="$(prompt_required "O (Organization)")" || return 1
  DN_OU="$(prompt_required "OU (Org Unit)")" || return 1
  DN_EMAIL="$(prompt_required "emailAddress")" || return 1
}

# Función para validar si una cadena es un número entero positivo
function is_positive_integer() {
  local number="$1"
  local regex="^[1-9][0-9]*$"
  [[ $number =~ $regex ]]
}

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

function check_file_exists() {
    local file="$1"
    if [ ! -f "$file" ]; then
        echo -e "${RED}Error:${RESET} No se encontró el archivo $file. Por favor verifica que exista y vuelva a intentarlo."
        return 1
    fi
    return 0
}

function check_port_open() {
    local host="$1"
    local port="$2"

    if nc -z -w 5 "$host" "$port" >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}
