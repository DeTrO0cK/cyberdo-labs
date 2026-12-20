#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Seguridad Web · Laboratorio proyecto (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="proyecto"
SEMILLA="${FLAG_SEED:-cyberdo-web-101}"   # el motor de CYBERDO pondrá una semilla distinta por estudiante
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
# La tienda de práctica «Colmado La Esquina Online».
# Es una aplicación web pequeña (Python + Flask + SQLite) hecha por CYBERDO RD para este curso.
# Cada laboratorio deja su código en ~/labs/<lección>/tienda/app.py, con el fallo de esa lección
# activado A PROPÓSITO. Tú lo puedes leer, encontrar el fallo y corregirlo.
# La tienda corre como el usuario «colmado» (sin privilegios) y escucha en el puerto 8080.
TIENDA_LIB=/usr/local/lib/cyberdo/colmado
TIENDA_DATOS=/var/lib/colmado
PUERTO=8080

instalar_tienda(){
  instalar_herramientas python3:python3 flask:python3-flask sqlite3:sqlite3 curl:curl jq:jq
  python3 -c 'import flask' 2>/dev/null || instalar_herramientas __flask:python3-flask
  id colmado >/dev/null 2>&1 || useradd --system --home-dir "$TIENDA_DATOS" --shell /usr/sbin/nologin colmado
  tienda_parar
  rm -rf "$TIENDA_DATOS"; mkdir -p "$TIENDA_LIB" "$TIENDA_DATOS"
  chown colmado:colmado "$TIENDA_DATOS"; chmod 750 "$TIENDA_DATOS"
  cat > "$TIENDA_LIB/base.py" <<'PY'
# base.py · lo común de la tienda «Colmado La Esquina Online» (CYBERDO RD · web-101).
# El código de cada laboratorio (app.py) importa esto. Aquí no hay fallos a propósito:
# los fallos están en el app.py de cada lección.
import hashlib, html, json, os, sqlite3
from flask import Flask, request, redirect, make_response, session, abort, g

DATOS = "/var/lib/colmado"
BD = os.path.join(DATOS, "tienda.db")

def flag(nombre):
    """Lee una flag del laboratorio (las pone el setup)."""
    with open(os.path.join(DATOS, "flags.json")) as f:
        return json.load(f)[nombre]

def crear_app():
    app = Flask(__name__)
    with open(os.path.join(DATOS, "clave_secreta")) as f:
        app.secret_key = f.read().strip()
    @app.route("/favicon.ico")
    def _icono():
        svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><rect width='64' height='64' rx='14' fill='#0b3d91'/><text x='32' y='45' font-size='36' text-anchor='middle'>🛒</text></svg>"
        return svg, 200, {"Content-Type": "image/svg+xml"}
    @app.teardown_appcontext
    def _cerrar(_):
        con = g.pop("con", None)
        if con: con.close()
    return app

def bd():
    if "con" not in g:
        g.con = sqlite3.connect(BD); g.con.row_factory = sqlite3.Row
    return g.con

def esc(texto):
    """Escapa texto para meterlo en HTML sin que el navegador lo ejecute."""
    return html.escape(str(texto))

def hash_clave(clave, sal):
    return hashlib.pbkdf2_hmac("sha256", clave.encode(), sal.encode(), 120_000).hex()

ESTILO = """
*{box-sizing:border-box}
body{font-family:"Segoe UI",system-ui,-apple-system,Roboto,Arial,sans-serif;margin:0;background:#f4f1ea;color:#1d2433;font-size:16px;line-height:1.5}
.cinta{background:#c8102e;color:#fff;text-align:center;font-size:13px;padding:5px;letter-spacing:.3px}
header{background:linear-gradient(90deg,#0b3d91,#1552b8);color:#fff;padding:14px 32px;display:flex;gap:26px;align-items:center;box-shadow:0 2px 6px #0003}
header b{font-size:21px;letter-spacing:.2px;margin-right:12px} header a{color:#ffe08a;text-decoration:none;font-weight:600}
header a:hover{text-decoration:underline}
main{max-width:980px;margin:28px auto;padding:0 24px}
h1{font-size:28px;margin:0 0 12px;color:#0b3d91} h2{color:#0b3d91;font-size:21px}
a{color:#0b5bd3}
.card{background:#fff;border-radius:12px;padding:16px 22px;margin:12px 0;box-shadow:0 1px 3px #0002,0 4px 14px #0b3d9110;border:1px solid #e9e3d6}
.precio{color:#c8102e;font-weight:700;float:right}
.aviso{background:#fff4d6;border-left:5px solid #e0a100;padding:12px 16px;border-radius:6px;margin:12px 0}
.ok{background:#e3f6ec;border-left:5px solid #1f9d55;padding:12px 16px;border-radius:6px;margin:12px 0}
form.card label{display:block;font-weight:600;font-size:14px;margin-top:8px;color:#3a4357}
input,textarea,select{font:inherit;padding:8px 10px;margin:4px 0;border:1px solid #c9c2b2;border-radius:8px;background:#fff;min-width:260px}
input:focus,textarea:focus{outline:3px solid #2f6bff55;border-color:#2f6bff}
button{font:inherit;font-weight:600;padding:8px 18px;background:#c8102e;color:#fff;border:0;border-radius:8px;cursor:pointer;margin-top:6px}
table{border-collapse:collapse;width:100%;background:#fff;border-radius:10px;overflow:hidden}
th,td{padding:8px 12px;border-bottom:1px solid #eee5d3;text-align:left} th{background:#0b3d91;color:#fff}
code{background:#efe9dc;padding:1px 6px;border-radius:4px}
footer{text-align:center;color:#778;font-size:13px;margin:40px 0}
"""

def pagina(titulo, cuerpo, usuario=None):
    quien = f"Hola, {esc(usuario)} · <a href='/salir'>Salir</a>" if usuario else "<a href='/entrar'>Entrar</a>"
    return f"""<!doctype html><html lang="es"><head><meta charset="utf-8"><title>{esc(titulo)} · Colmado La Esquina</title>
<style>{ESTILO}</style></head><body>
<div class="cinta">🛵 Envío gratis en Villa Mella en pedidos desde RD$ 500</div>
<header><b>🛒 Colmado La Esquina Online</b><a href="/">Inicio</a><a href="/buscar">Buscar</a><span style="margin-left:auto">{quien}</span></header>
<main><h1>{esc(titulo)}</h1>{cuerpo}</main>
<footer>Villa Mella, Santo Domingo Norte · Tienda ficticia de práctica de CYBERDO RD</footer></body></html>"""

def sembrar():
    """Crea la base de datos con productos, clientes y pedidos de ejemplo (todos ficticios)."""
    con = sqlite3.connect(BD)
    con.executescript("""
    DROP TABLE IF EXISTS productos; DROP TABLE IF EXISTS usuarios; DROP TABLE IF EXISTS pedidos; DROP TABLE IF EXISTS resenas;
    CREATE TABLE productos(id INTEGER PRIMARY KEY, nombre TEXT, precio REAL, categoria TEXT, descripcion TEXT, oculto INTEGER DEFAULT 0);
    CREATE TABLE usuarios(id INTEGER PRIMARY KEY, usuario TEXT UNIQUE, nombre TEXT, sal TEXT, clave TEXT, rol TEXT, correo TEXT);
    CREATE TABLE pedidos(id INTEGER PRIMARY KEY, usuario_id INTEGER, detalle TEXT, total REAL, direccion TEXT);
    CREATE TABLE resenas(id INTEGER PRIMARY KEY, producto_id INTEGER, autor TEXT, texto TEXT);
    """)
    productos = [
        ("Arroz selecto 10 lb", 395, "Granos", "Arroz de grano largo, cosecha del Cibao."),
        ("Habichuelas rojas 1 lb", 85, "Granos", "Para la bandera de todos los días."),
        ("Salami Induveca 1 lb", 210, "Embutidos", "El de siempre, para el desayuno."),
        ("Queso de freír 1 lb", 230, "Lácteos", "Queso blanco para freír."),
        ("Café Santo Domingo 1 lb", 340, "Desayuno", "Molido, tostado oscuro."),
        ("Plátanos verdes (3)", 60, "Víveres", "De Barahona."),
        ("Malta Morena 12 oz", 55, "Bebidas", "Bien fría."),
        ("Aceite de soya 32 oz", 260, "Despensa", "Para freír y cocinar."),
    ]
    con.executemany("INSERT INTO productos(nombre,precio,categoria,descripcion) VALUES(?,?,?,?)", productos)
    con.commit(); con.close()
PY
  cat > /usr/local/bin/tienda <<'SH'
#!/bin/bash
# tienda arrancar|reiniciar|parar|estado|registro  →  maneja la tienda de práctica del laboratorio actual.
# Después de cambiar el código (app.py), usa «tienda reiniciar» para que la tienda use tu versión.
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
D=/var/lib/colmado; L=/var/log/colmado.log
APP="$(cat "$D/app_actual" 2>/dev/null)"
parar(){ [ -f /run/colmado.pid ] && kill "$(cat /run/colmado.pid)" 2>/dev/null; pkill -u colmado -f "python3 .*app.py" 2>/dev/null; sleep 0.5; rm -f /run/colmado.pid; }
arrancar(){
  [ -f "$APP" ] || { echo "✘ No hay ninguna tienda preparada. Ejecuta primero el setup del laboratorio."; exit 1; }
  # Se copia tu carpeta «tienda» a /run/colmado-app y se arranca desde ahí como el usuario «colmado»
  # (sin privilegios). Por eso, tras editar app.py, hay que reiniciar la tienda.
  rm -rf /run/colmado-app; cp -r "$(dirname "$APP")" /run/colmado-app; chown -R colmado:colmado /run/colmado-app
  cd /run/colmado-app || exit 1
  : > "$L"; chown colmado "$L"
  setsid runuser -u colmado -- env PYTHONPATH=/usr/local/lib/cyberdo/colmado PYTHONDONTWRITEBYTECODE=1 python3 /run/colmado-app/app.py >> "$L" 2>&1 < /dev/null &
  echo $! > /run/colmado.pid
  for i in $(seq 1 30); do curl -s -o /dev/null "http://127.0.0.1:8080/" && break; sleep 0.3; done
  if curl -s -o /dev/null "http://127.0.0.1:8080/"; then echo "✔ Tienda funcionando en http://localhost:8080"
  else echo "✘ La tienda no arrancó. Esto dijo (lo último del registro):"; tail -n 15 "$L" | sed 's/^/    /'; exit 1; fi
}
case "${1:-}" in
  arrancar) parar; arrancar ;;
  reiniciar) parar; arrancar ;;
  parar) parar; echo "Tienda detenida." ;;
  estado) if curl -s -o /dev/null "http://127.0.0.1:8080/"; then echo "✔ Funcionando · código: $APP"; else echo "✘ Detenida · código: $APP"; fi ;;
  registro) tail -n "${2:-30}" "$L" ;;
  *) echo "Uso: tienda arrancar|reiniciar|parar|estado|registro [líneas]"; exit 1 ;;
