#!/usr/bin/env bash
# CYBERDO RD · Defensa y Detección · Laboratorio 1-1 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="1-1"
SEMILLA="${FLAG_SEED:-cyberdo-defensa-201}"   # el motor de CYBERDO pondrá una semilla distinta por estudiante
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
requiere_root(){
  if [ "$(id -u)" -ne 0 ]; then
    mal "Este laboratorio necesita permisos de administrador."
    info "Vuelve a ejecutarlo terminando el comando en: | sudo bash"
    exit 1
  fi
}
del_alumno(){ chown -R "$ALUMNO:$GRUPO" "$@"; }
instalar_herramientas(){ # instalar_herramientas comando:paquete ...
  local faltan=() p
  for p in "$@"; do command -v "${p%%:*}" >/dev/null 2>&1 || faltan+=("${p##*:}"); done
  [ ${#faltan[@]} -eq 0 ] && return 0
  info "Instalando ${faltan[*]} (puede tardar un minuto)…"
  DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null 2>&1
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${faltan[@]}" >/dev/null 2>&1 \
    || { mal "No se pudieron instalar: ${faltan[*]}. Revisa tu conexión y vuelve a ejecutar el setup."; exit 1; }
}

# ---------------------------------------------------------------
# El SIEM del laboratorio: Grafana Loki (guarda y busca registros) + Grafana (la pantalla).
# Se instala desde el repositorio oficial de Grafana (apt.grafana.com) y corre como el usuario «siem»,
# sin privilegios. Grafana:  http://localhost:3000  (en español y sin contraseña: entras directo)
# Loki: http://localhost:3100   ·   desde la terminal: logcli query '{job="auth"}'
SIEM_DIR=/var/lib/cyberdo-siem
SOC_LIB=/usr/local/lib/cyberdo/soc
export LOKI_ADDR=http://localhost:3100

instalar_siem(){
  instalar_herramientas curl:curl gpg:gpg python3:python3 jq:jq
  if ! command -v loki >/dev/null || ! command -v logcli >/dev/null || [ ! -x /usr/share/grafana/bin/grafana ]; then
    info "Instalando el SIEM del laboratorio (Grafana Loki + Grafana). La primera vez tarda 1–2 minutos…"
    mkdir -p /etc/apt/keyrings
    curl -fsSL https://apt.grafana.com/gpg.key | gpg --dearmor --yes -o /etc/apt/keyrings/grafana.gpg \
      || { mal "No pude descargar la llave del repositorio de Grafana. Revisa la conexión."; exit 1; }
    echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" > /etc/apt/sources.list.d/grafana.list
    DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null 2>&1
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq loki logcli grafana >/dev/null 2>&1 \
      || { mal "No se pudo instalar Loki/Grafana. Vuelve a ejecutar el setup."; exit 1; }
  fi
  id siem >/dev/null 2>&1 || useradd --system --home-dir "$SIEM_DIR" --shell /usr/sbin/nologin siem
  [ -x /usr/local/bin/siem ] && /usr/local/bin/siem parar >/dev/null 2>&1
  rm -rf "$SIEM_DIR"; mkdir -p "$SIEM_DIR"/{loki,grafana/data,grafana/logs,grafana/plugins,prov/datasources,prov/dashboards,prov/plugins,prov/alerting,tableros} "$SOC_LIB"
  cat > "$SIEM_DIR/loki.yml" <<YML
auth_enabled: false
server: { http_listen_port: 3100, grpc_listen_port: 9096, log_level: warn }
common:
  instance_addr: 127.0.0.1
  path_prefix: $SIEM_DIR/loki
  storage: { filesystem: { chunks_directory: $SIEM_DIR/loki/chunks, rules_directory: $SIEM_DIR/loki/rules } }
  replication_factor: 1
  ring: { kvstore: { store: inmemory } }
schema_config:
  configs: [ { from: 2020-10-24, store: tsdb, object_store: filesystem, schema: v13, index: { prefix: index_, period: 24h } } ]
limits_config: { reject_old_samples: false, max_query_lookback: 0s, max_entries_limit_per_query: 20000 }
query_range: { results_cache: { cache: { embedded_cache: { enabled: true, max_size_mb: 50 } } } }
analytics: { reporting_enabled: false }
YML
  # Solo el plugin de Loki: los demás (Azure, MySQL, Elastic…) arrancan procesos y gastan ~400 MB.
  local apagar
  apagar=$(find /usr/share/grafana -name plugin.json -exec python3 -c 'import json,sys;d=json.load(open(sys.argv[1]));print(d["id"]) if d.get("backend") and d.get("executable") else None' {} \; 2>/dev/null | grep -vx loki | sort -u | paste -sd, -)
  cat > "$SIEM_DIR/grafana.ini" <<INI
[paths]
data = $SIEM_DIR/grafana/data
logs = $SIEM_DIR/grafana/logs
plugins = $SIEM_DIR/grafana/plugins
provisioning = $SIEM_DIR/prov
[server]
http_port = 3000
[auth.anonymous]
enabled = true
org_role = Editor
[auth]
disable_login_form = true
[security]
admin_password = $(huella grafana-admin)
[analytics]
reporting_enabled = false
check_for_updates = false
check_for_plugin_updates = false
[news]
news_feed_enabled = false
[plugins]
disable_plugins = $apagar
[date_formats]
default_timezone = America/Santo_Domingo
[users]
default_theme = dark
default_language = es-ES
[log]
level = warn
INI
  cat > "$SIEM_DIR/prov/datasources/loki.yml" <<YML
apiVersion: 1
datasources:
  - { name: Loki, uid: loki, type: loki, url: http://localhost:3100, access: proxy, isDefault: true, jsonData: { maxLines: 5000 } }
YML
  cat > "$SIEM_DIR/prov/dashboards/tableros.yml" <<YML
apiVersion: 1
providers:
  - { name: soc-caribe, folder: SOC Caribe, type: file, options: { path: $SIEM_DIR/tableros } }
YML
  cat > /usr/local/bin/siem <<'SIEM'
#!/usr/bin/env bash
# siem arrancar | parar | reiniciar | estado   ·   el SIEM del laboratorio (Loki + Grafana)
D=/var/lib/cyberdo-siem
listo(){ for _ in $(seq 1 90); do curl -sf http://localhost:3100/ready >/dev/null && curl -sf http://localhost:3000/api/health >/dev/null && return 0; sleep 1; done; return 1; }
parar(){ pkill -u siem -x loki 2>/dev/null; pkill -u siem -f 'grafana server' 2>/dev/null; sleep 1; pkill -9 -u siem 2>/dev/null; true; }
arrancar(){
  curl -sf http://localhost:3100/ready >/dev/null && curl -sf http://localhost:3000/api/health >/dev/null && { echo "✔ El SIEM ya está funcionando"; return 0; }
  parar
  # Totalmente desligados de la terminal (si heredan su salida, un «setup | tail» nunca termina).
  setsid runuser -u siem -- loki -config.file="$D/loki.yml" </dev/null >"$D/loki.log" 2>&1 &
  ( cd /usr/share/grafana && exec setsid runuser -u siem -- /usr/share/grafana/bin/grafana server --homepath /usr/share/grafana --config "$D/grafana.ini" ) </dev/null >"$D/grafana.log" 2>&1 &
  if listo; then echo "✔ SIEM funcionando · Grafana: http://localhost:3000 · Loki: http://localhost:3100"
  else echo "✘ El SIEM no arrancó. Últimas líneas:"; tail -n 5 "$D/loki.log" "$D/grafana.log"; return 1; fi
}
case "${1:-estado}" in
  arrancar) arrancar ;;
  parar) parar; echo "SIEM detenido" ;;
  reiniciar) parar; arrancar ;;
  estado) curl -sf http://localhost:3100/ready >/dev/null && echo "✔ Loki responde (puerto 3100)" || echo "✘ Loki no responde"
          curl -sf http://localhost:3000/api/health >/dev/null && echo "✔ Grafana responde (puerto 3000)" || echo "✘ Grafana no responde" ;;
  *) echo "Uso: siem arrancar | parar | reiniciar | estado"; exit 2 ;;
