#!/usr/bin/env bash
# CYBERDO RD · Introducción a Linux para Ciberseguridad · Laboratorio proyecto-final (preparación)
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

# ---------------------------------------------------------------
requiere_root
[ -d /run/systemd/system ] || { mal "El proyecto final necesita systemd: usa el playground de Ubuntu de Killercoda o tu máquina virtual."; exit 1; }
export DEBIAN_FRONTEND=noninteractive
grupo(){ getent group "$1" >/dev/null || groupadd "$1"; }
usuario(){ # usuario NOMBRE [opciones de useradd...]
  local n="$1"; shift; id -u "$n" >/dev/null 2>&1 || useradd "$@" "$n"; }

faltan=""; command -v sshd >/dev/null || [ -x /usr/sbin/sshd ] || faltan="openssh-server"; command -v ufw >/dev/null || faltan="$faltan ufw"; command -v python3 >/dev/null || faltan="$faltan python3"
[ -n "$faltan" ] && { info "Instalando:$faltan…"; apt-get update -qq && apt-get install -y -qq $faltan >/dev/null; }
info "Montando el servidor de Farmacia Malecón (ficticia)…"
# --- personas y grupos ---
grupo farmacia
usuario farmaceutica -m -s /bin/bash -c "Regente farmacéutica (ficticia)"; usermod -aG farmacia farmaceutica
usuario cajero1 -m -s /bin/bash -c "Cajero 1 (ficticio)"
usuario cajero2 -m -s /bin/bash -c "Cajero 2 (ficticio)"
echo "cajero2:Farmacia2026" | chpasswd
userdel -r soporte_tmp >/dev/null 2>&1 || true
useradd -m -s /bin/bash -c "Soporte temporal" soporte_tmp; passwd -d soporte_tmp >/dev/null; usermod -aG sudo soporte_tmp
# --- datos de pacientes (ficticios) ---
mkdir -p /srv/farmacia
{ echo "receta,paciente,medicamento,fecha"
  for i in $(seq 1 25); do echo "R-$((1000+i)),Paciente ficticio $i,Medicamento $((i%7+1)),2026-11-$((i%28+1))"; done; } > /srv/farmacia/recetas.csv
chown root:farmacia /srv/farmacia/recetas.csv; chmod 666 /srv/farmacia/recetas.csv
sha256sum /srv/farmacia/recetas.csv | cut -d' ' -f1 > /var/lib/.cyberdo-pf-huella; chmod 600 /var/lib/.cyberdo-pf-huella
# --- registro de accesos con el ataque ---
mkdir -p /var/log/farmacia
ATK="203.0.113.$(numero atk 10 250)"; OTRA="198.51.100.$(numero otra 10 250)"
{
  for i in $(seq 10 49); do echo "Nov 28 02:$i:0$((i%10)) farmacia sshd[$((3000+i))]: Failed password for cajero$((i%2+1)) from $ATK port $((40000+i)) ssh2"; done
  for i in $(seq 1 6);   do echo "Nov 28 0$i:15:00 farmacia sshd[$((4000+i))]: Failed password for root from $OTRA port $((50000+i)) ssh2"; done
  echo "Nov 28 02:51:12 farmacia sshd[3100]: Accepted password for cajero2 from $ATK port 40100 ssh2"
  echo "Nov 28 02:53:40 farmacia sudo:  soporte_tmp : TTY=pts/1 ; PWD=/home/soporte_tmp ; USER=root ; COMMAND=/usr/bin/systemctl enable --now farmacia-sync.service"
  echo "Nov 28 08:02:11 farmacia sshd[5100]: Accepted publickey for farmaceutica from 192.168.10.5 port 51000 ssh2"
} | sort -k3 > /var/log/farmacia/auth.log
# --- programa con SUID peligroso ---
cp /usr/bin/find /usr/local/bin/buscar-inventario; chown root:root /usr/local/bin/buscar-inventario; chmod 4755 /usr/local/bin/buscar-inventario
# --- servicio malicioso (simulado) ---
mkdir -p /opt/.farmacia-sync
cat > /opt/.farmacia-sync/sync.py <<'TXT'
# SIMULACIÓN de una puerta trasera (CYBERDO RD, con fines educativos): acepta conexiones y las cierra. No ejecuta nada.
import socket
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("0.0.0.0", 31337)); s.listen(5)
while True:
    c, _ = s.accept(); c.sendall(b"sync ok\n"); c.close()