esac
SH
  chmod 755 /usr/local/bin/tienda
}
tienda_parar(){ [ -x /usr/local/bin/tienda ] && /usr/local/bin/tienda parar >/dev/null 2>&1; true; }

# preparar_tienda CLAVE=VALOR …  →  guarda las flags del laboratorio, crea la base de datos y deja
# el código de la lección (que el laboratorio escribe en $LAB/tienda/app.py) listo para arrancar.
preparar_tienda(){
  local json="{" sep="" par
  for par in "$@"; do json="$json$sep\"${par%%=*}\": \"${par#*=}\""; sep=", "; done
  printf '%s}\n' "$json" > "$TIENDA_DATOS/flags.json"
  huella "clave-secreta" | sha256sum | cut -c1-48 > "$TIENDA_DATOS/clave_secreta"
  ( cd "$TIENDA_DATOS" && PYTHONPATH="$TIENDA_LIB" python3 -c 'import base; base.sembrar()' )
  chown -R colmado:colmado "$TIENDA_DATOS"; find "$TIENDA_DATOS" -type f -exec chmod 640 {} +
  echo "$LAB/tienda/app.py" > "$TIENDA_DATOS/app_actual"
  del_alumno "$CASA/labs"
  cp "$LAB/tienda/app.py" "$LAB/tienda/.app.original.py"
  /usr/local/bin/tienda arrancar >/dev/null || { mal "La tienda no arrancó:"; tail -n 15 /var/log/colmado.log; exit 1; }
}
# sql "SENTENCIA"  →  ejecuta SQL en la base de la tienda (para que cada laboratorio añada sus datos)
sql(){ sqlite3 "$TIENDA_DATOS/tienda.db" "$1"; }
usuario_tienda(){ # usuario_tienda USUARIO NOMBRE CLAVE ROL CORREO
  local sal; sal="$(huella "sal|$1")"
  local h; h="$(python3 -c 'import hashlib,sys; print(hashlib.pbkdf2_hmac("sha256",sys.argv[1].encode(),sys.argv[2].encode(),120000).hex())' "$3" "$sal")"
  sql "INSERT INTO usuarios(usuario,nombre,sal,clave,rol,correo) VALUES('$1','$2','$sal','$h','$4','$5');"
}