esac
SIEM
  chmod 755 /usr/local/bin/siem
  instalar_soc_py
  chown -R siem:siem "$SIEM_DIR"
  /usr/local/bin/siem arrancar >/dev/null 2>&1 || { mal "El SIEM no arrancó:"; tail -n 8 "$SIEM_DIR"/loki.log "$SIEM_DIR"/grafana.log; exit 1; }
  grep -q LOKI_ADDR /etc/profile.d/cyberdo-siem.sh 2>/dev/null || echo 'export LOKI_ADDR=http://localhost:3100' > /etc/profile.d/cyberdo-siem.sh
}

# ---------------------------------------------------------------
# soc.py: genera los registros de cada caso (con horas reales, relativas a «ahora»), los deja como
# archivos de evidencia en ~/labs/<lección>/evidencias/ y los envía a Loki con su hora original.
# El ataque es SIMULADO: el laboratorio escribe lo que habría dejado; tú solo lo investigas y lo detectas.
instalar_soc_py(){
  cat > "$SOC_LIB/soc.py" <<'PY'
# soc.py · utilidades del SOC Caribe (CYBERDO RD · defensa-201). Sin dependencias externas.
import json, os, time, urllib.request, datetime as dt

LOKI = os.environ.get("LOKI_ADDR", "http://localhost:3100")
ZONA = dt.timezone(dt.timedelta(hours=-4), "AST")   # República Dominicana: UTC-4 todo el año

class Caso:
    """Un caso: una lista de eventos (segundo relativo, etiquetas, línea). inicio = hace `atras` segundos."""
    def __init__(self, atras=3 * 3600):
        self.t0 = time.time() - atras
        self.eventos = []          # (epoch, etiquetas(dict), línea, archivo)
    def hora(self, seg): return dt.datetime.fromtimestamp(self.t0 + seg, ZONA)
    def add(self, seg, etiquetas, linea, archivo=None):
        self.eventos.append((self.t0 + seg, dict(etiquetas), linea, archivo)); return linea
    # Formatos reales
    def syslog(self, seg, host, prog, pid, msg, archivo=None, **et):
        """Línea de syslog. job="auth" (por defecto) va a auth.log; cualquier otro job, a syslog."""
        h = self.hora(seg)
        linea = f"{h:%b} {h.day:2d} {h:%H:%M:%S} {host} {prog}{f'[{pid}]' if pid else ''}: {msg}"
        et = {"job": "auth", "host": host, **et}
        return self.add(seg, et, linea, archivo or f"{host}/{'auth.log' if et['job'] == 'auth' else 'syslog'}")
    def nginx(self, seg, host, ip, metodo, ruta, estado, bytes_=512, agente="Mozilla/5.0", ref="-", **et):
        h = self.hora(seg)
        linea = f'{ip} - - [{h:%d/%b/%Y:%H:%M:%S %z}] "{metodo} {ruta} HTTP/1.1" {estado} {bytes_} "{ref}" "{agente}"'
        return self.add(seg, {"job": "nginx", "host": host, **et}, linea, f"{host}/access.log")
    def json_evento(self, seg, etiquetas, datos, archivo):
        datos = {"@timestamp": self.hora(seg).isoformat(timespec="milliseconds"), **datos}
        return self.add(seg, etiquetas, json.dumps(datos, ensure_ascii=False), archivo)
    def escribir(self, carpeta):
        """Deja cada archivo de evidencia ordenado por hora."""
        por = {}
        for ts, et, linea, arch in sorted(self.eventos, key=lambda e: e[0]):
            if arch: por.setdefault(arch, []).append(linea)
        for arch, lineas in por.items():
            ruta = os.path.join(carpeta, arch); os.makedirs(os.path.dirname(ruta), exist_ok=True)
            with open(ruta, "w") as f: f.write("\n".join(lineas) + "\n")
    def enviar(self):
        """Empuja todo a Loki (API /loki/api/v1/push), agrupado por etiquetas."""
        flujos = {}
        for ts, et, linea, _ in sorted(self.eventos, key=lambda e: e[0]):
            clave = tuple(sorted(et.items()))
            flujos.setdefault(clave, []).append([str(int(ts * 1e9)), linea])
        cuerpo = {"streams": [{"stream": dict(k), "values": v} for k, v in flujos.items()]}
        r = urllib.request.Request(LOKI + "/loki/api/v1/push", json.dumps(cuerpo).encode(), {"Content-Type": "application/json"})
        with urllib.request.urlopen(r, timeout=20) as resp: assert resp.status in (200, 204)
        return sum(len(v) for v in flujos.values())
    def rango(self, margen=600):
        ts = [e[0] for e in self.eventos]; return min(ts) - margen, max(ts) + margen

def consultar(q, desde, hasta, limite=10000):
    """Consulta LogQL sobre un rango. Devuelve ('streams', [líneas]) o ('matrix'/'vector', resultado)."""
    import urllib.parse
    url = LOKI + "/loki/api/v1/query_range?" + urllib.parse.urlencode(
        {"query": q, "start": int(desde * 1e9), "end": int(hasta * 1e9), "limit": limite, "direction": "forward", "step": "60s"})
    with urllib.request.urlopen(url, timeout=30) as r: d = json.load(r)["data"]
    if d["resultType"] == "streams":
        return "streams", [v[1] for s in d["result"] for v in s["values"]]
    return d["resultType"], d["result"]
PY
  chmod 644 "$SOC_LIB/soc.py"
}

