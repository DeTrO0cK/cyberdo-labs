#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 4-3 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="4-3"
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
command -v python3 >/dev/null || { info "Instalando python3…"; apt-get update -qq && apt-get install -y -qq python3 >/dev/null; }
PUERTO=$(numero puerto 8100 8999)
mkdir -p /opt/cyberdo
cat > /opt/cyberdo/intranet.py <<TXT
# Intranet de práctica de CoopTech Cibao (ficticia). Solo responde en 127.0.0.1.
from http.server import BaseHTTPRequestHandler, HTTPServer
class H(BaseHTTPRequestHandler):
    def do_GET(self):
        host = (self.headers.get("Host") or "").split(":")[0]
        if host == "intranet.cooptech.local":
            cuerpo, codigo = "Bienvenido a la intranet de CoopTech Cibao (ficticia). Código: $(huella intranet | cut -c1-6)\n", 200
        else:
            cuerpo, codigo = "403: esta intranet solo responde por su nombre: intranet.cooptech.local\n", 403
        self.send_response(codigo); self.send_header("Content-Type", "text/plain; charset=utf-8"); self.end_headers()
        self.wfile.write(cuerpo.encode())
    def log_message(self, *a): pass
HTTPServer(("127.0.0.1", $PUERTO), H).serve_forever()
TXT
pkill -f /opt/cyberdo/intranet.py 2>/dev/null || true
nohup setsid python3 /opt/cyberdo/intranet.py >/dev/null 2>&1 &
sed -i '/intranet\.cooptech\.local/d' /etc/hosts
mkdir -p "$LAB"; echo "Hay un servicio web escuchando en este equipo. Encuéntralo y entra por su nombre." > "$LAB/mision.txt"; del_alumno "$CASA/labs"
sleep 1
ok "Laboratorio 4.3 listo: la intranet de CoopTech Cibao (ficticia) está escuchando en algún puerto."