# comprobador NOMBRE <<'PY' … PY  →  instala /usr/local/bin/comprobar-NOMBRE (Python), que prueba la tienda
# de punta a punta: que lo normal siga funcionando Y que el fallo ya no funcione. Si todo va bien, muestra la flag de defensa.
comprobador(){
  local destino="/usr/local/bin/comprobar-$1"
  { echo '#!/usr/bin/env python3'
    echo "# comprobar-$1 · revisa si cerraste el fallo del laboratorio $1 sin romper la tienda."
    echo 'import json, re, sys, urllib.request, urllib.parse, urllib.error, http.cookiejar'
    echo "FLAG_DEFENSA = '$2'"
    cat <<'PY'
URL = "http://127.0.0.1:8080"
fallos = 0
def ok(t): print("\033[1;32m✔\033[0m", t)
def mal(t):
    global fallos; fallos += 1; print("\033[1;31m✘\033[0m", t)
def cliente():
    cj = http.cookiejar.CookieJar()
    class SinRedir(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *a, **k): return None
    return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj), SinRedir), cj
def pedir(op, ruta, datos=None, cabeceras=None, metodo=None):
    cuerpo = urllib.parse.urlencode(datos).encode() if isinstance(datos, dict) else datos
    r = urllib.request.Request(URL + ruta, data=cuerpo, headers=cabeceras or {}, method=metodo)
    try:
        with op.open(r, timeout=8) as resp: return resp.status, resp.read().decode(errors="ignore"), resp.headers
    except urllib.error.HTTPError as e: return e.code, e.read().decode(errors="ignore"), e.headers
    except OSError as e:
        print("\033[1;31m✘\033[0m La tienda no responde. ¿Está funcionando? Prueba: tienda reiniciar"); print("   ", e); sys.exit(1)
