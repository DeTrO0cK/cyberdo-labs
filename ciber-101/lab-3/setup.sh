#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Ciberseguridad · Práctica extra lab-3 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual). No necesita permisos de administrador.
set -uo pipefail
LECCION="lab-3"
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
# Práctica extra del Módulo 3: un ataque de diccionario contra huellas SIN sal, y por qué la sal lo frena.
rm -rf "$LAB"; mkdir -p "$LAB/bin"
cd "$LAB" || exit 1
# Diccionario: contraseñas muy usadas y variaciones típicas (nombres, equipos, lugares y años).
{
  printf '%s\n' 123456 12345678 123456789 password qwerty abc123 111111 teamo iloveyou admin 000000 654321 dominicana \
    santodomingo santiago escogido licey aguilas toros estrellas bachata merengue mangu habichuela colmado mamajuana \
    morir sancocho playa caribe quisqueya duarte
  for base in carmen maria jose juan ana luis pedro rosa yanet esteban kelvin junior rocky dominicana licey escogido; do
    for anio in 1999 2000 2005 2010 2020 2023 2024 2025 2026; do printf '%s%s\n%s%s!\n' "$base" "$anio" "${base^}" "$anio"; done
    printf '%s123\n%s1\n' "$base" "$base"
  done
} | sort -u > diccionario.txt
USUARIOS=(ana luis pedro maria jose)
# Tres usuarios con contraseñas que están en el diccionario (cambian según la semilla) y dos con frases al azar.
P1="$(elegir p1 licey2024 rocky2020 dominicana1 escogido2025)"
P2="$(elegir p2 teamo Maria2023! santiago carmen2024)"
P3="$(elegir p3 123456 qwerty juan123 bachata)"
P4="nube-$(huella frase4 | cut -c1-4)-tambora-faro-lapiz"
P5="mango verde $(numero frase5 10 99) cuaderno lluvia"
PASS=("$P1" "$P4" "$P2" "$P3" "$P5")
: > hashes.txt
for i in 0 1 2 3 4; do printf '%s:%s\n' "${USUARIOS[$i]}" "$(printf '%s' "${PASS[$i]}" | sha256sum | cut -d' ' -f1)" >> hashes.txt; done
# El mismo «123456» para ana y luis, pero CON sal distinta: las huellas ya no se parecen.
: > hashes-con-sal.txt
for u in ana luis; do s="$(huella "sal$u" | cut -c1-8)"; printf '%s:%s:%s\n' "$u" "$s" "$(printf '%s%s' "$s" 123456 | sha256sum | cut -d' ' -f1)" >> hashes-con-sal.txt; done
cat > bin/romper <<'SCRIPT'
#!/usr/bin/env bash
# romper: ataque de diccionario de práctica (CYBERDO RD). Uso: romper hashes.txt diccionario.txt
# Calcula la huella SHA-256 de cada palabra del diccionario y la compara con las huellas robadas.
[ $# -eq 2 ] || { echo "Uso: romper ARCHIVO_DE_HUELLAS DICCIONARIO"; exit 2; }
declare -A tabla
while IFS= read -r palabra; do tabla["$(printf '%s' "$palabra" | sha256sum | cut -d' ' -f1)"]="$palabra"; done < "$2"
encontradas=0
while IFS=: read -r usuario h; do
  if [ -n "${tabla[$h]:-}" ]; then echo "ENCONTRADA  $usuario → ${tabla[$h]}"; encontradas=$((encontradas+1))
  else echo "resiste     $usuario"; fi
done < "$1"
echo "Probadas $(wc -l < "$2") palabras · encontradas: $encontradas"
SCRIPT
chmod +x bin/romper
cat > mision.txt <<'TXT'
MISIÓN · Práctica extra del Módulo 3 · Ataque de diccionario (solo con datos de práctica)
hashes.txt son huellas SHA-256 SIN sal «filtradas» de una tienda ficticia (usuario:huella).
1. Entra en la carpeta:                            cd ~/labs/lab-3
2. Mira las huellas y el tamaño del diccionario:   cat hashes.txt ; wc -l diccionario.txt
3. Calcula a mano la huella de una palabra:        printf 'teamo' | sha256sum
4. Lanza el ataque de diccionario:                 ./bin/romper hashes.txt diccionario.txt
5. Ahora mira las huellas CON sal de ana y luis:   cat hashes-con-sal.txt
   (formato usuario:sal:huella; los dos usan la contraseña 123456)
Luego ejecuta el verificador y responde sus preguntas.
TXT
del_alumno "$CASA/labs"
ok "Práctica lab-3 lista en $LAB"
info "Lee la misión: cat ~/labs/lab-3/mision.txt"
