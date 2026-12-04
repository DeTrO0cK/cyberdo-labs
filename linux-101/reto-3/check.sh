#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio reto-3 (verificación)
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

# Preguntas: se responden en la terminal. (El motor de la plataforma puede pasarlas en RESPUESTAS="a|b|c").
IFS='|' read -r -a _RESP <<< "${RESPUESTAS:-}"
_N=0
preguntar(){ # preguntar VARIABLE "Texto de la pregunta"
  local _r=""
  if [ -n "${RESPUESTAS:-}" ]; then _r="${_RESP[$_N]:-}"; _N=$((_N+1))
  elif { : < /dev/tty; } 2>/dev/null; then printf '\033[1m?\033[0m %s\n  > ' "$2" > /dev/tty; IFS= read -r _r < /dev/tty || true
  fi
  printf -v "$1" '%s' "$(printf '%s' "$_r" | tr -d '\r')"
}
FALLOS=0
revisar(){ # revisar "descripción" comando...   (cuenta los fallos sin detenerse)
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$d"; else mal "$d"; FALLOS=$((FALLOS+1)); fi
}
entregar(){ # entregar palabra
  echo
  if [ "$FALLOS" -eq 0 ]; then
    printf '\033[1;33m🏁 ¡Laboratorio superado! Tu flag es: %s\033[0m\n' "$(bandera "$1")"
    info "Cópiala en la plataforma, en la tarea de la flag."
  else
    mal "Todavía te faltan $FALLOS punto(s). Revisa los pasos marcados con ✘ y vuelve a verificar."
    exit 1
  fi
}

# ---------------------------------------------------------------
requiere_root
[ -d /srv/hotel ] || { mal "No encuentro el reto. Ejecuta primero el setup.sh del reto 3."; exit 1; }
otros(){ printf '%s' "$(stat -c %a "$1")" | rev | cut -c1; }
grupo_w(){ [ $(( 8#$(stat -c %a "$1") & 8#020 )) -eq 0 ]; }
info "Revisando el servidor del Hotel Bávaro Sol (ficticio)…"
revisar "1. Las reservas ya no son legibles ni modificables por cualquiera" test "$(otros /srv/hotel/reservas.csv)" = 0
revisar "2. La configuración con la contraseña de la base de datos solo la lee root" test "$(stat -c %a:%U /etc/hotel/db.conf)" = "600:root"
revisar "3. El script que ejecuta root ya no lo puede modificar otro usuario" bash -c "[ \"\$(stat -c %U /srv/hotel/scripts/respaldo.sh)\" = root ] && [ \$(( 8#\$(stat -c %a /srv/hotel/scripts/respaldo.sh) & 8#022 )) -eq 0 ]"
revisar "4. El técnico temporal ya no tiene privilegios de administrador" bash -c "! id -nG temporal | grep -qw sudo"
revisar "5. El programa con SUID innecesario está corregido" bash -c "[ ! -u /usr/local/bin/hotel-cli ]"
entregar bavaro