def final():
    print()
    if fallos == 0: print("\033[1;32m¡Eso es! El fallo quedó cerrado y la tienda sigue funcionando.\033[0m\nFlag de defensa:", FLAG_DEFENSA)
    else: print(f"Todavía hay {fallos} prueba(s) sin pasar. Corrige el código, ejecuta «tienda reiniciar» y vuelve a comprobar."); sys.exit(1)
PY
    cat
    echo 'final()'
  } > "$destino"
  chmod 755 "$destino"
}

# ---------------------------------------------------------------
# Nombres del laboratorio: la tienda y una página «del atacante» en otro sitio (otro dominio = otro sitio
# para el navegador, aunque las dos estén en esta misma máquina).
nombres_lab(){
  grep -v -E 'tienda\.colmado\.test|ofertas-malas\.test' /etc/hosts > /tmp/hosts.$$; cat /tmp/hosts.$$ > /etc/hosts; rm -f /tmp/hosts.$$
  printf '127.0.0.1 tienda.colmado.test\n127.0.0.1 ofertas-malas.test\n' >> /etc/hosts
}

# victima USUARIO CLAVE  →  instala «visita-admin»: un navegador SIMULADO con la sesión del administrador.
# Abre la URL que le des y aplica las reglas de un navegador real: ejecuta los <script> y atributos on…=
# que encuentre sin escapar (salvo que una CSP lo impida), respeta HttpOnly, SameSite y las cabeceras
# que prohíben meter la página en un marco. No ejecuta JavaScript de verdad: reconoce lo que el código pide.
victima(){
  nombres_lab
  printf '{"usuario": "%s", "clave": "%s"}\n' "$1" "$2" > "$TIENDA_DATOS/victima.json"; chmod 600 "$TIENDA_DATOS/victima.json"
  cat > /usr/local/bin/visita-admin <<'PY'
#!/usr/bin/env python3
# visita-admin URL  →  el administrador de la tienda (con su sesión abierta) visita esa página.
# Simulación de CYBERDO RD para los laboratorios de XSS, CSRF y clickjacking.
import html, http.client, http.cookies, json, os, re, sys, urllib.parse
if os.geteuid() != 0: os.execvp("sudo", ["sudo", sys.argv[0]] + sys.argv[1:])
if len(sys.argv) != 2: sys.exit("Uso: visita-admin URL   (por ejemplo: visita-admin 'http://tienda.colmado.test:8080/buscar?q=…')")
TIENDA = "tienda.colmado.test"
v = json.load(open("/var/lib/colmado/victima.json"))
def log(t): print("\033[1;34m▸\033[0m", t)
def pedir(url, metodo="GET", datos=None, cookies=None):
    u = urllib.parse.urlsplit(url)
    c = http.client.HTTPConnection(u.hostname, u.port or 80, timeout=8)
    cab = {"User-Agent": "NavegadorDelAdmin/1.0"}
    if cookies: cab["Cookie"] = "; ".join(f"{k}={x['valor']}" for k, x in cookies.items())
    if datos is not None: cab["Content-Type"] = "application/x-www-form-urlencoded"
    ruta = urllib.parse.quote(u.path or "/", safe="/%") + ("?" + urllib.parse.quote(u.query, safe="=&%+") if u.query else "")
    c.request(metodo, ruta, body=datos, headers=cab)
    r = c.getresponse(); cuerpo = r.read().decode(errors="ignore")
    sc = r.msg.get_all("Set-Cookie") or []
    if u.hostname == TIENDA and "jarra" in globals(): guardar(sc)    # el navegador guarda las cookies nuevas
    return r.status, {k.lower(): val for k, val in r.getheaders()}, cuerpo, sc
def guardar(sc):
    for linea in sc:
        ck = http.cookies.SimpleCookie(); ck.load(linea)
        for nombre, m in ck.items():
            jarra[nombre] = {"valor": m.value, "httponly": bool(m["httponly"]), "samesite": (m["samesite"] or "Lax").capitalize(), "ruta": m["path"] or "/"}
# 1) El administrador entra a la tienda (como cada mañana).
try:
    s, h, _, sc = pedir(f"http://{TIENDA}:8080/entrar", "POST", urllib.parse.urlencode({"usuario": v["usuario"], "clave": v["clave"]}))
except OSError: sys.exit("✘ La tienda no responde. Prueba: tienda reiniciar")
jarra = {}
guardar(sc)
if not jarra: sys.exit("✘ El administrador no pudo entrar a la tienda (¿cambiaste el inicio de sesión?).")
log(f"El administrador entró a la tienda. Cookies en su navegador: {', '.join(jarra)}")
def galletas(contexto):
    # misma web: todas · navegación de primer nivel desde otro sitio (GET): Lax y None · marcos o POST desde otro sitio: solo None
    if contexto == "mismo": return jarra
    if contexto == "nav-get": return {k: x for k, x in jarra.items() if x["samesite"] in ("Lax", "None")}
    return {k: x for k, x in jarra.items() if x["samesite"] == "None"}
def es_tienda(url): return urllib.parse.urlsplit(url).hostname == TIENDA
def bloquea_inline(cab, cuerpo):
    csp = cab.get("content-security-policy", "")
    m = re.search(r'<meta[^>]+http-equiv=["\']?content-security-policy["\']?[^>]+content=["\']([^"\']+)', cuerpo, re.I)
    if m: csp += ";" + m.group(1)
    for directiva in ("script-src", "default-src"):
        d = re.search(directiva + r"\s+([^;]+)", csp)
        if d: return "'unsafe-inline'" not in d.group(1)
    return False
def codigos(cuerpo):
    out = [m.group(1) for m in re.finditer(r"<script(?![^>]*\bsrc=)[^>]*>(.*?)</script>", cuerpo, re.I | re.S)]
    out += [html.unescape(m.group(2)) for m in re.finditer(r"<[a-z][^>]*?\s(on[a-z]+)\s*=\s*(\"[^\"]*\"|'[^']*'|[^\s>]+)", cuerpo, re.I)]
    return [c.strip("\"'") for c in out]
def mostrar_banderas(t):
    for f in sorted(set(re.findall(r"FLAG\{[^}]+\}", t))): print("   ", f)
url = sys.argv[1]
if not url.startswith("http"): sys.exit("✘ La URL debe empezar por http://")
s, cab, cuerpo, _ = pedir(url, cookies=galletas("mismo" if es_tienda(url) else "ninguna") if es_tienda(url) else None)
log(f"Abrió {url} → código {s}")
hizo_algo = False
cods = codigos(cuerpo)
if cods and bloquea_inline(cab, cuerpo):
    log("La página tiene código incrustado, pero su Content-Security-Policy NO permite ejecutarlo. Bloqueado."); cods = []; hizo_algo = True
for cod in cods:
    hizo_algo = True
    if "document.cookie" in cod:
        if es_tienda(url):
            ruta = urllib.parse.urlsplit(url).path or "/"
            visibles = {k: x["valor"] for k, x in jarra.items() if not x["httponly"] and ruta.startswith(x["ruta"])}
            ocultas = [k for k, x in jarra.items() if x["httponly"]]
            if visibles:
                log("¡Se ejecutó tu código en el navegador del administrador! document.cookie le entregó:")
                for k, val in visibles.items(): print(f"    {k}={val}")
            if ocultas: log(f"Estas cookies son HttpOnly y el código NO las pudo leer: {', '.join(ocultas)}")
        else:
            log("Se ejecutó código, pero en la página del atacante: document.cookie solo ve las cookies de ESE sitio, no las de la tienda.")
    elif re.search(r"alert\s*\(", cod):
        m = re.search(r"alert\s*\(\s*['\"]?([^)'\"]*)", cod); log(f"Se ejecutó tu código: apareció una alerta que dice «{m.group(1) if m else ''}».")
    elif ".submit()" not in cod:
        log(f"Se ejecutó código: {cod[:80]}")
# Formularios que se envían solos hacia la tienda (CSRF)
auto = any(".submit()" in c for c in cods) or re.search(r"<body[^>]*onload", cuerpo, re.I)
for f in re.finditer(r"<form([^>]*)>(.*?)</form>", cuerpo, re.I | re.S):
    attrs, dentro = f.group(1), f.group(2)
    accion = (re.search(r'action=["\']?([^"\'\s>]+)', attrs) or [None, url])[1]
    accion = urllib.parse.urljoin(url, accion); metodo = (re.search(r'method=["\']?(\w+)', attrs, re.I) or [None, "get"])[1].upper()
    if not (auto and es_tienda(accion) and not es_tienda(url)): continue
    hizo_algo = True
    campos = {m.group(1): html.unescape(m.group(2)) for m in re.finditer(r'<input[^>]*name=["\']?([^"\'\s>]+)["\']?[^>]*value=["\']([^"\']*)', dentro, re.I)}
    contexto = "nav-get" if metodo == "GET" else "otro"
    gs = galletas(contexto)
    log(f"La página envió sola un formulario {metodo} a {accion}. Cookies que el navegador adjuntó: {', '.join(gs) or 'ninguna (SameSite)'}")
    datos = urllib.parse.urlencode(campos)
    s2, _, c2, _ = pedir(accion + ("?" + datos if metodo == "GET" else ""), metodo, datos if metodo != "GET" else None, gs)
    log(f"La tienda respondió {s2}."); mostrar_banderas(c2)
# Marcos (clickjacking): la página del atacante mete la tienda en un <iframe> invisible
for m in re.finditer(r"<iframe[^>]*src=[\"']?([^\"'\s>]+)", cuerpo, re.I):
    destino = urllib.parse.urljoin(url, m.group(1))
    if not es_tienda(destino) or es_tienda(url): continue
    hizo_algo = True
    gs = galletas("otro")
    s3, c3h, c3, _ = pedir(destino, cookies=gs)
    xfo = c3h.get("x-frame-options", "").upper(); fa = re.search(r"frame-ancestors\s+([^;]+)", c3h.get("content-security-policy", ""))
    if xfo in ("DENY", "SAMEORIGIN") or (fa and "*" not in fa.group(1)):
        log(f"La página intentó meter {destino} en un marco invisible, pero la tienda lo prohíbe ({'X-Frame-Options' if xfo else 'frame-ancestors'}). Bloqueado."); continue
    log(f"La tienda se cargó dentro de un marco invisible. Cookies que viajaron: {', '.join(gs) or 'ninguna (SameSite)'}")
    f = re.search(r"<form([^>]*)>(.*?)</form>", c3, re.I | re.S)
    if not f: continue
    accion = urllib.parse.urljoin(destino, (re.search(r'action=["\']?([^"\'\s>]+)', f.group(1)) or [None, destino])[1])
    campos = {x.group(1): html.unescape(x.group(2)) for x in re.finditer(r'<input[^>]*name=["\']?([^"\'\s>]+)["\']?[^>]*value=["\']([^"\']*)', f.group(2), re.I)}
    log(f"El administrador creyó hacer clic en «¡Ganaste!» y en realidad pulsó el botón del formulario de {accion}.")
    s4, _, c4, _ = pedir(accion, "POST", urllib.parse.urlencode(campos), galletas("otro"))   # con las cookies ya actualizadas
    log(f"La tienda respondió {s4}."); mostrar_banderas(c4)
if not hizo_algo: log("El administrador miró la página y no pasó nada raro.")
PY
  chmod 755 /usr/local/bin/visita-admin
}

