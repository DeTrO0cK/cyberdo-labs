#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Redes para Ciberseguridad · Laboratorio reto-4 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="reto-4"
SEMILLA="${FLAG_SEED:-cyberdo-redes-101}"   # el motor de CYBERDO pondrá una semilla distinta por estudiante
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
# Redes virtuales del laboratorio. Cada «equipo» es un espacio de red de Linux (network namespace):
# tiene sus propias interfaces, direcciones IP, rutas y programas, como si fuera otra computadora.
# Los «switches» son puentes (bridges) del sistema. Todo vive en tu máquina de práctica y se borra al reiniciarla.
RED="/run/cyberdo-red"
mac(){ printf '02:%s' "$(huella "mac|$1" | cut -c1-10 | sed 's/../&:/g;s/:$//')"; }   # MAC fija para cada equipo
instalar_herramientas(){ # instalar_herramientas comando:paquete ...
  local faltan=() p
  for p in "$@"; do command -v "${p%%:*}" >/dev/null 2>&1 || faltan+=("${p##*:}"); done
  [ ${#faltan[@]} -eq 0 ] && return 0
  info "Instalando ${faltan[*]} (puede tardar un minuto)…"
  DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null 2>&1
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${faltan[@]}" >/dev/null 2>&1 \
    || { mal "No se pudieron instalar: ${faltan[*]}. Revisa tu conexión y vuelve a ejecutar el setup."; exit 1; }
}
limpiar_red(){ # borra los equipos y switches de un laboratorio anterior
  local n
  for n in $(cat "$RED/equipos" 2>/dev/null); do
    ip netns pids "$n" 2>/dev/null | xargs -r kill 2>/dev/null
    ip netns del "$n" 2>/dev/null
    rm -rf "/etc/netns/$n"
  done
  for n in $(cat "$RED/switches" 2>/dev/null); do ip link del "$n" 2>/dev/null; done
  rm -rf "$RED/svc"; mkdir -p "$RED/svc" "$LAB"; : > "$RED/equipos"; : > "$RED/switches"
  instalar_comandos
}
equipo(){ # equipo NOMBRE [SERVIDOR_DNS]   (cada equipo tiene su propio /etc/resolv.conf en /etc/netns/NOMBRE/)
  ip netns add "$1" && ip -n "$1" link set lo up && echo "$1" >> "$RED/equipos"
  mkdir -p "/etc/netns/$1"; echo "nameserver ${2:-127.0.0.1}" > "/etc/netns/$1/resolv.conf"
}
ruta(){ ip -n "$1" route replace default via "$2"; }        # ruta EQUIPO PUERTA_DE_ENLACE
reenvio(){ ip netns exec "$1" sysctl -qw net.ipv4.ip_forward="${2:-1}"; }   # el equipo pasa a ser un router
servicio_fijo(){ # servicio_fijo NOMBRE EQUIPO "comando"   → servicio que el estudiante puede reiniciar con «reiniciar NOMBRE»
  printf '%s\n%s\n' "$2" "$3" > "$RED/svc/$1"; reiniciar "$1" >/dev/null
}
switch(){ ip link add "$1" type bridge && ip link set "$1" up && echo "$1" >> "$RED/switches"; }
conectar(){ # conectar EQUIPO SWITCH IP/MÁSCARA [INTERFAZ]   (el «cable» del lado del switch se llama EQUIPO-INTERFAZ)
  local eq="$1" sw="$2" ip="$3" ifz="${4:-eth0}" cable="${1:0:9}-${4:-eth0}"
  ip link add "$cable" type veth peer name "$ifz" netns "$eq"
  ip link set "$cable" master "$sw" up
  ip -n "$eq" link set "$ifz" address "$(mac "$eq-$ifz")"
  [ -n "$ip" ] && ip -n "$eq" addr add "$ip" dev "$ifz"
  ip -n "$eq" link set "$ifz" up
}
en_equipo(){ ip netns exec "$@"; }
servicio(){ # servicio EQUIPO comando...   deja un programa corriendo dentro del equipo
  local eq="$1"; shift
  ip netns exec "$eq" setsid "$@" >/dev/null 2>&1 < /dev/null &
}
instalar_comandos(){ # comandos de ayuda para el estudiante
  cat > /usr/local/bin/en <<'SH'
#!/bin/bash
# en EQUIPO comando…  →  ejecuta el comando dentro de ese equipo del laboratorio de CYBERDO RD.
if [ $# -lt 2 ]; then echo "Uso: en EQUIPO comando   (por ejemplo: en caja ping 192.168.10.5)"; echo "Equipos: $(cat /run/cyberdo-red/equipos 2>/dev/null | tr '\n' ' ')"; exit 1; fi
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
eq="$1"; shift
grep -qx "$eq" /run/cyberdo-red/equipos 2>/dev/null || { echo "No existe el equipo «$eq». Equipos: $(cat /run/cyberdo-red/equipos 2>/dev/null | tr '\n' ' ')"; exit 1; }
exec ip netns exec "$eq" "$@"
SH
  cat > /usr/local/bin/equipos <<'SH'
#!/bin/bash
# equipos  →  lista los equipos del laboratorio con sus interfaces, direcciones y estado.
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
for eq in $(cat /run/cyberdo-red/equipos 2>/dev/null); do
  echo "▸ $eq"; ip -n "$eq" -br addr show | grep -v '^lo ' | sed 's/^/    /'
done
SH
  cat > /usr/local/bin/reiniciar <<'SH'
#!/bin/bash
# reiniciar SERVICIO  →  vuelve a arrancar un servicio del laboratorio (por ejemplo: reiniciar dns) para que lea su configuración.
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
D=/run/cyberdo-red/svc
if [ $# -ne 1 ] || [ ! -f "$D/$1" ]; then echo "Uso: reiniciar SERVICIO   Servicios: $(ls "$D" 2>/dev/null | grep -v '\.' | tr '\n' ' ')"; exit 1; fi
eq="$(sed -n 1p "$D/$1")"; cmd="$(sed -n 2p "$D/$1")"
[ -f "$D/$1.pid" ] && kill "$(cat "$D/$1.pid")" 2>/dev/null && sleep 0.5
ip netns exec "$eq" setsid bash -c "exec $cmd" > "$D/$1.log" 2>&1 < /dev/null &
echo $! > "$D/$1.pid"; sleep 1
if kill -0 "$(cat "$D/$1.pid")" 2>/dev/null; then echo "✔ Servicio «$1» funcionando en el equipo $eq."
else echo "✘ El servicio «$1» no arrancó. Esto dijo:"; sed 's/^/    /' "$D/$1.log"; exit 1; fi
SH
  cat > /usr/local/bin/pedir-ip <<'SH'
#!/bin/bash
# pedir-ip EQUIPO  →  el equipo suelta su dirección y pide una nueva por DHCP, mostrando los mensajes (DORA).
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
[ $# -eq 1 ] && grep -qx "$1" /run/cyberdo-red/equipos 2>/dev/null || { echo "Uso: pedir-ip EQUIPO"; exit 1; }
D=/run/cyberdo-red
ip netns exec "$1" dhclient -r -pf "$D/$1.dhcp.pid" -lf "$D/$1.dhcp.leases" eth0 2>/dev/null
ip -n "$1" -4 addr flush dev eth0; rm -f "$D/$1.dhcp.leases"
ip netns exec "$1" timeout 20 dhclient -1 -v -pf "$D/$1.dhcp.pid" -lf "$D/$1.dhcp.leases" eth0 2>&1 | grep -E 'DHCP(DISCOVER|OFFER|REQUEST|ACK|NAK)|bound to|No DHCPOFFERS'
ip -n "$1" -br -4 addr show dev eth0
SH
  mkdir -p /usr/local/lib/cyberdo
  cat > /usr/local/lib/cyberdo/escuchar.py <<'PY'
# escuchar.py PUERTO [SALUDO]  →  servicio TCP mínimo del laboratorio: saluda y cierra la conexión.
import socket, sys
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("0.0.0.0", int(sys.argv[1]))); s.listen(16)
saludo = (sys.argv[2] if len(sys.argv) > 2 else "") .encode()
while True:
    c, _ = s.accept()
    try:
        if saludo: c.sendall(saludo + b"\r\n")
    except OSError: pass
    c.close()
PY
  chmod 755 /usr/local/bin/en /usr/local/bin/equipos /usr/local/bin/reiniciar /usr/local/bin/pedir-ip
}

# ---------------------------------------------------------------
requiere_root
instalar_herramientas tcpdump:tcpdump nmap:nmap curl:curl python3:python3 dig:dnsutils dnsmasq:dnsmasq-base
limpiar_red
S="$(numero red 2 250)"; N="10.30.$S"
ESC="$N.$(numero escaner 150 199)"; COMP="$N.$(numero comprometido 20 49)"; EXT="198.51.100.$(numero externo 10 250)"
ARCH=(nomina-2026.csv padron-contribuyentes.xlsx licencias-comerciales.csv cuentas-por-cobrar.xlsx)
F="${ARCH[$(numero archivo 0 3)]}"
switch sw-ayto; switch sw-internet
equipo router; reenvio router
conectar router sw-ayto "$N.1/24" lan; conectar router sw-internet 198.51.100.1/24 wan
equipo servidor;  conectar servidor sw-ayto "$N.10/24"; ruta servidor "$N.1"
equipo dns;       conectar dns sw-ayto "$N.53/24"
for e in "pc-alcaldia:$N.21" "pc-catastro:$COMP" "pc-tesoreria:$N.50" "visitante:$ESC"; do
  n="${e%%:*}"; ip="${e#*:}"; [ "$ip" = "$COMP" ] && n=pc-rentas
  equipo "$n" "$N.53"; conectar "$n" sw-ayto "$ip/24"; ruta "$n" "$N.1"; done
equipo exterior; conectar exterior sw-internet "$EXT/24"; ruta exterior 198.51.100.1
cat > "$RED/dns-r4.conf" <<CONF
no-resolv
no-hosts
interface=eth0
bind-interfaces
host-record=intranet.villa-ambar.example,$N.10
host-record=actualizaciones-soporte.example,$EXT
CONF
servicio_fijo dns dns "dnsmasq --no-daemon --conf-file=$RED/dns-r4.conf"
E=/usr/local/lib/cyberdo/escuchar.py
mkdir -p "$RED/web"; echo "Intranet municipal" > "$RED/web/index.html"
servicio servidor python3 -m http.server 80 --directory "$RED/web"; servicio servidor python3 "$E" 22 "SSH-2.0-OpenSSH_9.6"
cat > "$RED/recibe.py" <<'PY'
from http.server import BaseHTTPRequestHandler, HTTPServer
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length", 0))); self.send_response(200); self.end_headers(); self.wfile.write(b"ok")
HTTPServer(("0.0.0.0", 8080), H).serve_forever()
PY
servicio exterior python3 "$RED/recibe.py"
sleep 1
# Se captura TODO lo que pasa por el switch del ayuntamiento durante unos segundos.
timeout 25 tcpdump -i sw-ayto -n -U -s 0 -w "$LAB/ayuntamiento.pcap" not arp and not ip6 >/dev/null 2>&1 & CAP=$!
sleep 1
for p in pc-alcaldia pc-tesoreria; do en_equipo "$p" curl -s --max-time 2 "http://$N.10/" >/dev/null; done
en_equipo visitante nmap -sT -Pn -T4 -p 21,22,23,25,80,110,139,443,445,3389 "$N.10" "$N.21" "$N.50" >/dev/null 2>&1
en_equipo pc-alcaldia dig +short +time=1 intranet.villa-ambar.example >/dev/null
en_equipo pc-rentas dig +short +time=1 actualizaciones-soporte.example >/dev/null
head -c 3000 /dev/urandom | base64 > "$RED/datos"
en_equipo pc-rentas curl -s --max-time 3 -F "archivo=@$RED/datos;filename=$F" "http://actualizaciones-soporte.example:8080/subir" >/dev/null
en_equipo pc-tesoreria curl -s --max-time 2 "http://$N.10/" >/dev/null
sleep 1; kill "$CAP" 2>/dev/null; wait "$CAP" 2>/dev/null
cat > "$LAB/mision.txt" <<TXT
Reto del Módulo 4 · Algo raro en el ayuntamiento

El Ayuntamiento de Villa Ámbar sospecha que le están robando datos. El técnico dejó grabado todo el tráfico
de la red municipal ($N.0/24) durante unos segundos: ~/labs/reto-4/ayuntamiento.pcap

Analízalo como un investigador y responde:
  1. ¿Qué equipo hizo un escaneo de puertos? (muchos SYN a muchos puertos distintos)
  2. ¿Qué equipo interno está comprometido? (consulta un dominio extraño y envía datos hacia fuera)
  3. ¿A qué IP externa se enviaron los datos?
  4. ¿Cómo se llama el archivo que salió?

Filtros útiles de tcpdump:
  tcpdump -n -r ~/labs/reto-4/ayuntamiento.pcap 'tcp[tcpflags] == tcp-syn' | awk '{print \$3}' | sort | uniq -c
  tcpdump -n -r ~/labs/reto-4/ayuntamiento.pcap port 53
  tcpdump -n -A -r ~/labs/reto-4/ayuntamiento.pcap 'tcp port 8080' | grep -i filename
TXT
del_alumno "$CASA/labs"
ok "Reto del Módulo 4 listo en $LAB"
info "Empieza con: cat ~/labs/reto-4/mision.txt"
