#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio 2-1 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="2-1"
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
R="$LAB/servidor"; rm -rf "$R"; mkdir -p "$R"
mkdir -p "$R"/{etc/app,var/www/html,var/backups,home/{ana,luis,marta}/documentos,opt/inventario,tmp}
for d in etc/app var/www/html home/ana/documentos home/luis/documentos home/marta/documentos opt/inventario; do
  for i in 1 2 3; do echo "archivo de trabajo $i" > "$R/$d/nota-$i.txt"; done
done
echo "<h1>Ferretería Ozama (ficticia)</h1>" > "$R/var/www/html/index.html"
for f in var/backups/credenciales-2024.bak home/luis/documentos/clientes.bak opt/inventario/precios.bak tmp/config.bak; do
  echo "respaldo viejo" > "$R/$f"
done
mkdir -p "$R/home/marta/documentos/.personal/privado"; echo "nada" > "$R/home/marta/documentos/.personal/privado/diario.txt"
# Tres archivos grandes (no ocupan disco: son "dispersos"). Solo uno es reciente: ese tiene el código.
grande(){ printf '%s\n' "$2" > "$1"; truncate -s "$3" "$1"; }
grande "$R/var/backups/base-de-datos-vieja.sql" "copia antigua, sin código" 9M
grande "$R/opt/inventario/fotos.tar" "fotos de productos" 7M
grande "$R/tmp/.volcado.bin" "Código: $(huella grande | cut -c1-6)" 6M
touch -d '45 days ago' "$R/var/backups/base-de-datos-vieja.sql"
touch -d '30 days ago' "$R/opt/inventario/fotos.tar"
touch -d '3 hours ago' "$R/tmp/.volcado.bin"
del_alumno "$CASA/labs"
ok "Laboratorio 2.1 listo en $R"
