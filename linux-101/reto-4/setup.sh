#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio reto-4 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="reto-4"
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
[ -d /run/systemd/system ] || { mal "Este reto necesita systemd: usa el playground de Ubuntu de Killercoda (es una VM) o tu máquina virtual."; exit 1; }
command -v python3 >/dev/null || { apt-get update -qq && apt-get install -y -qq python3 >/dev/null; }
mkdir -p /opt/.cache
cat > /opt/.cache/helper.py <<'TXT'
# SIMULACIÓN de una puerta trasera (CYBERDO RD, con fines educativos): acepta conexiones y las cierra. No ejecuta nada.
import socket
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("0.0.0.0", 4444)); s.listen(5)
while True:
    c, _ = s.accept(); c.sendall(b"ok\n"); c.close()
TXT
cat > /etc/systemd/system/sys-update-helper.service <<'TXT'
[Unit]
Description=System Update Helper
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/.cache/helper.py
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
TXT
systemctl daemon-reload
systemctl enable --now sys-update-helper.service >/dev/null 2>&1
mkdir -p "$LAB"; echo "El IDS avisó de un puerto extraño abierto en este servidor." > "$LAB/mision.txt"; del_alumno "$CASA/labs"
sleep 1
ok "Reto del módulo 4 listo. Algo está escuchando donde no debería…"