# caso ID <<'PY' … PY  →  corre el generador del caso (Python, con `from soc import *`), deja las evidencias
# en ~/labs/<id>/evidencias/, las envía a Loki y guarda el rango de tiempo (para el comprobador).
caso(){
  mkdir -p "$LAB/evidencias"
  { echo "import sys, json; sys.path.insert(0, '$SOC_LIB'); from soc import *"
    echo "SEMILLA, LECCION = '$SEMILLA', '$LECCION'"
    cat
    echo "c.escribir('$LAB/evidencias'); n = c.enviar(); d, h = c.rango()"
    echo "json.dump({'desde': d, 'hasta': h, **(globals().get('ESPERADO') or {})}, open('$SIEM_DIR/rango-$LECCION.json', 'w'))"
    echo "print(n)"
  } > "$SIEM_DIR/caso-$LECCION.py"
  local n; n="$(python3 "$SIEM_DIR/caso-$LECCION.py")" || { mal "No pude cargar los registros del caso en el SIEM"; exit 1; }
  chmod 644 "$SIEM_DIR/rango-$LECCION.json"; rm -f "$SIEM_DIR/caso-$LECCION.py"
  ok "$n eventos cargados en el SIEM"
}

# comprobador_regla ID FLAG ARCHIVO <<'PY' … PY  →  /usr/local/bin/comprobar-ID: lee la consulta del alumno
# (~/labs/<id>/ARCHIVO), la ejecuta en Loki sobre el rango del caso y corre las pruebas del bloque PY.
# Dentro del bloque: tipo, res = correr(q) · lineas_de(res) · ok()/mal() · ATAQUE / NORMAL (listas que define el bloque).
comprobador_regla(){
  local destino="/usr/local/bin/comprobar-$1"
  { echo '#!/usr/bin/env python3'
    echo "# comprobar-$1 · ejecuta tu consulta en el SIEM y revisa si atrapa el ataque sin falsos positivos."
    echo "import sys, json, os, re; sys.path.insert(0, '$SOC_LIB'); from soc import *"
    echo "FLAG = '$2'; ARCHIVO = os.path.expanduser('$LAB/$3'); LECCION = '$1'"
    cat <<'PY'
fallos = 0
def ok(t): print("\033[1;32m✔\033[0m", t)
def mal(t):
    global fallos; fallos += 1; print("\033[1;31m✘\033[0m", t)
try:
    q = "\n".join(l for l in open(ARCHIVO).read().splitlines() if not l.strip().startswith("#")).strip()
except FileNotFoundError:
    print(f"✘ No encuentro {ARCHIVO}. Escribe ahí tu consulta y vuelve a ejecutar."); sys.exit(1)
if not q: print(f"✘ {ARCHIVO} está vacío: escribe tu consulta (las líneas con # no cuentan)."); sys.exit(1)
R = json.load(open(f"/var/lib/cyberdo-siem/rango-{LECCION}.json"))
def correr(consulta=None):
    try: return consultar(consulta or q, R["desde"], R["hasta"])
    except urllib.error.HTTPError as e:
        print("✘ Loki rechazó la consulta:", e.read().decode(errors="ignore")[:300]); sys.exit(1)
    except OSError as e:
        print("✘ El SIEM no responde. Prueba: siem arrancar"); sys.exit(1)
import urllib.error
print("Tu consulta:", q, "\n")
def final():
    print()
    if fallos == 0: print("\033[1;32m¡Eso es! Tu regla atrapa el ataque y no molesta con falsos positivos.\033[0m\nFlag de detección:", FLAG)
    else: print(f"Todavía hay {fallos} prueba(s) sin pasar. Ajusta la consulta y vuelve a ejecutar comprobar-{LECCION}."); sys.exit(1)
PY
    cat
    echo 'final()'
  } > "$destino"
  chmod 755 "$destino"
}

