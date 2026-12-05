#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Ciberseguridad · Práctica extra lab-2 (preparación)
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

# ---------------------------------------------------------------
# Práctica extra del Módulo 2: leer los encabezados de varios correos con la terminal.
rm -rf "$LAB"; mkdir -p "$LAB/correos"
cd "$LAB/correos" || exit 1
FALSO="$(elegir falso correo-1.eml correo-2.eml correo-3.eml correo-4.eml)"
IP_MALA="203.0.113.$(numero ip 20 240)"
RESP_MALA="$(elegir reply soporte.ambar@correo-gratis.example ayuda-ambar@buzon-libre.example atencion.ambar@mail-rapido.example)"
legitimo(){ # legitimo archivo asunto
  cat > "$1" <<TXT
Return-Path: <rebotes@bancoambar.example>
Received: from mx2.bancoambar.example (mx2.bancoambar.example [198.51.100.$(numero "ip$1" 2 19)])
        by mx.correo.example with ESMTPS; Tue, 1 Dec 2026 09:00:12 -0400
Authentication-Results: mx.correo.example; spf=pass smtp.mailfrom=bancoambar.example; dkim=pass header.d=bancoambar.example; dmarc=pass header.from=bancoambar.example
From: "Banco Ámbar del Caribe" <avisos@bancoambar.example>
Reply-To: <avisos@bancoambar.example>
To: <carmen.perez@correo.example>
Subject: $2
Date: Tue, 1 Dec 2026 09:00:10 -0400
Content-Type: text/plain; charset=utf-8

Estimada clienta: $2. Recuerde que nunca le pediremos claves, códigos ni coordenadas.
Banco Ámbar del Caribe
TXT
}
falso(){
  cat > "$1" <<TXT
Return-Path: <bounce-$(numero rp 1000 9999)@mailer.envios-masivos.example>
Received: from mailer.envios-masivos.example (mailer.envios-masivos.example [$IP_MALA])
        by mx.correo.example with ESMTP; Tue, 1 Dec 2026 05:41:52 -0400
Authentication-Results: mx.correo.example; spf=fail smtp.mailfrom=envios-masivos.example; dkim=none; dmarc=fail header.from=bancoambar.example
From: "Banco Ámbar del Caribe" <avisos@bancoambar.example>
Reply-To: <$RESP_MALA>
To: <carmen.perez@correo.example>
Subject: Su cuenta será suspendida hoy
Date: Tue, 1 Dec 2026 05:41:50 -0400
Content-Type: text/plain; charset=utf-8

Estimada clienta: detectamos un acceso inusual. Confirme sus datos hoy en
https://bancoambar.example.verificar-datos.example/acceso o su cuenta será suspendida.
TXT
}
asuntos=("Nuevo horario de sucursales" "Su estado de cuenta de noviembre está disponible" "Cambios en las tarifas de 2027")
i=0
for f in correo-1.eml correo-2.eml correo-3.eml correo-4.eml; do
  if [ "$f" = "$FALSO" ]; then falso "$f"; else legitimo "$f" "${asuntos[$i]}"; i=$((i+1)); fi
done
cat > "$LAB/mision.txt" <<'TXT'
MISIÓN · Práctica extra del Módulo 2 · Encabezados de correo
Los 4 correos de la carpeta dicen venir de avisos@bancoambar.example. Solo uno es falso.
1. Entra en la carpeta:                       cd ~/labs/lab-2/correos
2. Mira el remitente de todos:                grep -H "^From:" *.eml
3. Mira el resultado de SPF, DKIM y DMARC:    grep -H "^Authentication-Results:" *.eml
4. Mira qué servidor entregó cada uno:        grep -H -A1 "^Received:" *.eml
5. Mira a dónde irían tus respuestas:         grep -H "^Reply-To:" *.eml
Luego ejecuta el verificador y responde sus preguntas.
TXT
del_alumno "$CASA/labs"
ok "Práctica lab-2 lista en $LAB"
info "Lee la misión: cat ~/labs/lab-2/mision.txt"
