# shellcheck shell=bash
# Banner, menú principal y main()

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

function show_banner() {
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
}

function menu_main() {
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
      1) clear; run_action menu_keytool ;;
      2) run_action create_csr ;;
      3) run_action create_csr_san ;;
      4) run_action create_self_signed_server ;;
      5) run_action create_local_ca_root ;;
      6) run_action create_client_cert_mtls ;;
      7) run_action create_p12 ;;
      8) run_action create_pfx ;;
      9) run_action create_pem ;;
      10) run_action le_sign_csr ;;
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

# Función Principal
function main() {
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

  show_banner
  menu_main
}
