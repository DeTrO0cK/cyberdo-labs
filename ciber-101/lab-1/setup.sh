#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Ciberseguridad · Práctica extra lab-1 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual). No necesita permisos de administrador.
set -uo pipefail
LECCION="lab-1"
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

# ---------------------------------------------------------------
# Práctica extra del Módulo 1: comprobar la integridad de unas facturas con su huella SHA-256.
rm -rf "$LAB"; mkdir -p "$LAB/facturas"
cd "$LAB/facturas" || exit 1
CUENTA_BUENA="0042-118-55"
CUENTA_MALA="0099-$(numero cuenta 100 999)-$(numero cuenta2 10 99)"
ALTERADA="$(elegir alterada factura-1041.txt factura-1042.txt factura-1043.txt factura-1044.txt)"
for n in 1041 1042 1043 1044; do
  monto=$(( $(numero "monto$n" 8 60) * 1000 ))
  cat > "factura-$n.txt" <<TXT
DISTRIBUIDORA EL CIBAO (ficticia) · Factura $n
Cliente: Colmado de Doña Carmen, Villa Mella
Mercancía: refrescos, arroz, aceite y galletas
Total a pagar: RD\$$(printf "%'d" "$monto" 2>/dev/null || echo "$monto")
Pagar a: Banco Ámbar del Caribe, cuenta $CUENTA_BUENA, a nombre de Distribuidora El Cibao
TXT
done
# El suplidor publica las huellas de las facturas originales.
sha256sum factura-*.txt > huellas-suplidor.sha256
# Alguien cambia la cuenta de una factura por el camino.
sed -i "s/cuenta $CUENTA_BUENA/cuenta $CUENTA_MALA/" "$ALTERADA"
cat > "$LAB/mision.txt" <<'TXT'
MISIÓN · Práctica extra del Módulo 1 · Huellas digitales
Doña Carmen recibió 4 facturas por correo. El suplidor publicó en su página las huellas SHA-256
de las facturas originales (archivo huellas-suplidor.sha256). Una de ellas fue alterada por el camino.
1. Entra en la carpeta:            cd ~/labs/lab-1/facturas
2. Calcula una huella:             sha256sum factura-1041.txt
3. Compara todas con las del suplidor:   sha256sum -c huellas-suplidor.sha256
4. Mira el contenido de la alterada:      cat NOMBRE-DEL-ARCHIVO
Luego ejecuta el verificador y responde sus preguntas.
TXT
del_alumno "$CASA/labs"
ok "Práctica lab-1 lista en $LAB"
info "Lee la misión: cat ~/labs/lab-1/mision.txt"
