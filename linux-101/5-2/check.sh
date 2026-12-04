#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 5-2 (verificación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="5-2"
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
[ -f "$LAB/instrucciones.txt" ] || { mal "No encuentro el laboratorio. Ejecuta primero el setup.sh de la lección 5.2."; exit 1; }
SC="$LAB/saludo.sh"
NOMBRE="Prueba$(numero nombre 10 99)"
revisar "Existe ~/labs/5-2/saludo.sh"                test -f "$SC"
revisar "La primera línea es #!/bin/bash"            bash -c "head -n 1 '$SC' | grep -qE '^#! ?/(usr/)?bin/(env )?bash'"
revisar "Tiene permiso de ejecución"                 test -x "$SC"
revisar "Usa un bucle for"                           grep -qE '^[[:space:]]*for[[:space:]]' "$SC"
revisar "Sin argumentos: muestra «Uso:» y sale con código 1" bash -c "out=\$(cd /tmp && timeout 5 '$SC' 2>&1); c=\$?; [ \$c -eq 1 ] && echo \"\$out\" | grep -q 'Uso:'"
revisar "Con un nombre: saluda y cuenta 1, 2 y 3"   bash -c "out=\$(cd /tmp && timeout 5 '$SC' '$NOMBRE' 2>&1) && echo \"\$out\" | grep -q 'Hola, $NOMBRE' && [ \"\$(echo \"\$out\" | grep -xE '[[:space:]]*[123][[:space:]]*' | tr -d ' ' | tr '\n' ' ')\" = '1 2 3 ' ]"
preguntar R1 "¿Qué variable guarda el primer argumento que recibe un script?"
preguntar R2 "¿Qué código de salida significa que todo salió bien?"
revisar "Variable del primer argumento" bash -c "case '$(minus "$R1")' in '\$1'|'\${1}') true;; *) false;; esac"
revisar "Código de éxito"               test "$(minus "$R2")" = "0"
entregar script
