#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio reto-1 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="reto-1"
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
X="$LAB/expediente"; mkdir -p "$X"
F="$(huella bandera\|expediente)"   # los 10 caracteres de la flag, repartidos en 3 fragmentos
for i in $(seq -w 1 20); do
  mkdir -p "$X/caja-$i"
  for j in 1 2 3; do echo "Documento $j de la caja $i: sin novedad." > "$X/caja-$i/doc-$j.txt"; done
done
printf 'Fragmento 1 de 3: %s\n' "${F:0:4}" > "$X/caja-$(printf '%02d' "$(numero caja 2 19)")/.nota-adhesiva"
mkdir -p "$X/.archivo-muerto"
printf 'Fragmento 2 de 3: %s\n' "${F:4:3}" > "$X/.archivo-muerto/pagina-2.txt"
{ for i in $(seq 1 499); do echo "Entrada $i de la bitácora: revisión de rutina."; done
  printf 'Fragmento 3 de 3: %s\n' "${F:7:3}"; } > "$X/bitacora-larga.txt"
cat > "$X/LEEME.txt" <<TXT
EXPEDIENTE PERDIDO — CYBERDO RD (caso ficticio)
Un analista escondió la flag en 3 fragmentos dentro de esta carpeta.
Arma la flag así:  FLAG{expediente_<fragmento1><fragmento2><fragmento3>}
Pistas: unos están ocultos; otro está al final de un archivo muy largo.
TXT
del_alumno "$CASA/labs"
ok "Reto del módulo 1 listo en $X"
