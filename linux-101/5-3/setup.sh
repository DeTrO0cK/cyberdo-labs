#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 5-3 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="5-3"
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
command -v python3 >/dev/null || { apt-get update -qq && apt-get install -y -qq python3 >/dev/null; }
# 1) Un usuario con UID 0 (un "segundo root"): técnica clásica de persistencia.
userdel mantenimiento >/dev/null 2>&1 || true
sed -i '/^mantenimiento:/d' /etc/passwd /etc/shadow /etc/group 2>/dev/null || true
useradd -o -u 0 -g 0 -M -d /root -s /bin/bash -c "Cuenta de práctica (ficticia)" mantenimiento
passwd -l mantenimiento >/dev/null 2>&1
# 2) Un programa con SUID de root que no debería tenerlo.
cp /usr/bin/id /usr/local/sbin/diag-red; chown root:root /usr/local/sbin/diag-red; chmod 4755 /usr/local/sbin/diag-red
# 3) Un servicio escuchando en un puerto alto, abierto a la red.
P=$(numero puerto 9000 9899)
pkill -f "http.server $P" 2>/dev/null || pkill -f "cyberdo-53" 2>/dev/null || true
mkdir -p /opt/cyberdo-53; cd /opt/cyberdo-53
nohup setsid python3 -m http.server "$P" --bind 0.0.0.0 >/dev/null 2>&1 &
cd - >/dev/null
# 4) Un registro de autenticación con intentos fallidos.
mkdir -p "$LAB"
A=$(numero ipa 2 250); B=$(numero ipb 2 250); C=$(numero ipc 2 250)
TOP="192.0.2.$(numero t2 10 250)"
{
  for i in $(seq 1 7);  do echo "Dec  3 03:1$((i%10)):0$i ciberdo sshd[2$i]: Failed password for root from 203.0.113.$B port 4$i ssh2"; done
  for i in $(seq 1 19); do echo "Dec  3 04:$((10+i)):1$((i%10)) ciberdo sshd[3$i]: Failed password for invalid user admin from $TOP port 5$i ssh2"; done
  for i in $(seq 1 4);  do echo "Dec  3 05:2$i:00 ciberdo sshd[4$i]: Failed password for ana from 198.51.100.$C port 6$i ssh2"; done
  echo "Dec  3 08:00:01 ciberdo sshd[500]: Accepted publickey for ana from 192.168.1.20 port 50000 ssh2"
} | sort > "$LAB/auth.log"
cat > "$LAB/instrucciones.txt" <<'TXT'
Escribe ~/labs/5-3/auditoria.sh. Al ejecutarlo con sudo debe MOSTRAR:
  1. Los usuarios con UID 0                         (pista: awk -F: sobre /etc/passwd)
  2. Los archivos con SUID que haya en /usr/local    (pista: find -perm -4000)
  3. Los puertos TCP en escucha                      (pista: ss -tln)
  4. La IP con más intentos fallidos en ~/labs/5-3/auth.log  (pista: grep, awk, sort, uniq -c)
El verificador lo ejecutará y comprobará que en su salida aparece cada hallazgo.
TXT
del_alumno "$CASA/labs"
sleep 1
ok "Laboratorio 5.3 listo: este equipo tiene 4 problemas escondidos. Tu script debe encontrarlos."