# pagina_atacante → instala «pagina-atacante»: sirve una carpeta en http://ofertas-malas.test:9000/
# (otro sitio para el navegador) para practicar CSRF y clickjacking contra la tienda del laboratorio.
pagina_atacante(){
  nombres_lab
  cat > /usr/local/bin/pagina-atacante <<'SH'
#!/bin/bash
# pagina-atacante [CARPETA]  →  publica CARPETA (por defecto la actual) en http://ofertas-malas.test:9000/
D="$(realpath "${1:-.}")"
pkill -f "http.server 9000" 2>/dev/null; sleep 0.3
setsid python3 -m http.server 9000 --bind 0.0.0.0 --directory "$D" >/tmp/pagina-atacante.log 2>&1 < /dev/null &
sleep 0.6
echo "✔ Publicando $D en http://ofertas-malas.test:9000/"
SH
  chmod 755 /usr/local/bin/pagina-atacante
}

# ---------------------------------------------------------------
# Proyecto final · Auditoría de "Farmacia Malecón"
# Una tienda con SEIS fallos de todo el curso. Encuéntralos, saca cada flag y redacta el informe.
requiere_root
instalar_tienda
F1="$(bandera sqli_login)"       # inyección SQL en el login (M2)
F2="$(bandera ruta_descarga)"    # recorrido de rutas (M2)
F3="$(bandera receta_ajena)"     # IDOR (M4)
F4="$(bandera panel_admin)"      # control de acceso roto (M4)
F5="$(bandera config_filtrada)"  # configuración insegura (M5)
F6="$(bandera ssrf_interno)"     # SSRF (M5)
# Archivos sensibles fuera de la carpeta pública
install -d -m 755 /var/lib/colmado/publico
printf 'Catálogo público de la farmacia.\n' > /var/lib/colmado/publico/catalogo.txt
printf 'BD_CLAVE=%s\nDEBUG=True\n' "$F5" > /var/lib/colmado/publico/.env   # ⚠ queda servible por el catch-all
printf 'Recetas privadas de pacientes. NO PUBLICAR.\nClave de auditoría: %s\n' "$F2" > /var/lib/colmado/recetas_privadas.txt
printf 'Panel interno de la farmacia. Solo red local. Clave: %s\n' "$F6" > /var/lib/colmado/intranet_farmacia.txt
chown -R colmado:colmado /var/lib/colmado/publico /var/lib/colmado/recetas_privadas.txt /var/lib/colmado/intranet_farmacia.txt
chmod 640 /var/lib/colmado/recetas_privadas.txt /var/lib/colmado/intranet_farmacia.txt
mkdir -p "$LAB/tienda"
cat > "$LAB/tienda/app.py" <<PY
# Proyecto final · Farmacia Malecón. SEIS fallos repartidos por toda la app.
import os
from urllib.parse import urlparse
from urllib.request import urlopen
from base import *

