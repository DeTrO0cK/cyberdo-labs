#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Ciberseguridad · Práctica extra lab-4 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual). No necesita permisos de administrador.
set -uo pipefail
LECCION="lab-4"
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
# Práctica extra del Módulo 4: un «ransomware» simulado (inofensivo) y la restauración desde una copia.
# No es malware: solo cambia archivos de práctica dentro de ~/labs/lab-4 y deja su copia de seguridad al lado.
rm -rf "$LAB"; mkdir -p "$LAB/documentos" "$LAB/respaldo"
cd "$LAB/documentos" || exit 1
N=$(numero cuantos 4 7)
for i in $(seq 1 "$N"); do
  printf 'Clínica Los Mameyes (ficticia) · Expediente de práctica %03d\nPaciente: Paciente de prueba %s\nNota: control de rutina, todo normal.\n' "$i" "$(huella "pac$i" | cut -c1-6)" > "expediente-$(printf %03d "$i").txt"
done
# 1) La copia de seguridad (hecha antes del ataque) y las huellas de los originales.
tar -czf "$LAB/respaldo/documentos-2026-11-13.tar.gz" -C "$LAB" documentos
( cd "$LAB" && sha256sum documentos/*.txt > respaldo/huellas-originales.sha256 )
# 2) El «ataque»: cada archivo se reemplaza por una versión ilegible con otra extensión.
ID="MAM-$(huella victima | cut -c1-6 | tr 'a-f' 'A-F')"
for f in *.txt; do rev "$f" | base64 > "$f.bloqueado"; rm -f "$f"; done
cat > LEEME-RESCATE.txt <<TXT
TODOS SUS ARCHIVOS HAN SIDO CIFRADOS (simulación educativa de CYBERDO RD).
ID de víctima: $ID
Para recuperarlos, pague... (en la vida real: NO PAGUE. Contenga, restaure desde una copia limpia y denuncie.)
TXT
cat > "$LAB/mision.txt" <<'TXT'
MISIÓN · Práctica extra del Módulo 4 · Recuperarse de un ransomware (simulado) sin pagar
1. Mira el daño:                       ls ~/labs/lab-4/documentos ; cat ~/labs/lab-4/documentos/LEEME-RESCATE.txt
2. Mira la copia de seguridad:         ls ~/labs/lab-4/respaldo ; tar -tzf ~/labs/lab-4/respaldo/documentos-*.tar.gz
3. Quita los archivos bloqueados y la nota:
       rm ~/labs/lab-4/documentos/*.bloqueado ~/labs/lab-4/documentos/LEEME-RESCATE.txt
4. Restaura la copia:                  tar -xzf ~/labs/lab-4/respaldo/documentos-*.tar.gz -C ~/labs/lab-4
5. Comprueba que todo es idéntico al original (regla 3-2-1-1-0: «0 errores»):
       cd ~/labs/lab-4 && sha256sum -c respaldo/huellas-originales.sha256
Luego ejecuta el verificador y responde sus preguntas.
TXT
del_alumno "$CASA/labs"
ok "Práctica lab-4 lista en $LAB"
info "Lee la misión: cat ~/labs/lab-4/mision.txt"
