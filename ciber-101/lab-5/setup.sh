#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Ciberseguridad · Práctica extra lab-5 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual). No necesita permisos de administrador.
set -uo pipefail
LECCION="lab-5"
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
# Práctica extra del Módulo 5: investigar un registro de accesos con grep, sort y uniq.
rm -rf "$LAB"; mkdir -p "$LAB"
cd "$LAB" || exit 1
IP_MALA="198.51.100.$(numero ip 20 240)"
VICTIMA="$(elegir victima cajera2 oficial3 contador1 asistente4)"
HORA="03:$(printf %02d "$(numero minuto 10 50)")"
USUARIOS=(gerente cajera1 cajera2 oficial1 oficial2 oficial3 contador1 asistente4 soporte)
{
  # Actividad normal en horario de oficina desde la red de la cooperativa (192.0.2.x).
  for d in 07 08 09; do
    for i in $(seq 1 45); do
      u=${USUARIOS[$(( (i*7 + 10#$d) % 9 ))]}
      h=$(( 8 + (i*5) % 9 )); m=$(( (i*13) % 60 ))
      r="EXITO"; [ $(( i % 11 )) -eq 0 ] && r="FALLO"
      printf '2027-02-%s %02d:%02d:%02d usuario=%s ip=192.0.2.%d resultado=%s\n' "$d" "$h" "$m" $(( i % 60 )) "$u" $(( 10 + i % 30 )) "$r"
    done
  done
  # Madrugada del 10: fuerza bruta contra varias cuentas desde una IP externa.
  for i in $(seq 1 60); do
    u=${USUARIOS[$(( i % 9 ))]}
    printf '2027-02-10 03:%02d:%02d usuario=%s ip=%s resultado=FALLO\n' $(( i / 6 )) $(( (i*7) % 60 )) "$u" "$IP_MALA"
  done
  printf '2027-02-10 %s:07 usuario=%s ip=%s resultado=EXITO\n' "$HORA" "$VICTIMA" "$IP_MALA"
  # Ruido: otra IP externa con pocos fallos.
  for i in 1 2 3; do printf '2027-02-10 04:1%d:00 usuario=gerente ip=203.0.113.9 resultado=FALLO\n' "$i"; done
} | sort > accesos.log
cat > mision.txt <<'TXT'
MISIÓN · Práctica extra del Módulo 5 · Investigar un registro de accesos
accesos.log es el registro de inicios de sesión del sistema de la Cooperativa Valle Verde (ficticia).
La red de la oficina usa direcciones 192.0.2.x. Hubo un ataque de madrugada.
1. Mira el principio y el tamaño:              head ~/labs/lab-5/accesos.log ; wc -l ~/labs/lab-5/accesos.log
2. Solo los fallos:                             grep FALLO ~/labs/lab-5/accesos.log
3. Cuenta los fallos por IP (de más a menos):   grep FALLO ~/labs/lab-5/accesos.log | grep -o 'ip=[0-9.]*' | sort | uniq -c | sort -rn
4. ¿Logró entrar esa IP?                        grep 'ip=LA_IP' ~/labs/lab-5/accesos.log | grep EXITO
Luego ejecuta el verificador y responde sus preguntas.
TXT
del_alumno "$CASA/labs"
ok "Práctica lab-5 lista en $LAB"
info "Lee la misión: cat ~/labs/lab-5/mision.txt"