# ---------------------------------------------------------------
# Laboratorio 1.1 · La cola del turno
# Seis alertas esperan en la cola del SOC Caribe. Como analista de nivel 1 decides cada una:
# falso positivo (FP), real pero sin daño (VP) o real con daño, que se escala al nivel 2 (ESCALAR).
# Además mides el MTTD del incidente: cuánto tardó en saltar la primera alerta.
requiere_root
instalar_siem
IP_ATACANTE="203.0.113.$(numero ip 20 240)"
IP_ESCANER="198.51.100.$(numero escaner 20 240)"
MTTD="$(numero mttd 6 18)"
CUENTAS=(soporte2 sysbackup ayuda-ti mant01 auditor)
CUENTA="${CUENTAS[$(numero cuenta 0 4)]}"
FLAG_TRIAJE="$(bandera cola_del_turno)"
mkdir -p "$LAB"
caso <<PY
import random
r = random.Random(SEMILLA + LECCION)
c = Caso(atras=2 * 3600)
puerto = lambda: r.randint(40000, 65000)
HOTEL, AYTO, CIBAO = "hotel-bahia", "ayto-jarabacoa", "dist-cibao"
def alerta(seg, aid, sev, cli, host, regla, detalle):
    c.add(seg, {"job": "alertas", "host": "soc-caribe", "cliente": cli},
          f"{aid} | severidad={sev} | cliente={cli} | host={host} | regla={regla} | {detalle}", "soc-caribe/alertas.log")
