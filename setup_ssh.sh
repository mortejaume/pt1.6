#!Jaume Morte Dominguez
#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SSH_DIR="${HOME}/.ssh"
CONFIG_FILE="${SSH_DIR}/config"
GEN_CONFIG="${HERE}/ssh_config_per_connect.txt"

echo ">> Creando ${SSH_DIR} si no existe..."
mkdir -p "${SSH_DIR}"
chmod 700 "${SSH_DIR}"

# Mover claves
echo ">> Moviendo claves .pem a ${SSH_DIR}..."
for f in "${HERE}"/bastion.pem "${HERE}"/private-*.pem; do
  if [ -f "$f" ]; then
    dest="${SSH_DIR}/$(basename "$f")"
    cp -f "$f" "$dest"
    chmod 400 "$dest"
    echo "   - ${dest}"
  fi
done

# Añadir configuración sin duplicados
if [ ! -f "${GEN_CONFIG}" ]; then
  echo "ERROR: No existe ${GEN_CONFIG}. ¿Has ejecutado 'terraform apply'?"
  exit 1
fi

echo ">> Actualizando ${CONFIG_FILE} con bloques generados..."
touch "${CONFIG_FILE}"

# Evitar duplicados: eliminar antiguos bloques Host bastion/private-* si existen
tmp="$(mktemp)"
awk '
  BEGIN {skip=0}
  /^Host bastion$/ {skip=1}
  /^Host private-[0-9]+$/ {skip=1}
  skip==1 && /^Host/ {skip=0} # cuando inicia un nuevo Host, si estábamos saltando, ya terminamos el bloque
  skip==0 {print}
' "${CONFIG_FILE}" > "${tmp}" || cp "${CONFIG_FILE}" "${tmp}"

mv "${tmp}" "${CONFIG_FILE}"

# Añadir al final
echo "" >> "${CONFIG_FILE}"
cat "${GEN_CONFIG}" >> "${CONFIG_FILE}"

echo ">> Configuración SSH actualizada."
echo "   Prueba: ssh bastion   y   ssh private-1"