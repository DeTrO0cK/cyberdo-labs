# CYBERDO RD · Laboratorios

Laboratorios prácticos de los cursos de **CYBERDO RD**. Cada laboratorio prepara un escenario de práctica (`setup.sh`) y lo verifica (`check.sh`); al superarlo, te entrega una **flag** que pegas en la plataforma.

> ⚖️ **Úsalos solo en tu propio entorno de práctica**: el playground de Ubuntu de [Killercoda](https://killercoda.com/playgrounds/scenario/ubuntu) o una máquina virtual tuya (VirtualBox). Los scripts **crean usuarios, cambian permisos, instalan paquetes y activan servicios**. No los ejecutes en tu equipo de trabajo ni en un servidor real. Todas las empresas, personas e IP de los casos son **ficticias**.

## Curso: Introducción a Linux para Ciberseguridad (`linux-101/`)

| Módulo | Laboratorios |
|---|---|
| 1 · Primeros pasos en Linux | `1-1` `1-2` `1-3` `1-4` · reto `reto-1` |
| 2 · Buscar y analizar información | `2-1` `2-2` `2-3` `2-4` · reto `reto-2` |
| 3 · Usuarios, permisos y privilegios | `3-1` `3-2` `3-3` `3-4` · reto `reto-3` |
| 4 · Procesos, servicios y redes | `4-1` `4-2`¹ `4-3` `4-4` · reto `reto-4`¹ |
| 5 · Automatización y hardening | `5-1` `5-2` `5-3` `5-4`¹ · reto `reto-5`¹ |
| Cierre | `proyecto-final`¹ |

¹ Necesitan **systemd** (y `ufw` en el Módulo 5): funcionan en Killercoda y en una VM, **no** en un contenedor Docker normal.

## Curso: Fundamentos de Redes para Ciberseguridad (`redes-101/`)

| Módulo | Laboratorios |
|---|---|
| 1 · Cómo viaja la información | `1-1` `1-2` `1-3` `1-4` · reto `reto-1` |
| 2 · Direccionamiento IP y subredes | `2-1` `2-2` `2-3` `2-4` · reto `reto-2` |
| 3 · Enrutamiento y servicios de red | `3-1` `3-2` `3-3` `3-4` · reto `reto-3` |
| 4 · Análisis de tráfico | `4-1` `4-2` `4-3` `4-4` · reto `reto-4` |
| 5 · Segmentación y defensa | `5-1` `5-2` `5-3` `5-4` · reto `reto-5` |
| Cierre | `proyecto-final` |

Cada laboratorio arma una **red virtual dentro de tu máquina de práctica**: los equipos son *network namespaces* de Linux, unidos por cables virtuales (`veth`) y switches virtuales (puentes). Casi todos terminan en `| sudo bash`, porque crear interfaces de red exige permisos de administrador. Instalan lo que falte (`tcpdump`, `nmap`, `dnsmasq`, `nftables`…) y añaden los comandos de ayuda `equipos` y `en EQUIPO comando`. Todo desaparece al reiniciar la máquina, y **nunca** tocan otra red que no sea la del laboratorio.

## Cómo se usa

En la lección de la plataforma tienes el comando exacto. Tiene esta forma:

```bash
# preparar
curl -sL https://raw.githubusercontent.com/DeTrO0cK/cyberdo-labs/main/linux-101/1-1/setup.sh | bash
# verificar
curl -sL https://raw.githubusercontent.com/DeTrO0cK/cyberdo-labs/main/linux-101/1-1/check.sh | bash
```

Los laboratorios que cambian el sistema terminan en `| sudo bash`. Si un script necesita privilegios y no los tiene, te lo dice.

> 💡 **Buena práctica.** Antes de ejecutar un script descargado, **léelo**: quita el `| bash` del final y lo verás en pantalla. Estos son cortos y están comentados.

- `check.sh` hace preguntas en la terminal y **no cambia nada**: puedes ejecutarlo todas las veces que quieras.
- Las flags se calculan a partir de una semilla (`FLAG_SEED`) y nunca aparecen escritas en los scripts.
- Si algo sale mal, vuelve a ejecutar `setup.sh`: deja el escenario como al principio.

## Contenido de cada carpeta

```
linux-101/<laboratorio>/
├── setup.sh      prepara el escenario
├── check.sh      verifica y entrega la flag
├── demos/*.cast  grabaciones de terminal (asciinema)
└── img/          diagramas (.svg) y capturas de terminal (.png)
linux-101/insignias/   insignias del curso (.svg)

redes-101/<laboratorio>/
├── setup.sh      arma la red del laboratorio
├── check.sh      verifica y entrega la flag
└── img/          diagramas de la red y de los conceptos (.svg)
redes-101/insignias/   insignias del curso (.svg)
```

Las demos se reproducen con [asciinema](https://asciinema.org/): `asciinema play linux-101/1-2/demos/1-2-anatomia-comando.cast`.

## Probado en

Ubuntu 24.04 LTS limpio, como usuario normal con `sudo` y como `root`, con la semilla por defecto y con otra distinta. Los de `redes-101`, además, en un contenedor Ubuntu 24.04 con privilegios de red.

---

© CYBERDO RD · República Dominicana
