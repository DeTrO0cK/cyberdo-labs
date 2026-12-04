#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 2-4 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="2-4"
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
mkdir -p "$LAB"
# auth_evento SEGUNDO TEXTO  (acumula en $EVENTOS); auth_escribir ARCHIVO EQUIPO
EVENTOS="$(mktemp)"
auth_evento(){ printf '%d|%s\n' "$1" "$2" >> "$EVENTOS"; }
auth_escribir(){
  sort -t'|' -k1,1n "$EVENTOS" | awk -F'|' -v host="$2" '{
    s = $1; pid = 1000 + (NR * 37) % 8000
    msg = $2; gsub(/PID/, pid, msg)
    printf "Nov 28 %02d:%02d:%02d %s %s\n", int(s/3600) % 24, int(s/60) % 60, s % 60, host, msg }' > "$1"
  rm -f "$EVENTOS"
}

ATQ="203.0.113.$(numero atq 20 240)"; OTRA="198.51.100.$(numero otra 20 240)"
USUARIOS=(admin test oracle postgres ubuntu guest pi ftpuser)
t=$((8 * 3600))
# Actividad normal: cron, un login con clave pública y un administrador usando sudo.
for i in $(seq 0 11); do auth_evento $((t + i * 300)) "CRON[PID]: pam_unix(cron:session): session opened for user root(uid=0) by root(uid=0)"; done
auth_evento $((t + 400)) "sshd[PID]: Accepted publickey for mperez from 10.0.0.15 port 50122 ssh2: ED25519 SHA256:ficticio"
auth_evento $((t + 460)) "sudo:   mperez : TTY=pts/0 ; PWD=/home/mperez ; USER=root ; COMMAND=/usr/bin/apt update"
auth_evento $((t + 900)) "sudo:   mperez : TTY=pts/0 ; PWD=/home/mperez ; USER=root ; COMMAND=/usr/bin/systemctl restart nginx"
# Atacante principal: muchos intentos contra root y usuarios inventados.
n=$(numero n_atq 60 95)
for i in $(seq 1 "$n"); do
  if [ $((i % 3)) -eq 0 ]; then u="${USUARIOS[$((i % ${#USUARIOS[@]}))]}"
    auth_evento $((t + 1200 + i * 4)) "sshd[PID]: Failed password for invalid user $u from $ATQ port $((40000 + i)) ssh2"
  else auth_evento $((t + 1200 + i * 4)) "sshd[PID]: Failed password for root from $ATQ port $((40000 + i)) ssh2"; fi
done
# Otra IP, pocos intentos.
m=$(numero n_otra 6 14)
for i in $(seq 1 "$m"); do auth_evento $((t + 2400 + i * 9)) "sshd[PID]: Failed password for root from $OTRA port $((52000 + i)) ssh2"; done
auth_escribir "$LAB/auth.log" web01
del_alumno "$CASA/labs"
ok "Laboratorio 2.4 listo: ~/labs/2-4/auth.log (servidor ficticio web01)"
