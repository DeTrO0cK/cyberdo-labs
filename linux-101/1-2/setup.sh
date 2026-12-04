#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 1-2 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="1-2"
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
mkdir -p "$LAB/bin"
A="$(huella codigo-a | cut -c1-6)"; B="$(huella codigo-b | cut -c1-6)"
cat > "$LAB/bin/cyberscan" <<TXT
#!/usr/bin/env bash
# cyberscan: herramienta de práctica de CYBERDO RD (no escanea nada de verdad).
case "\${1:-}" in
  -h|--help) cat <<'AYUDA'
Uso: cyberscan [OPCIÓN] [OBJETIVO]
Herramienta de práctica: simula un escáner para aprender a leer la ayuda.

Opciones:
  -h, --help                 muestra esta ayuda y termina
  -V, --version              muestra la versión
  -o, --objetivo IP          IP a "escanear" (simulado)
      --codigo-entrenamiento muestra tu código de entrenamiento
AYUDA
  ;;
  -V|--version) echo "cyberscan 1.2 (CYBERDO RD)";;
  -o|--objetivo) echo "Simulando escaneo de \${2:-127.0.0.1}... (solo práctica)";;
  --codigo-entrenamiento) echo "Código de entrenamiento: $A";;
  "") echo "cyberscan: falta una opción. Prueba: cyberscan --help" >&2; exit 2;;
  *) echo "cyberscan: opción desconocida '\$1'. Prueba: cyberscan --help" >&2; exit 2;;
esac
TXT
chmod +x "$LAB/bin/cyberscan"
echo "Segundo código: $B" > "$LAB/nota_secreta_para_quien_domina_la_tecla_tabulador.txt"
del_alumno "$CASA/labs"
ok "Laboratorio 1.2 listo en $LAB"
info "La herramienta está en ~/labs/1-2/bin/cyberscan"
