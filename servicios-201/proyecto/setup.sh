#!/usr/bin/env bash
# CYBERDO RD · Protocolos, Puertos y Servicios · Laboratorio proyecto (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="proyecto"
SEMILLA="${FLAG_SEED:-cyberdo-servicios-201}"   # el motor de CYBERDO pondrá una semilla distinta por estudiante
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
    local i; for i in $(seq 1 20); do [ -z "$(ip netns pids "$n" 2>/dev/null)" ] && break; sleep 0.5; done
    ip netns pids "$n" 2>/dev/null | xargs -r kill -9 2>/dev/null; sleep 0.3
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
# Ayudantes propios de servicios-201
red_basica(){ # la red de casi todos los laboratorios: tu máquina 10.20.0.1 y el equipo «servidor» 10.20.0.10
  switch sw-lab; ip addr add 10.20.0.1/24 dev sw-lab 2>/dev/null
  equipo servidor; conectar servidor sw-lab 10.20.0.10/24
}
instalar_ayudantes(){
  mkdir -p /usr/local/lib/cyberdo
  cat > /usr/local/lib/cyberdo/conversar.py <<'PY'
# conversar.py PUERTO SALUDO PALABRA RESPUESTA  →  servicio TCP que saluda, espera una palabra y, si es la correcta, responde.
import socket, sys, threading
p, saludo, clave, resp = int(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4]
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(("0.0.0.0", p)); s.listen(16)
def atender(c):
    try:
        c.settimeout(30); c.sendall((saludo + "\r\n").encode()); dato = c.recv(200).decode(errors="ignore").strip()
        if dato.upper() == "AYUDA": r = f"Comandos: AYUDA, {clave.upper()}"
        elif dato.lower() == clave.lower(): r = resp
        else: r = "ERR comando desconocido. Prueba: AYUDA"
        c.sendall((r + "\r\n").encode())
    except OSError: pass
    finally: c.close()
while True:
    c, _ = s.accept(); threading.Thread(target=atender, args=(c,), daemon=True).start()
PY
  cat > /usr/local/lib/cyberdo/udp_eco.py <<'PY'
# udp_eco.py PUERTO RESPUESTA  →  servicio UDP que responde a cualquier mensaje.
import socket, sys
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(("0.0.0.0", int(sys.argv[1])))
while True:
    _, a = s.recvfrom(2048); s.sendto((sys.argv[2] + "\n").encode(), a)
PY
  cat > /usr/local/lib/cyberdo/web.py <<'PY'
# web.py IP PUERTO CARPETA [NOMBRE_SERVIDOR]  →  servidor web simple; NOMBRE_SERVIDOR cambia la cabecera «Server».
import http.server, sys, functools
ip, puerto, carpeta = sys.argv[1], int(sys.argv[2]), sys.argv[3]
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0)); self.rfile.read(n)
        self.send_response(302); self.send_header("Location", "/"); self.end_headers()
if len(sys.argv) > 4:
    H.server_version = sys.argv[4]; H.sys_version = ""
