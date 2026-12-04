#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio reto-2 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="reto-2"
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

SENUELO="198.51.100.$(numero senuelo 20 240)"     # muchos intentos, pero nunca entra
REAL="203.0.113.$(numero real 20 240)"             # menos intentos... y entra
VICTIMAS=(jramirez cfernandez mtejada lrosario abatista)
VICTIMA="${VICTIMAS[$(numero victima 0 4)]}"
t=$((1 * 3600))
for i in $(seq 0 40); do auth_evento $((t + i * 240)) "CRON[PID]: pam_unix(cron:session): session opened for user root(uid=0) by root(uid=0)"; done
for i in 1 2 3; do auth_evento $((t + i * 2500)) "sshd[PID]: Accepted publickey for admincoop from 10.20.0.15 port $((50100 + i)) ssh2: ED25519 SHA256:ficticio"; done
# Señuelo: ruido masivo contra root.
ns=$(numero n_senuelo 230 290)
for i in $(seq 1 "$ns"); do auth_evento $((t + 300 + i * 11)) "sshd[PID]: Failed password for root from $SENUELO port $((30000 + i)) ssh2"; done
# Escáneres pequeños.
for k in 1 2 3 4 5; do ip="192.0.2.$((k * 41 % 250))"; c=$(numero "esc$k" 3 9)
  for i in $(seq 1 "$c"); do auth_evento $((t + 900 * k + i * 7)) "sshd[PID]: Failed password for invalid user admin from $ip port $((61000 + i)) ssh2"; done; done
# Ataque real: prueba usuarios y termina entrando con la víctima.
nr=$(numero n_real 110 170); base=$((t + 4200))
for i in $(seq 1 "$nr"); do
  if [ $((i % 5)) -eq 0 ] || [ "$i" -gt $((nr - 25)) ]; then u="$VICTIMA"; else u="${VICTIMAS[$((i % 5))]}"; fi
  [ "$u" = "$VICTIMA" ] || [ $((i % 2)) -eq 0 ] || u="soporte"
  auth_evento $((base + i * 6)) "sshd[PID]: Failed password for $u from $REAL port $((44000 + i)) ssh2"
done
auth_evento $((base + nr * 6 + 5)) "sshd[PID]: Accepted password for $VICTIMA from $REAL port $((44000 + nr + 1)) ssh2"
auth_evento $((base + nr * 6 + 6)) "sshd[PID]: pam_unix(sshd:session): session opened for user $VICTIMA(uid=1004) by (uid=0)"
auth_escribir "$LAB/auth.log" srv-cooptech
del_alumno "$CASA/labs"
ok "Reto del módulo 2 listo: ~/labs/reto-2/auth.log (CoopTech Cibao, ficticia)"
