#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Ciberseguridad · Práctica extra lab-2 (verificación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual). No necesita permisos de administrador.
set -uo pipefail
LECCION="lab-2"
SEMILLA="${FLAG_SEED:-cyberdo-ciber-101}"   # el motor de CYBERDO podrá poner una semilla distinta por estudiante
if [ "$(id -u)" -eq 0 ] && [ -n "${SUDO_USER:-}" ] && [ "${SUDO_USER}" != root ]; then ALUMNO="$SUDO_USER"; else ALUMNO="$(id -un)"; fi
CASA="$(getent passwd "$ALUMNO" | cut -d: -f6)"
GRUPO="$(id -gn "$ALUMNO")"
LAB="$CASA/labs/$LECCION"

# Valores reproducibles a partir de la semilla (misma semilla = mismo laboratorio y mismo código).
huella(){ printf '%s' "$SEMILLA|$LECCION|$*" | sha256sum | cut -c1-10; }
numero(){ local h; h=$(printf '%s' "$SEMILLA|$LECCION|$1" | sha256sum | cut -c1-7); echo $(( $2 + 16#$h % ($3 - $2 + 1) )); }
bandera(){ printf 'FLAG{%s_%s}' "$1" "$(huella "bandera|$1")"; }
elegir(){ local n; n=$(numero "$1" 1 $(( $# - 1 ))); shift; eval "printf '%s' \"\${$n}\""; }   # elegir clave op1 op2 ...

ok(){   printf '\033[1;32m✔\033[0m %s\n' "$*"; }
mal(){  printf '\033[1;31m✘\033[0m %s\n' "$*"; }
info(){ printf '\033[1;34m›\033[0m %s\n' "$*"; }
minus(){ printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'; }
del_alumno(){ chown -R "$ALUMNO:$GRUPO" "$@" 2>/dev/null || true; }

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
    printf '\033[1;33m🏁 ¡Práctica superada! Tu código de logro es: %s\033[0m\n' "$(bandera "$1")"
    info "Esta práctica es opcional: no hay que entregar el código; guárdalo como prueba de que lo lograste."
  else
    mal "Todavía te faltan $FALLOS punto(s). Revisa los pasos marcados con ✘ y vuelve a verificar."
    exit 1
  fi
}

# ---------------------------------------------------------------
[ -d "$LAB/correos" ] || { mal "No encuentro la práctica. Ejecuta primero el setup.sh de la práctica extra del Módulo 2."; exit 1; }
FALSO="$(elegir falso correo-1.eml correo-2.eml correo-3.eml correo-4.eml)"
IP_MALA="203.0.113.$(numero ip 20 240)"
RESP_MALA="$(elegir reply soporte.ambar@correo-gratis.example ayuda-ambar@buzon-libre.example atencion.ambar@mail-rapido.example)"
preguntar R1 "¿Qué archivo es el correo falso? (por ejemplo correo-9.eml)"
preguntar R2 "¿Cuál es la dirección IP del servidor que entregó el correo falso?"
preguntar R3 "¿A qué dirección irían tus respuestas si contestas el correo falso? (Reply-To)"
revisar "Correo falso"                 test "$(minus "$R1")" = "$FALSO"
revisar "IP del servidor"              test "$(minus "$R2")" = "$IP_MALA"
revisar "Dirección de respuesta"       test "$(minus "$R3" | tr -d '<>')" = "$RESP_MALA"
entregar encabezados
