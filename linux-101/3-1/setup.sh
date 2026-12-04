#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 3-1 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="3-1"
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
requiere_root
grupo(){ getent group "$1" >/dev/null || groupadd "$1"; }
usuario(){ # usuario NOMBRE [opciones de useradd...]
  local n="$1"; shift; id -u "$n" >/dev/null 2>&1 || useradd "$@" "$n"; }

grupo contabilidad; grupo soporte
usuario ana -m -s /bin/bash -G contabilidad -c "Ana Polanco (contabilidad, ficticia)"
usuario carlos -m -s /bin/bash -G soporte -c "Carlos Medina (soporte, ficticio)"
usuario luisa -m -s /bin/bash -G contabilidad,soporte -c "Luisa Abreu (supervisora, ficticia)"
usuario svc_respaldo -r -M -s /usr/sbin/nologin -c "Cuenta de servicio para respaldos"
mkdir -p "$LAB"; echo "Investiga los usuarios ana, carlos, luisa y svc_respaldo." > "$LAB/mision.txt"; del_alumno "$CASA/labs"
ok "Laboratorio 3.1 listo: se crearon usuarios y grupos de práctica (ficticios)."