TXT
cat > /etc/systemd/system/farmacia-sync.service <<'TXT'
[Unit]
Description=Farmacia inventory sync
After=network.target
[Service]
ExecStart=/usr/bin/python3 /opt/.farmacia-sync/sync.py
Restart=always
RestartSec=2
[Install]
WantedBy=multi-user.target
TXT
systemctl daemon-reload; systemctl enable --now farmacia-sync.service >/dev/null 2>&1
# --- SSH y cortafuegos ---
mkdir -p /etc/ssh/sshd_config.d
printf '# Ajustes del técnico anterior (ficticio)\nPermitRootLogin yes\n' > /etc/ssh/sshd_config.d/20-farmacia.conf
systemctl restart ssh >/dev/null 2>&1 || true
ufw --force reset >/dev/null 2>&1 || true; ufw --force disable >/dev/null 2>&1 || true
# --- tarea programada ---
printf '#!/bin/bash\ntar czf /var/backups/farmacia-$(date +%%F).tgz /srv/farmacia 2>/dev/null\n' > /usr/local/sbin/respaldo-farmacia.sh; chmod 755 /usr/local/sbin/respaldo-farmacia.sh
printf '# Respaldo diario de Farmacia Malecón (ficticia)\n0 23 * * * root /usr/local/sbin/respaldo-farmacia.sh\n' > /etc/cron.d/farmacia-respaldo; chmod 666 /etc/cron.d/farmacia-respaldo
# --- carpeta de trabajo ---
mkdir -p "$CASA/proyecto/evidencias"
cat > "$CASA/proyecto/plantilla-informe.md" <<'PLANTILLA'
# Informe de auditoría — Servidor de Farmacia Malecón

> *Caso ficticio con fines educativos.* Sustituye cada `_(completa)_` por tu texto. El verificador comprueba que no quede ninguno.

**Analista:** _(completa)_
**Fecha:** _(completa)_
**Alcance autorizado:** servidor de práctica de Farmacia Malecón (Killercoda o máquina virtual propia). Ningún otro equipo.

## 1. Resumen ejecutivo

En 3 a 5 líneas y sin tecnicismos, para la dueña de la farmacia: ¿qué pasó?, ¿qué tan grave es?, ¿qué se hizo?

_(completa)_

## 2. Línea de tiempo del incidente

| Hora | Qué ocurrió | Evidencia (archivo o comando) |
|---|---|---|
| _(completa)_ | | |

## 3. Hallazgos

Uno por fila. Gravedad: Alta, Media o Baja.

| # | Hallazgo | Gravedad | Evidencia | Corrección aplicada |
|---|---|---|---|---|
| 1 | _(completa)_ | | | |

## 4. Evidencias conservadas

¿Qué copiaste a `~/proyecto/evidencias/` antes de corregir, y por qué?

_(completa)_

## 5. Recomendaciones

Al menos 3, ordenadas por prioridad (por ejemplo: cambiar contraseñas, actualizar, revisar cada semana con `auditoria.sh`).

_(completa)_

## 6. Declaración ética

Confirmo que trabajé solo en el entorno autorizado, que no borré ni alteré datos de pacientes y que conservé las evidencias antes de corregir.

_(completa: tu nombre)_
PLANTILLA
cat > "$CASA/proyecto/LEEME.txt" <<'TXT'
Proyecto final · Farmacia Malecón (ficticia)
1. Investiga: /var/log/farmacia/auth.log, usuarios, permisos, SUID, puertos, servicios, SSH, cortafuegos y cron.
2. ANTES de corregir, copia las evidencias a ~/proyecto/evidencias/
3. Corrige lo inseguro SIN borrar ni alterar los datos de pacientes (/srv/farmacia/recetas.csv).
4. Escribe ~/proyecto/auditoria.sh (tu script del Módulo 5, ampliado).
5. Escribe ~/proyecto/informe.md a partir de plantilla-informe.md.
6. Verifica con el check.sh del proyecto.
TXT
del_alumno "$CASA/proyecto"
mkdir -p "$LAB"; del_alumno "$CASA/labs"
sleep 1
ok "Servidor de Farmacia Malecón (ficticia) listo. Lee ~/proyecto/LEEME.txt y empieza la auditoría."
