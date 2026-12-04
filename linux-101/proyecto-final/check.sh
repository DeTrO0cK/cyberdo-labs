#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio proyecto-final (verificación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="proyecto-final"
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
[ -f "$CASA/proyecto/LEEME.txt" ] || { mal "No encuentro el proyecto. Ejecuta primero su setup.sh."; exit 1; }
PUNTOS=0
puntos(){ # puntos N "descripción" comando...   (suma N si se cumple)
  local n="$1" d="$2"; shift 2
  if "$@" >/dev/null 2>&1; then ok "[+$n] $d"; PUNTOS=$((PUNTOS+n)); else mal "[ 0/$n] $d"; FALLOS=$((FALLOS+1)); fi
}
ATK="203.0.113.$(numero atk 10 250)"
P="$CASA/proyecto"
EF=$(sshd -T 2>/dev/null)
sin_acceso_libre(){ getent passwd "$1" >/dev/null || return 0; [ -n "$(getent shadow "$1" | cut -d: -f2)" ]; }
bloqueada(){ getent passwd "$1" >/dev/null || return 0; case "$(getent shadow "$1" | cut -d: -f2)" in '!'*|'*'*) return 0;; *) return 1;; esac; }

echo; info "ANÁLISIS (20 puntos)"
preguntar R1 "¿Desde qué IP se hizo el ataque de fuerza bruta que terminó en un acceso?"
preguntar R2 "¿Qué cuenta logró comprometer el atacante?"
preguntar R3 "¿En qué puerto escuchaba la puerta trasera?"
preguntar R4 "¿Cómo se llamaba el servicio de systemd que la lanzaba?"
puntos 5 "IP del atacante"             test "$(minus "$R1")" = "$ATK"
puntos 5 "Cuenta comprometida"         test "$(minus "$R2")" = "cajero2"
puntos 5 "Puerto de la puerta trasera" test "$(minus "$R3")" = "31337"
puntos 5 "Servicio malicioso"          bash -c "case '$(minus "$R4")' in farmacia-sync|farmacia-sync.service) true;; *) false;; esac"

echo; info "CORRECCIÓN (40 puntos)"
puntos 5 "recetas.csv ya no es accesible para «otros»"                bash -c "[ \$(( 8#\$(stat -c %a /srv/farmacia/recetas.csv) & 8#007 )) -eq 0 ]"
puntos 5 "buscar-inventario ya no tiene SUID"                         bash -c "[ ! -u /usr/local/bin/buscar-inventario ]"
puntos 5 "farmacia-sync detenido, deshabilitado y el puerto cerrado"  bash -c "! systemctl is-active --quiet farmacia-sync && ! systemctl is-enabled --quiet farmacia-sync && ! ss -tlnH | awk '{print \$4}' | grep -qE ':31337\$'"
puntos 5 "SSH no permite entrar como root"                            bash -c "echo '$EF' | grep -qx 'permitrootlogin no' && systemctl is-active --quiet ssh"
puntos 5 "Cortafuegos activo, deniega lo entrante y permite SSH"      bash -c "ufw status verbose | grep -q 'Status: active' && ufw status verbose | grep -q 'deny (incoming)' && ufw status | grep -qE '^(22|22/tcp|OpenSSH)[[:space:]]+ALLOW'"
puntos 5 "soporte_tmp fuera de sudo y sin acceso sin contraseña"      bash -c "! id -nG soporte_tmp 2>/dev/null | grep -qw sudo && $(declare -f sin_acceso_libre); sin_acceso_libre soporte_tmp"
puntos 5 "La cuenta comprometida (cajero2) está bloqueada"            bash -c "$(declare -f bloqueada); bloqueada cajero2"
puntos 5 "La tarea programada solo la modifica root"                  bash -c "f=/etc/cron.d/farmacia-respaldo; [ ! -e \$f ] || { [ \$(stat -c %U \$f) = root ] && [ \$(( 8#\$(stat -c %a \$f) & 8#022 )) -eq 0 ]; }"

echo; info "SCRIPT DE AUDITORÍA (15 puntos)"
SALIDA=""
[ -f "$P/auditoria.sh" ] && SALIDA=$(cd "$P" && HOME="$CASA" timeout 120 bash "$P/auditoria.sh" 2>/dev/null || true)
# Se ejecuta el script contra el estado ORIGINAL: buscamos que sepa detectar cada cosa en el registro y en el sistema.
puntos 5 "auditoria.sh encuentra la IP del atacante en el registro"  bash -c "printf '%s' \"\$0\" | grep -qF '$ATK'" "$SALIDA"
puntos 5 "auditoria.sh lista los SUID de /usr/local"                 bash -c "printf '%s' \"\$0\" | grep -qE '(SUID|suid)'" "$SALIDA"
puntos 5 "auditoria.sh lista los puertos en escucha"                 bash -c "printf '%s' \"\$0\" | grep -qE ':22\\b'" "$SALIDA"

echo; info "ENTREGA (sin puntos automáticos: la revisa una persona con la rúbrica)"
revisar "Guardaste evidencias en ~/proyecto/evidencias/ (al menos 2 archivos)" bash -c "[ \$(find '$P/evidencias' -type f | wc -l) -ge 2 ]"
revisar "Los datos de pacientes siguen intactos"                    bash -c "[ \"\$(sha256sum /srv/farmacia/recetas.csv | cut -d' ' -f1)\" = \"\$(cat /var/lib/.cyberdo-pf-huella)\" ]"
revisar "Existe ~/proyecto/informe.md, completo"                    bash -c "[ -f '$P/informe.md' ] && ! grep -q '_(completa' '$P/informe.md' && [ \$(wc -w < '$P/informe.md') -ge 250 ]"

echo
printf '\033[1m📊 Puntuación automática: %s / 75\033[0m  (informe 15 + ética y orden 10 los evalúa una persona)\n' "$PUNTOS"
entregar farmacia