def ticket(seg, texto):
    c.add(seg, {"job": "soc", "host": "soc-caribe", "cliente": "soc-caribe"}, f"[cambios] {texto}", "soc-caribe/cambios.log")
# --- Ruido normal: cron en todos los equipos y visitas a la web del hotel
for cli, h in [(HOTEL, "hotel-web01"), (AYTO, "ayto-fs01"), (CIBAO, "cibao-erp01")]:
    for seg in range(0, 7000, 600):
        p = r.randint(2000, 9000)
        c.syslog(seg + r.randint(0, 59), h, "CRON", p, "pam_unix(cron:session): session opened for user root(uid=0) by root(uid=0)", cliente=cli)
for k in range(80):
    c.nginx(r.randint(0, 7000), "hotel-web01", f"190.167.{r.randint(1,254)}.{r.randint(1,254)}", "GET",
            r.choice(["/", "/habitaciones", "/reservar", "/img/playa.jpg", "/contacto"]), 200, r.randint(800, 9000), cliente=HOTEL)
# La cuenta ventas entra a diario desde la oficina (lo normal)
for seg in (400, 2600, 6100):
    c.syslog(seg, "cibao-erp01", "sshd", r.randint(2000, 9000), f"Accepted password for ventas from 10.40.0.21 port {puerto()} ssh2", cliente=CIBAO)

# A-1101 · La recepcionista se equivoca cinco veces y entra (FP)
for k in range(5):
    c.syslog(1100 + k * 8, "hotel-web01", "sshd", 2500, f"Failed password for recepcion from 10.20.0.31 port {puerto()} ssh2", cliente=HOTEL)
c.syslog(1160, "hotel-web01", "sshd", 2500, f"Accepted password for recepcion from 10.20.0.31 port {puerto()} ssh2", cliente=HOTEL)
alerta(1170, "A-1101", "media", HOTEL, "hotel-web01", "Fuerza bruta SSH (5 o más fallos en 5 min)", "origen=10.20.0.31 usuario=recepcion")

