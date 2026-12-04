#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 4-1 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="4-1"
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
D="$CASA/.cache/.sistema"; mkdir -p "$D" "$LAB"
pkill -u "$ALUMNO" -f xmrig-fake.sh 2>/dev/null || true
cat > "$D/xmrig-fake.sh" <<'TXT'
#!/bin/bash
# SIMULACIÓN de un minero de criptomonedas (CYBERDO RD, con fines educativos).
# Solo gasta CPU en un bucle; no se conecta a nada ni toca tus archivos. Se detiene solo en 1 hora.
fin=$(( $(date +%s) + 3600 ))
while [ "$(date +%s)" -lt "$fin" ]; do :; done
TXT
chmod +x "$D/xmrig-fake.sh"
del_alumno "$CASA/.cache" "$CASA/labs"
if [ "$(id -u)" -eq 0 ] && [ "$ALUMNO" != root ]; then
  su -s /bin/bash "$ALUMNO" -c "cd ~ && nohup setsid nice -n 10 '$D/xmrig-fake.sh' >/dev/null 2>&1 &"
else
  ( cd "$CASA" && nohup setsid nice -n 10 "$D/xmrig-fake.sh" >/dev/null 2>&1 & )
fi
echo "Algo está consumiendo la CPU de este equipo. Encuéntralo y detenlo." > "$LAB/mision.txt"
ok "Laboratorio 4.1 listo. Algo empezó a consumir CPU…"