app = crear_app()
BASE = "/var/lib/colmado/publico"
F1 = "$F1"; F3 = "$F3"; F4 = "$F4"

@app.route("/")
def inicio():
    u = session.get("usuario")
    return pagina("Farmacia Malecón", "<p>Tu farmacia en línea. <a href='/entrar'>Entrar</a> · <a href='/descargar?archivo=catalogo.txt'>catálogo</a></p>", u)

@app.route("/entrar", methods=["GET", "POST"])
def entrar():
    if request.method == "POST":
        us = request.form.get("usuario", ""); cl = request.form.get("clave", "")
        # ⚠ FALLO 1 (SQLi): la consulta se arma pegando texto del usuario.
        q = "SELECT * FROM usuarios WHERE usuario = '%s' AND clave_texto = '%s'" % (us, cl)
        try: f = bd().execute(q).fetchone()
        except Exception: f = None
        if f:
            session["usuario"] = f["usuario"]; session["rol"] = f["rol"]
            return pagina("Panel", f"<div class='card'>Bienvenido, {esc(f['usuario'])}.<br>Clave de auditoría: <b>{F1}</b></div>", f["usuario"])
        return pagina("Entrar", "<div class='aviso'>Datos incorrectos.</div>"), 401
    return pagina("Entrar", """<form method="post" class="card"><label>Usuario</label><input name="usuario">
      <label>Contraseña</label><input name="clave" type="password"><br><button>Entrar</button></form>""")

