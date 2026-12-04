#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 4-2 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="4-2"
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
[ -d /run/systemd/system ] || { mal "Este laboratorio necesita systemd: usa el playground de Ubuntu de Killercoda (es una VM) o tu máquina virtual. En un contenedor normal no funciona."; exit 1; }
cat > /usr/local/bin/cyberdo-reloj.sh <<'TXT'
#!/bin/bash
# Servicio de práctica de CYBERDO RD: escribe la hora cada 5 segundos.
while true; do echo "$(date '+%F %T') tic"; sleep 5; done
TXT
chmod 755 /usr/local/bin/cyberdo-reloj.sh
cat > /etc/systemd/system/cyberdo-reloj.service <<'TXT'
[Unit]
Description=Reloj de práctica de CYBERDO RD

[Service]
ExecStart=/usr/local/bin/cyberdo-reloj.sh
Restart=on-failure

[Install]
WantedBy=multi-user.target
TXT
cat > /etc/systemd/system/cyberdo-respaldo.service <<TXT
[Unit]
Description=Respaldo nocturno de práctica de CYBERDO RD

[Service]
Type=oneshot
ExecStart=/bin/bash -c 'echo "Iniciando respaldo..."; echo "ERROR: no se encontró el disco de respaldo (código $(huella respaldo | cut -c1-6))" >&2; exit 1'
TXT
systemctl daemon-reload
systemctl disable --now cyberdo-reloj.service >/dev/null 2>&1 || true
systemctl start cyberdo-respaldo.service >/dev/null 2>&1 || true
mkdir -p "$LAB"; echo "Pon en marcha el reloj y averigua por qué falla el respaldo." > "$LAB/mision.txt"; del_alumno "$CASA/labs"
ok "Laboratorio 4.2 listo: hay un servicio detenido y otro que falló."
