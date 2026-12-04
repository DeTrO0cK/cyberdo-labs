#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 2-2 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="2-2"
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
mkdir -p "$LAB"/{config,logs,notas}
# sshd_config de práctica: PermitRootLogin queda en una línea que depende de la semilla.
N=$(numero linea 18 30)
{ echo "# Configuración SSH de práctica (CYBERDO RD)"; echo "#"
  i=3; while [ $i -lt $N ]; do
    case $((i % 4)) in 0) echo "#ClientAliveInterval 0";; 1) echo "";; 2) echo "# Opción comentada $i";; 3) echo "MaxSessions $((i % 7 + 3))";; esac
    i=$((i + 1)); done
  echo "PermitRootLogin yes"
  echo "PasswordAuthentication yes"; echo "#PubkeyAuthentication yes"; echo "Port 22"; echo ""; echo "UsePAM yes"; echo "X11Forwarding yes"
} > "$LAB/config/sshd_config"
# Log de una aplicación con cierta cantidad de errores.
E=$(numero errores 17 41)
{ for i in $(seq 1 300); do
    if [ $((i * 7 % 300)) -lt "$E" ]; then echo "2026-11-28 10:$(printf %02d $((i % 60))):00 ERROR No se pudo conectar a la base de datos (intento $i)"
    elif [ $((i % 9)) -eq 0 ]; then echo "2026-11-28 10:$(printf %02d $((i % 60))):00 WARN Respuesta lenta: $((i * 3)) ms"
    else echo "2026-11-28 10:$(printf %02d $((i % 60))):00 INFO Petición atendida en $((i % 90 + 10)) ms"; fi
  done; } > "$LAB/logs/app.log"
# Notas: solo una menciona la clave (con mayúsculas raras, a propósito).
for i in $(seq -w 1 30); do echo "Nota $i: reunión de seguimiento, sin pendientes." > "$LAB/notas/nota-$i.txt"; done
echo "Recordatorio: la CLAVE de la red de invitados es $(huella clave | cut -c1-8)" >> "$LAB/notas/nota-$(printf %02d "$(numero nota 1 30)").txt"
del_alumno "$CASA/labs"
ok "Laboratorio 2.2 listo en $LAB"
