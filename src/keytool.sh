# shellcheck shell=bash
# Java keystores (keytool) y cacerts

function menu_keytool() {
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
                run_action keytool_create_jks
                ;;

            "Csr")
                run_action keytool_create_csr
                ;;

            "Ruta")
                run_action keytool_find_cacerts
                ;;

            "Cacert")
                run_action keytool_import_cacerts
                ;;

            "Sobreescribir")
                run_action keytool_import_signed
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

function keytool_create_jks() {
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

function keytool_create_csr() {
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

function keytool_find_cacerts() {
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

function keytool_import_cacerts() {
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

function keytool_import_signed() {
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
