# shellcheck shell=bash
# Conversión a PFX, P12 y PEM

function create_pfx() {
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

function create_p12() {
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

function create_pem() {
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