# A-1102 · Un escáner de Internet prueba rutas típicas: todo 404 (VP sin daño)
rutas = ["/wp-login.php", "/.env", "/admin", "/phpmyadmin/", "/.git/config", "/backup.zip", "/config.php", "/server-status",
         "/wp-admin/", "/xmlrpc.php", "/administrator/", "/db.sql", "/.aws/credentials", "/cgi-bin/test.cgi"]
for k in range(42):
    c.nginx(1380 + k, "hotel-web01", "$IP_ESCANER", "GET", rutas[k % len(rutas)], 404, 153, "Mozilla/5.0 (compatible; scanner/2.1)", cliente=HOTEL)
alerta(1450, "A-1102", "baja", HOTEL, "hotel-web01", "Escaneo web (más de 30 errores 404 desde una IP)", "origen=$IP_ESCANER")

# A-1103 · Cambiaron la contraseña de backup y nadie actualizó el script: falla cada 60 s exactos (FP)
ticket(1500, "CAM-2229 · ayto-fs01: cambio de contraseña de la cuenta backup (técnico: jperalta). Estado: hecho.")
for k in range(20):
    c.syslog(1700 + k * 60, "ayto-fs01", "sshd", 3100 + k, f"Failed password for backup from 10.30.0.12 port {puerto()} ssh2", cliente=AYTO)
alerta(2300, "A-1103", "media", AYTO, "ayto-fs01", "Fuerza bruta SSH (5 o más fallos en 5 min)", "origen=10.30.0.12 usuario=backup")

# A-1104 · ventas entra desde fuera, sin un solo fallo (contraseña robada): el incidente (ESCALAR)
T = 3300
pid = 4400
c.syslog(T, "cibao-erp01", "sshd", pid, f"Accepted password for ventas from $IP_ATACANTE port {puerto()} ssh2", cliente=CIBAO)
c.syslog(T, "cibao-erp01", "sshd", pid, "pam_unix(sshd:session): session opened for user ventas(uid=1002) by ventas(uid=0)", cliente=CIBAO)
c.syslog(T + 95, "cibao-erp01", "sudo", None, "   ventas : TTY=pts/0 ; PWD=/home/ventas ; USER=root ; COMMAND=/usr/bin/cat /etc/passwd", cliente=CIBAO)
alerta(T + $MTTD * 60, "A-1104", "alta", CIBAO, "cibao-erp01", "Inicio de sesión SSH desde IP externa", "origen=$IP_ATACANTE usuario=ventas")

# A-1105 · El administrador crea al practicante, con su ticket aprobado (FP)
ticket(3900, "CAM-2231 · ayto-fs01: crear usuario practicante para el área de catastro (aprobado: alcaldía). Estado: en curso.")
c.syslog(4480, "ayto-fs01", "sshd", 5100, f"Accepted publickey for admin from 10.30.0.5 port {puerto()} ssh2: ED25519 SHA256:q3Vx0bH1cK9mRw2Lr7aY5nE8tJ4uZ6pW1sD0fG2hI3k", cliente=AYTO)
c.syslog(4500, "ayto-fs01", "sudo", None, "    admin : TTY=pts/0 ; PWD=/home/admin ; USER=root ; COMMAND=/usr/sbin/useradd -m -s /bin/bash practicante", cliente=AYTO)
c.syslog(4500, "ayto-fs01", "useradd", 5130, "new user: name=practicante, UID=1007, GID=1007, home=/home/practicante, shell=/bin/bash, from=/dev/pts/0", cliente=AYTO)
alerta(4560, "A-1105", "media", AYTO, "ayto-fs01", "Cuenta de usuario creada", "usuario=practicante creada_por=admin")
ticket(4620, "CAM-2231 · ayto-fs01: usuario practicante creado. Estado: hecho.")