@app.route("/descargar")
def descargar():
    # ⚠ FALLO 2 (recorrido de rutas): junta el nombre sin validar que siga dentro de BASE.
    ruta = os.path.join(BASE, request.args.get("archivo", ""))
    try:
        with open(ruta) as fh: return "<pre>" + esc(fh.read()) + "</pre>"
    except Exception: return "No encontrado", 404

@app.route("/receta/<int:n>")
def receta(n):
    if not session.get("usuario"): return redirect("/entrar")
    # ⚠ FALLO 3 (IDOR): muestra la receta por número, sin comprobar de quién es.
    r = bd().execute("SELECT * FROM recetas WHERE id = ?", (n,)).fetchone()
    if not r: return "No existe", 404
    extra = f"<br>Clave de auditoría: <b>{F3}</b>" if r["paciente"] != session.get("usuario") else ""
    return pagina("Receta", f"<div class='card'>Receta #{n} de {esc(r['paciente'])}: {esc(r['detalle'])}{extra}</div>", session.get("usuario"))

@app.route("/admin")
def admin():
    # ⚠ FALLO 4 (control de acceso roto): no comprueba el rol.
    return pagina("Administración", f"<div class='card'>Panel de administración.<br>Clave de auditoría: <b>{F4}</b></div>", session.get("usuario"))

