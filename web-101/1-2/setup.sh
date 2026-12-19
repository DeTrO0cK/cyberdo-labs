#!/usr/bin/env bash
# CYBERDO RD · Fundamentos de Seguridad Web · Laboratorio 1-2 (preparación)
# Consejo de seguridad: antes de ejecutar un script descargado, léelo. Este es corto y está comentado.
# Úsalo solo en tu propio entorno de práctica (Killercoda o tu máquina virtual).
set -uo pipefail
LECCION="1-2"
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
body{font-family:system-ui,Segoe UI,Arial,sans-serif;margin:0;background:#f6f3ea;color:#1d2433}
header{background:#0b3d91;color:#fff;padding:14px 28px;display:flex;gap:24px;align-items:center}
header b{font-size:20px} header a{color:#ffd66b;text-decoration:none}
main{max-width:920px;margin:24px auto;padding:0 20px}
.card{background:#fff;border-radius:10px;padding:16px 20px;margin:12px 0;box-shadow:0 1px 3px #0002}
.precio{color:#c8102e;font-weight:700} .aviso{background:#fff4d6;border-left:4px solid #e0a100;padding:10px 14px}
input,textarea,select{font:inherit;padding:6px 8px;margin:4px 0} button{font:inherit;padding:6px 14px;background:#c8102e;color:#fff;border:0;border-radius:6px}
footer{text-align:center;color:#778;font-size:13px;margin:40px 0}
"""

def pagina(titulo, cuerpo, usuario=None):
    quien = f"Hola, {esc(usuario)} · <a href='/salir'>Salir</a>" if usuario else "<a href='/entrar'>Entrar</a>"
    return f"""<!doctype html><html lang="es"><head><meta charset="utf-8"><title>{esc(titulo)} · Colmado La Esquina</title>
<style>{ESTILO}</style></head><body>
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
# Laboratorio 1.2 · HTTP por dentro
# Métodos, códigos de estado y formularios. La ruta /inventario responde 405 a GET y su cabecera Allow
# dice qué método acepta. El formulario de pedidos manda datos por POST.
requiere_root
instalar_tienda
FLAG_METODO="$(bandera metodo_permitido)"
FLAG_POST="$(bandera formulario_post)"
mkdir -p "$LAB/tienda"
cat > "$LAB/tienda/app.py" <<'PY'
# Laboratorio 1.2 · rutas que responden distinto según el método HTTP.
from base import *

app = crear_app()

@app.route("/")
def inicio():
    return pagina("Bienvenido al colmado", "<p>Haz tu pedido en <a href='/pedido'>/pedido</a>.</p>")

@app.route("/pedido", methods=["GET", "POST"])
def pedido():
    if request.method == "GET":       # GET: muestra el formulario
        return pagina("Haz tu pedido", """<form method="post" action="/pedido" class="card">
          Producto: <select name="producto"><option>Arroz selecto 10 lb</option><option>Café Santo Domingo 1 lb</option></select><br>
          Cantidad: <input name="cantidad" value="1"><br>
          Teléfono: <input name="telefono" placeholder="809-000-0000"><br><button>Pedir</button></form>""")
    # POST: recibe los datos del formulario (van en el CUERPO de la petición, no en la URL)
    cantidad = request.form.get("cantidad", "")
    if not cantidad.isdigit() or not 1 <= int(cantidad) <= 50:
        return pagina("Pedido rechazado", "<div class='aviso'>La cantidad debe ser un número del 1 al 50.</div>"), 400
    cuerpo = f"<div class='card'>Pedido recibido: {esc(cantidad)} × {esc(request.form.get('producto', ''))}.</div>"
    if request.form.get("producto") == "Malta Morena 12 oz":
        cuerpo += f"<p>¡Eso es! Pediste algo que el formulario no ofrecía. Código: <b>{flag('post')}</b></p>"
    return pagina("Pedido recibido", cuerpo), 201

# /inventario solo acepta el método PUT (lo usa el sistema del almacén para actualizar existencias).
@app.route("/inventario", methods=["PUT"])
def inventario():
    return {"mensaje": "Inventario actualizado", "codigo": flag("metodo")}

app.run(host="0.0.0.0", port=8080)
PY
preparar_tienda metodo="$FLAG_METODO" post="$FLAG_POST"
cat > "$LAB/mision.txt" <<TXT
Laboratorio 1.2 · HTTP por dentro

  1. Pide la ruta del inventario y mira el CÓDIGO de estado y las cabeceras:
         curl -i http://localhost:8080/inventario
     ¿Qué código devolvió? ¿Qué dice la cabecera «Allow»?
  2. Repite la petición con el método que pide «Allow»:
         curl -i -X MÉTODO http://localhost:8080/inventario
  3. Abre /pedido en el navegador, haz un pedido con F12 → Red abierto y mira la petición POST
     (pestaña Carga útil / Payload: ahí van los datos del formulario).
  4. El formulario solo ofrece arroz y café. Manda tú el POST pidiendo «Malta Morena 12 oz»:
         curl -i -X POST -d "producto=Malta Morena 12 oz&cantidad=2" http://localhost:8080/pedido
     ¿Qué código de estado devuelve un pedido creado? ¿Y uno con cantidad 0?

Respuestas en la plataforma: los dos códigos (flags) y los códigos de estado.
TXT
del_alumno "$CASA/labs"
ok "Laboratorio 1.2 listo"
info "Empieza con: cat ~/labs/1-2/mision.txt"