# A-1106 · El mismo intruso se deja una puerta trasera: crea una cuenta (ESCALAR)
c.syslog(4800, "cibao-erp01", "sudo", None, "   ventas : TTY=pts/0 ; PWD=/home/ventas ; USER=root ; COMMAND=/usr/sbin/useradd -m -s /bin/bash $CUENTA", cliente=CIBAO)
c.syslog(4800, "cibao-erp01", "useradd", 4470, "new user: name=$CUENTA, UID=1005, GID=1005, home=/home/$CUENTA, shell=/bin/bash, from=/dev/pts/0", cliente=CIBAO)
alerta(4860, "A-1106", "media", CIBAO, "cibao-erp01", "Cuenta de usuario creada", "usuario=$CUENTA creada_por=ventas")
PY
# --- El comprobador del triaje (no es una regla LogQL: lee tus veredictos)
cat > /usr/local/bin/comprobar-1-1 <<PY
#!/usr/bin/env python3
# comprobar-1-1 · revisa tus veredictos de la cola del turno.
import os, re, sys, hashlib
ARCHIVO = os.path.expanduser("$LAB/triaje.txt")
CLAVE = "$(printf '%s' "FP VP FP ESCALAR FP ESCALAR" | sha256sum | cut -c1-16)"
try: texto = open(ARCHIVO).read()
except FileNotFoundError: print("✘ No encuentro", ARCHIVO); sys.exit(1)
ver = {}
for l in texto.splitlines():
    l = l.split("#")[0].strip()
    m = re.match(r"(A-110[1-6])\s+(\S+)", l, re.I)
    if m: ver[m.group(1).upper()] = m.group(2).upper()
ids = [f"A-110{i}" for i in range(1, 7)]
falta = [i for i in ids if ver.get(i) not in ("FP", "VP", "ESCALAR")]
if falta:
    print("✘ Falta un veredicto válido (FP, VP o ESCALAR) para:", ", ".join(falta)); sys.exit(1)
dado = " ".join(ver[i] for i in ids)
if hashlib.sha256(dado.encode()).hexdigest()[:16] == CLAVE:
    print("\033[1;32m✔ Cola despejada: los 6 veredictos son correctos.\033[0m")
    print("Flag del triaje:", "$FLAG_TRIAJE")
else:
    print("✘ Hay al menos un veredicto que no cuadra con la evidencia.")
    print("  Para cada alerta: ¿la regla vio un ataque de verdad? ¿hubo daño o acceso? ¿hay un ticket que lo explique?")
    sys.exit(1)
PY
chmod 755 /usr/local/bin/comprobar-1-1
cat > "$LAB/triaje.txt" <<'TXT'
# Cola del turno · escribe al lado de cada alerta tu veredicto: FP, VP o ESCALAR
#   FP       falso positivo: no hay ataque (la regla saltó por algo normal). Se cierra.
#   VP       ataque real, pero sin daño ni acceso. Se documenta y se cierra.
#   ESCALAR  ataque real con acceso o daño: pasa al nivel 2.
A-1101 ?
A-1102 ?
A-1103 ?
A-1104 ?
A-1105 ?
A-1106 ?
TXT
cat > "$LAB/mision.txt" <<TXT
Laboratorio 1.1 · La cola del turno                       SOC Caribe · lunes, turno de mañana

Eres analista de nivel 1. Seis alertas esperan en la cola. Para cada una, ve al registro
original y decide: FP, VP o ESCALAR (mira ~/labs/1-1/triaje.txt).

1. La cola:            {job="alertas"}                      (Grafana → Explorar → Code → «Últimas 3 horas»)
   o en la terminal:   logcli query --quiet --since=3h '{job="alertas"}'
2. Para cada alerta, mira el equipo y el usuario o la IP que nombra:
      {host="cibao-erp01"} |= "ventas"
      {job="nginx", host="hotel-web01"} |= "LA_IP"
3. No olvides el registro de cambios del propio SOC (los tickets):   {job="soc"}
   Un cambio aprobado explica muchas alertas.
4. Escribe tus veredictos en ~/labs/1-1/triaje.txt y ejecuta:   comprobar-1-1

MÉTRICA
5. Del incidente que escalas: ¿cuántos minutos pasaron desde que el atacante ENTRÓ
   hasta que saltó la PRIMERA alerta? Eso es el tiempo de detección (el MTTD sale de promediarlo).
TXT
del_alumno "$CASA/labs"
ok "Laboratorio 1.1 listo · Grafana: http://localhost:3000"
info "Empieza con: cat ~/labs/1-1/mision.txt"
