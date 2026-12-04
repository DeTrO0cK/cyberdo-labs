#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 3-3 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="3-3"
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

grupo contabilidad
usuario ana -m -s /bin/bash -G contabilidad -c "Ana Polanco (contabilidad, ficticia)"
usuario pedro -m -s /bin/bash -c "Pedro Guzmán (pasante, ficticio)"
mkdir -p /srv/contabilidad
echo "mes,ingresos,gastos" > /srv/contabilidad/reporte-2026.csv
echo "planilla de prueba" > /srv/contabilidad/planilla.ods
chown -R root:root /srv/contabilidad; chmod 755 /srv/contabilidad; chmod 644 /srv/contabilidad/*
# El pasante solo puede LEER los logs del sistema como root: mínimo privilegio.
echo "pedro ALL=(root) NOPASSWD: /usr/bin/journalctl" > /etc/sudoers.d/cyberdo-pasante
chmod 440 /etc/sudoers.d/cyberdo-pasante
visudo -cf /etc/sudoers.d/cyberdo-pasante >/dev/null || { mal "La regla de sudo de práctica no es válida."; rm -f /etc/sudoers.d/cyberdo-pasante; exit 1; }
mkdir -p "$LAB"; echo "Contabilidad necesita sus archivos. Revisa también qué puede hacer pedro con sudo." > "$LAB/mision.txt"; del_alumno "$CASA/labs"
ok "Laboratorio 3.3 listo: /srv/contabilidad y la regla de sudo de pedro (ficticios)."
