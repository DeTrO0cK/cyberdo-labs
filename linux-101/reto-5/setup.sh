#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio reto-5 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="reto-5"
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
[ -d /run/systemd/system ] || { mal "Este reto necesita systemd: usa el playground de Ubuntu de Killercoda o tu máquina virtual."; exit 1; }
export DEBIAN_FRONTEND=noninteractive
faltan=""; command -v sshd >/dev/null || [ -x /usr/sbin/sshd ] || faltan="openssh-server"; command -v ufw >/dev/null || faltan="$faltan ufw"
[ -n "$faltan" ] && { info "Instalando:$faltan…"; apt-get update -qq && apt-get install -y -qq $faltan >/dev/null; }
mkdir -p /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/05-proveedor.conf <<'TXT'
# Ajustes del proveedor (ficticio)
PermitRootLogin yes
PasswordAuthentication yes
X11Forwarding yes
TXT
systemctl restart ssh >/dev/null 2>&1 || true
ufw --force reset >/dev/null 2>&1 || true; ufw --force disable >/dev/null 2>&1 || true
userdel -r invitado >/dev/null 2>&1 || true
useradd -m -s /bin/bash -c "Invitado (ficticio)" invitado
passwd -d invitado >/dev/null 2>&1            # ¡sin contraseña!
mkdir -p /usr/local/lib/clinica
printf '#!/bin/bash\nfind /tmp -type f -mtime +7 -delete\n' > /usr/local/lib/clinica/limpieza.sh; chmod 755 /usr/local/lib/clinica/limpieza.sh
printf '# Limpieza nocturna de la clínica (ficticia)\n30 2 * * * root /usr/local/lib/clinica/limpieza.sh\n' > /etc/cron.d/clinica-limpieza
chmod 666 /etc/cron.d/clinica-limpieza
mkdir -p "$LAB"; echo "Servidor recién heredado de otro proveedor. Blíndalo." > "$LAB/mision.txt"; del_alumno "$CASA/labs"
ok "Reto del módulo 5 listo: hay 5 debilidades en este servidor."
