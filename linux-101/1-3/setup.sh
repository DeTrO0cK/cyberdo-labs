#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 1-3 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="1-3"
SEMILLA="${FLAG_SEED:-cyberdo-linux-101}"   # el motor de CYBERDO pondrá una semilla distinta por estudiante
if [ "$(id -u)" -eq 0 ] && [ -n "${SUDO_USER:-}" ] && [ "${SUDO_USER}" != root ]; then ALUMNO="$SUDO_USER"; else ALUMNO="$(id -un)"; fi
CASA="$(getent passwd "$ALUMNO" | cut -d: -f6)"
GRUPO="$(id -gn "$ALUMNO")"
LAB="$CASA/labs/$LECCION"

# Valores reproducibles a partir de la semilla (misma semilla = mismo laboratorio y misma flag).
huella(){ printf '%s' "$SEMILLA|$LECCION|$*" | sha256sum | cut -c1-10; }
numero(){ local h; h=$(printf '%s' "$SEMILLA|$LECCION|$1" | sha256sum | cut -c1-7); echo $(( $2 + 16#$h % ($3 - $2 + 1) )); }
bandera(){ printf 'FLAG{%s_%s}' "$1" "$(huella "bandera|$1")"; }

ok(){   printf '\033[1;32m✔\033[0m %s\n' "$*"; }
mal(){  printf '\033[1;31m✘\033[0m %s\n' "$*"; }
info(){ printf '\033[1;34m›\033[0m %s\n' "$*"; }
minus(){ printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'; }
requiere_root(){
  if [ "$(id -u)" -ne 0 ]; then
    mal "Este laboratorio necesita permisos de administrador."
    info "Vuelve a ejecutarlo terminando el comando en: | sudo bash"
    exit 1
  fi
}
del_alumno(){ chown -R "$ALUMNO:$GRUPO" "$@"; }

# ---------------------------------------------------------------
E="$LAB/empresa"
mkdir -p "$E"/{contabilidad,ventas/2026,sistemas/servidores,sistemas/respaldos,.auditoria}
echo "Facturas de noviembre (ficticias)." > "$E/contabilidad/facturas.txt"
echo "Meta de ventas: 120 %." > "$E/ventas/2026/metas.txt"
echo "web01  10.0.0.10" > "$E/sistemas/servidores/inventario.txt"
echo "respaldo del lunes" > "$E/sistemas/respaldos/lunes.tar"
echo "config vieja, no usar" > "$E/sistemas/respaldos/.config-vieja"
echo "credenciales caducadas" > "$E/sistemas/respaldos/.claves-2019"
cat > "$E/.auditoria/.nota-final.txt" <<TXT
Si estás leyendo esto, ya sabes ver archivos ocultos y moverte con rutas.
Flag de la lección 1.3: $(bandera brujula)
TXT
echo "Nada interesante por aquí... ¿o sí? Algunas cosas empiezan con un punto." > "$E/LEEME.txt"
del_alumno "$CASA/labs"
ok "Laboratorio 1.3 listo en $LAB"
info "Entra con: cd ~/labs/1-3/empresa"
