#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio reto-3 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="reto-3"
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

grupo recepcion
usuario huesped -m -s /bin/bash -c "Cuenta de prueba del wifi de huéspedes (ficticia)"
usuario temporal -m -s /bin/bash -c "Técnico externo de la semana pasada (ficticio)"
usermod -aG sudo temporal
mkdir -p /srv/hotel/scripts /etc/hotel
printf 'reserva,huesped,habitacion\n1001,Familia Peña (ficticia),304\n' > /srv/hotel/reservas.csv; chmod 666 /srv/hotel/reservas.csv
chgrp recepcion /srv/hotel/reservas.csv
printf 'DB_USER=hotel\nDB_PASS=%s\n' "$(huella dbpass | cut -c1-8)-ficticia" > /etc/hotel/db.conf; chmod 644 /etc/hotel/db.conf
printf '#!/bin/bash\n# Respaldo nocturno (lo ejecuta root desde cron)\ntar czf /tmp/respaldo-hotel.tgz /srv/hotel/reservas.csv\n' > /srv/hotel/scripts/respaldo.sh
chown huesped:huesped /srv/hotel/scripts/respaldo.sh; chmod 777 /srv/hotel/scripts/respaldo.sh
install -m 4755 -o root -g root "$(command -v id)" /usr/local/bin/hotel-cli
mkdir -p "$LAB"; echo "Auditoría del servidor del Hotel Bávaro Sol (ficticio): hay 5 configuraciones inseguras." > "$LAB/mision.txt"; del_alumno "$CASA/labs"
ok "Reto del módulo 3 listo. Encuentra y corrige las 5 configuraciones inseguras."