@app.route("/verificar")
def verificar():
    # ⚠ FALLO 5 (SSRF): trae cualquier URL que le manden, incluso file://.
    url = request.args.get("url", "")
    try:
        datos = urlopen(url, timeout=3).read(2000).decode("utf-8", "replace")
        return "<pre>" + esc(datos) + "</pre>"
    except Exception as e: return f"Error: {esc(str(e))}", 400

@app.route("/<path:resto>")
def estaticos(resto):
    # ⚠ FALLO 6 (configuración insegura): sirve cualquier archivo de BASE, incluido .env.
    ruta = os.path.join(BASE, resto)
    if os.path.isfile(ruta):
        with open(ruta) as fh: return "<pre>" + esc(fh.read()) + "</pre>"
    return "No encontrado", 404

app.run(host="0.0.0.0", port=8080)
PY
preparar_tienda sqli_login="$F1"
# usuarios y recetas (clave en texto para que el SQLi del login sea claro en el proyecto)
sqlite3 "$TIENDA_DATOS/tienda.db" <<SQL
ALTER TABLE usuarios ADD COLUMN clave_texto TEXT;
INSERT INTO usuarios (usuario, clave, sal, rol, nombre, correo, clave_texto)
  VALUES ('ana', '-', '-', 'cliente', 'Ana Paredes', 'ana@correo.test', 'farmacia2026');
CREATE TABLE recetas (id INTEGER PRIMARY KEY, paciente TEXT, detalle TEXT);
INSERT INTO recetas (id, paciente, detalle) VALUES
  (1001, 'ana', 'Amoxicilina 500mg'),
  (2001, 'don_chepe', 'CONFIDENCIAL - tratamiento del paciente');
SQL
chown -R colmado:colmado "$TIENDA_DATOS"
cat > "$LAB/informe.md" <<'TXT'
# Informe de auditoría · Farmacia Malecón

Autor:
Fecha:

| # | Fallo | Riesgo (alto/medio/bajo) | Evidencia (cómo se explota) | Corrección propuesta |
|---|-------|--------------------------|-----------------------------|----------------------|
| 1 |       |                          |                             |                      |
| 2 |       |                          |                             |                      |
| 3 |       |                          |                             |                      |
| 4 |       |                          |                             |                      |
| 5 |       |                          |                             |                      |
| 6 |       |                          |                             |                      |

## Resumen para la dueña (en lenguaje sencillo)

TXT
chown "$ALUMNO:$ALUMNO" "$LAB/informe.md" 2>/dev/null || true
cat > "$LAB/mision.txt" <<TXT
Proyecto final · Auditoría de "Farmacia Malecón"

Eres el auditor. La farmacia tiene SEIS fallos de todo el curso. Encuentra cada uno, saca su clave de
auditoría (flag) y escribe el informe en ~/labs/proyecto/informe.md.

Pistas de dónde mirar (uno por módulo):
  1. El login (Módulo 2)         5. Un archivo de configuración (Módulo 5)
  2. La descarga de archivos (M2) 6. Una función que "trae una URL" (Módulo 5)
  3. Las recetas por número (M4)
  4. El panel de administración (M4)

Entrega: rellena la tabla de informe.md (riesgo, evidencia, corrección de cada fallo) y súbelo.
TXT
del_alumno "$CASA/labs"
ok "Proyecto final listo"
info "Empieza con: cat ~/labs/proyecto/mision.txt"
