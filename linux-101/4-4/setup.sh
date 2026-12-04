#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 4-4 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="4-4"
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

if ! command -v sshd >/dev/null && [ ! -x /usr/sbin/sshd ]; then info "Instalando el servidor SSH…"; apt-get update -qq && apt-get install -y -qq openssh-server >/dev/null; fi
if [ -d /run/systemd/system ]; then systemctl enable --now ssh >/dev/null 2>&1 || systemctl restart ssh
else mkdir -p /run/sshd; pgrep -x sshd >/dev/null || /usr/sbin/sshd; fi
usuario operador -m -s /bin/bash -c "Operador del servidor de práctica (ficticio)"
passwd -l operador >/dev/null 2>&1   # sin contraseña: solo se entra con clave
install -d -m 700 -o operador -g operador ~operador/.ssh
: > ~operador/.ssh/authorized_keys; chown operador:operador ~operador/.ssh/authorized_keys; chmod 600 ~operador/.ssh/authorized_keys
echo "Bienvenido, operador. Código de acceso: $(huella ssh | cut -c1-6)" > ~operador/bienvenida.txt
echo "Informe del servidor (ficticio): todo en orden. Firma: $(huella informe | cut -c1-8)" > ~operador/informe.txt
chown operador:operador ~operador/*.txt
mkdir -p "$LAB"; del_alumno "$CASA/labs"
ok "Laboratorio 4.4 listo: servidor SSH en marcha y cuenta 'operador' (solo acepta claves)."