http.server.ThreadingHTTPServer((ip, puerto), functools.partial(H, directory=carpeta)).serve_forever()
PY
}
ssh_servidor(){ # ssh_servidor EQUIPO IP PUERTO  →  un OpenSSH real dentro del equipo (no toca el SSH de tu máquina)
  local d="$RED/ssh-$1-$3"; mkdir -p "$d" /run/sshd
  [ -f "$d/clave" ] || ssh-keygen -q -t ed25519 -N '' -f "$d/clave"
  printf 'Port %s\nListenAddress %s\nHostKey %s/clave\nPidFile %s/sshd.pid\nPasswordAuthentication no\nKbdInteractiveAuthentication no\nUsePAM no\n' "$3" "$2" "$d" "$d" > "$d/sshd_config"
  servicio "$1" /usr/sbin/sshd -D -f "$d/sshd_config"
}
desconectar_cmd(){ # instala «desconectar EQUIPO»: desenchufa el cable del equipo en el switch (como en un switch real)
  cat > /usr/local/bin/desconectar <<'SH'
#!/bin/bash
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
[ $# -eq 1 ] && grep -qx "$1" /run/cyberdo-red/equipos 2>/dev/null || { echo "Uso: desconectar EQUIPO"; exit 1; }
for c in $(ip -o link show | awk -F': ' '{print $2}' | cut -d@ -f1 | grep "^${1:0:9}-"); do ip link set "$c" down; done
echo "Cable de «$1» desconectado del switch."
SH
  chmod 755 /usr/local/bin/desconectar
}
dhcp_servidor(){ # dhcp_servidor EQUIPO PUERTA_DE_ENLACE RETRASO   → dnsmasq solo DHCP (rango .100–.150)
  servicio "$1" dnsmasq -k --port=0 -C /dev/null --interface=eth0 --bind-interfaces \
    --dhcp-range=10.20.0.100,10.20.0.150,255.255.255.0,1h --dhcp-option=3,"$2" --dhcp-option=6,"$2" \
    --dhcp-reply-delay="$3" --dhcp-leasefile="$RED/$1.leases" --log-dhcp
}
smtp_sim(){ # smtp_sim EQUIPO IP NOMBRE USUARIOS(coma) FLAG_RELAY  →  servidor SMTP de práctica (VRFY activo y relay abierto)
  mkdir -p /usr/local/lib/cyberdo
  cat > /usr/local/lib/cyberdo/smtp_sim.py <<'PY'
# Servidor SMTP mínimo de práctica: imita a un Postfix mal configurado (VRFY activo y relay abierto).
import socket, sys, threading
ip, nombre, usuarios, flag = sys.argv[1], sys.argv[2], set(sys.argv[3].split(",")), sys.argv[4]
dominio = nombre.split(".", 1)[1]
def atender(c):
    f = c.makefile("rwb"); w = lambda t: (f.write((t + "\r\n").encode()), f.flush())
    w(f"220 {nombre} ESMTP Postfix (Ubuntu)"); externo = False; rcpt = False
    try:
        for linea in f:
            l = linea.decode(errors="ignore").strip(); cmd = l.upper()
            if cmd.startswith(("HELO", "EHLO")): w(f"250-{nombre}\r\n250-PIPELINING\r\n250-VRFY\r\n250 8BITMIME" if cmd.startswith("EHLO") else f"250 {nombre}")
            elif cmd.startswith("VRFY"):
                u = l[4:].strip().split("@")[0].lower()
                w(f"252 2.0.0 {u}" if u in usuarios else f"550 5.1.1 <{u}>: Recipient address rejected: User unknown")
            elif cmd.startswith("MAIL FROM"): w("250 2.1.0 Ok")
            elif cmd.startswith("RCPT TO"):
                dest = l.split(":", 1)[1].strip(" <>").lower(); rcpt = True
                if not dest.endswith("@" + dominio): externo = True
                w("250 2.1.5 Ok")
            elif cmd == "DATA":
                if not rcpt: w("503 5.5.1 Error: need RCPT command"); continue
                w("354 End data with <CR><LF>.<CR><LF>")
                for d in f:
                    if d.strip() == b".": break
                w(f"250 2.0.0 Ok: queued as {flag}" if externo else "250 2.0.0 Ok: queued as 4F2A91C")
            elif cmd == "QUIT": w("221 2.0.0 Bye"); break
            elif cmd in ("RSET", "NOOP"): w("250 2.0.0 Ok")
            else: w("502 5.5.2 Error: command not recognized")
    except OSError: pass
    c.close()
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind((ip, 25)); s.listen(8)
while True:
    c, _ = s.accept(); threading.Thread(target=atender, args=(c,), daemon=True).start()
PY
  servicio "$1" python3 /usr/local/lib/cyberdo/smtp_sim.py "$2" "$3" "$4" "$5"
}
samba_servidor(){ # samba_servidor EQUIPO IP  →  smbd con su configuración en $RED/samba/smb.conf (las secciones las añade el laboratorio)
  local d="$RED/samba"; mkdir -p "$d"/{private,lock,state,cache,pid,ncalrpc} /run/samba/ncalrpc
  cat > "$d/smb.conf" <<CONF
[global]
  workgroup = FERRETERIA
  server string = Servidor de archivos
  interfaces = $2/24
  bind interfaces only = yes
  map to guest = Bad User
  server signing = disabled
  private dir = $d/private
  lock directory = $d/lock
  state directory = $d/state
  cache directory = $d/cache
  pid directory = $d/pid
  ncalrpc dir = $d/ncalrpc
  log file = $d/log.%m
  passdb backend = tdbsam:$d/private/passdb.tdb
CONF
}
mariadb_servidor(){ # mariadb_servidor EQUIPO IP SQL  →  MariaDB escuchando en IP:3306 con el SQL inicial dado
  local d="$RED/mysql"; rm -rf "$d"; mkdir -p "$d/datos" "$d/run"; chown -R mysql:mysql "$d"
  mariadb-install-db --user=mysql --datadir="$d/datos" --auth-root-authentication-method=normal >/dev/null 2>&1
  printf '%s\n' "$3" > "$d/inicio.sql"; chown mysql:mysql "$d/inicio.sql"
  servicio "$1" mariadbd --user=mysql --datadir="$d/datos" --socket="$d/run/mysqld.sock" --pid-file="$d/run/mysqld.pid" --bind-address="$2" --port=3306 --skip-name-resolve --init-file="$d/inicio.sql"
  local i; for i in $(seq 1 30); do [ -S "$d/run/mysqld.sock" ] && break; sleep 1; done; sleep 1
}
redis_servidor(){ # redis_servidor EQUIPO IP  →  Redis sin contraseña en IP:6379 (modo protegido desactivado)
  local d="$RED/redis"; rm -rf "$d"; mkdir -p "$d"
  servicio "$1" redis-server --bind "$2" --port 6379 --protected-mode no --dir "$d" --save ""
  local i; for i in $(seq 1 15); do redis-cli -h "$2" ping >/dev/null 2>&1 && break; sleep 1; done
}
modbus_ayudantes(){ # instala modbus_plc.py (servidor Modbus/TCP mínimo) y modbus_cliente.py (lee o escribe en bucle)
  mkdir -p /usr/local/lib/cyberdo
  cat > /usr/local/lib/cyberdo/modbus_plc.py <<'PY'
# Servidor Modbus/TCP mínimo de práctica (funciones 3 y 6) que registra cada petición en un archivo.
import socket, struct, sys, threading, time
ip, registro = sys.argv[1], sys.argv[2]
regs = [20, 20, 75, 1, 0, 0, 0, 0, 0, 0]          # 0 cloro_mg_l x10? (dosis), 1 dosis de cloro, 2 nivel del tanque, 3 bomba
cerrojo = threading.Lock()
def anotar(origen, fc):
    with cerrojo, open(registro, "a") as f: f.write(f"{time.time():.1f} {origen} {fc}\n")
def atender(c, origen):
    try:
        while True:
            cab = c.recv(7)
            if len(cab) < 7: break
            tid, pid, largo, unidad = struct.unpack(">HHHB", cab)
            pdu = c.recv(largo - 1); fc = pdu[0]; anotar(origen, fc)
            if fc == 3:
                ini, cant = struct.unpack(">HH", pdu[1:5]); datos = regs[ini:ini + cant]
                resp = bytes([3, 2 * len(datos)]) + b"".join(struct.pack(">H", v) for v in datos)
            elif fc == 6:
                dir_, val = struct.unpack(">HH", pdu[1:5])
                if dir_ < len(regs): regs[dir_] = val
                resp = pdu[:5]
            else: resp = bytes([fc | 0x80, 1])
            c.sendall(struct.pack(">HHHB", tid, 0, len(resp) + 1, unidad) + resp)
    except OSError: pass
    c.close()
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind((ip, 502)); s.listen(8)
while True:
    c, a = s.accept(); threading.Thread(target=atender, args=(c, a[0]), daemon=True).start()
PY
  cat > /usr/local/lib/cyberdo/modbus_cliente.py <<'PY'
# modbus_cliente.py IP leer|escribir REGISTRO [VALOR] PAUSA  →  repite la petición cada PAUSA segundos
import socket, struct, sys, time
ip, modo, reg = sys.argv[1], sys.argv[2], int(sys.argv[3]); val = int(sys.argv[4]) if modo == "escribir" else 0
pausa = float(sys.argv[-1]); tid = 0
while True:
    try:
        s = socket.create_connection((ip, 502), timeout=2)
        tid = (tid + 1) % 65536
        pdu = struct.pack(">BHH", 6, reg, val) if modo == "escribir" else struct.pack(">BHH", 3, reg, 4)
        s.sendall(struct.pack(">HHHB", tid, 0, len(pdu) + 1, 1) + pdu); s.recv(64); s.close()
    except OSError: pass
    time.sleep(pausa)
PY
}

# ---------------------------------------------------------------
# Proyecto final · Auditoría de la Clínica Brisa Caribe: red de 4 equipos con fallos reales de configuración.
requiere_root
instalar_herramientas python3:python3 nc:netcat-openbsd curl:curl nmap:nmap smbd:samba smbclient:smbclient snmpd:snmpd snmpwalk:snmp \
  mariadbd:mariadb-server mariadb:mariadb-client
limpiar_red
instalar_ayudantes
switch sw-clinica; ip addr add 10.40.0.1/24 dev sw-clinica 2>/dev/null
for e in recepcion:10 archivos:20 impresora:30 historias:40; do equipo "${e%%:*}"; conectar "${e%%:*}" sw-clinica "10.40.0.${e##*:}/24"; done
F(){ bandera "$1"; }
# Web de citas con una carpeta de respaldos navegable
mkdir -p "$RED/web/respaldos"
echo "<h1>Clínica Brisa Caribe · Citas en línea</h1>" > "$RED/web/index.html"
printf -- '-- volcado de la base de citas\nINSERT INTO pacientes VALUES (1,"M. Rosario","001-0000004-4");\n-- %s\n' "$(F respaldo_publico)" > "$RED/web/respaldos/citas-2026-12.sql"
servicio recepcion python3 /usr/local/lib/cyberdo/web.py 10.40.0.10 80 "$RED/web" "Apache/2.4.29 (Ubuntu) PHP/7.2.24"
# Servidor de archivos con un recurso de radiología para invitados
RED_ORIG="$RED"; samba_servidor archivos 10.40.0.20
sed -i 's/workgroup = FERRETERIA/workgroup = CLINICA/' "$RED/samba/smb.conf"
mkdir -p "$RED/smb/radiologia"; printf 'Informe de radiografía de tórax, paciente 0042\n%s\n' "$(F smb_radiologia)" > "$RED/smb/radiologia/informe-0042.txt"; chmod -R 755 "$RED/smb"
printf '[radiologia]\n  path = %s/smb/radiologia\n  guest ok = yes\n  read only = yes\n' "$RED" >> "$RED/samba/smb.conf"
servicio archivos smbd -F --no-process-group -s "$RED/samba/smb.conf"
# Impresora de recepción: SNMP public y Telnet
printf 'agentaddress udp:10.40.0.30:161\nrocommunity public default\nsysName impresora-recepcion\nsysDescr HP LaserJet 400 M401dn FW 20150903\nsysContact %s\n' "$(F impresora_snmp)" > "$RED/snmpd.conf"
servicio impresora snmpd -f -Lo -C -c "$RED/snmpd.conf" -p "$RED/snmpd.pid"
servicio impresora python3 /usr/local/lib/cyberdo/conversar.py 23 "HP JetDirect - Password:" NADA nada
# Historias clínicas: MariaDB con cuenta débil
mariadb_servidor historias 10.40.0.40 "
CREATE DATABASE IF NOT EXISTS historias;
CREATE TABLE IF NOT EXISTS historias.consultas (id INT, paciente VARCHAR(60), diagnostico VARCHAR(120));
INSERT INTO historias.consultas VALUES (1,'M. Rosario','Control de presión'),(2,'J. Ventura','$(F historias_clinicas)');
CREATE USER IF NOT EXISTS 'clinica'@'%' IDENTIFIED BY 'clinica';
GRANT SELECT ON historias.* TO 'clinica'@'%';
FLUSH PRIVILEGES;"
sleep 2
cat > "$LAB/mision.txt" <<'TXT'
Proyecto final · Auditoría de la Clínica Brisa Caribe

Tienes autorización escrita de la dirección de la clínica para auditar su red: 10.40.0.0/24.
  1. Descubre los equipos y sus servicios (TCP y UDP).
  2. Enumera cada servicio y demuestra cada hallazgo con una flag (hay 4).
  3. Clasifica los hallazgos por prioridad.
  4. Redacta el informe y el plan de bastionado (plantilla en la lección).
Equipos y comandos:   equipos    ·   en EQUIPO comando
TXT
del_alumno "$CASA/labs"
ok "Proyecto listo en $LAB"
info "Lee: cat ~/labs/proyecto/mision.txt"
