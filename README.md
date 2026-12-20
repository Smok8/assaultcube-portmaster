# 🎯 AssaultCube para PortMaster

📸 **Capturas del port (640×480):**

![Portada](screenshots/cover.png)
![En juego](screenshots/screenshot.png)

Port de aprendizaje de **AssaultCube 1.3.0.2** para consolas portátiles
Linux con PortMaster, probado en una **Anbernic RG40XX H** (Allwinner
H700, Mali-G31, 1 GB RAM, 640×480, Knulli).

AssaultCube es un FPS libre y de código abierto sobre el motor Cube:
partidas rápidas contra bots, mapas pequeños y acción directa.
🌐 Web oficial: https://assault.cubers.net ·
📸 [Capturas oficiales](https://www.cubers.net/media.html)

![AssaultCube en juego](https://uploads.golmedia.net/uploads/articles/article_media/2417323671622033532gol1.jpg)

*Captura de AssaultCube en partida (vía
[GamingOnLinux](https://www.gamingonlinux.com/2021/05/classic-freeware-shooter-assaultcube-is-making-a-comeback/)).
Debajo, capturas de la galería oficial del proyecto:*

| ![Escopeta a corta distancia](https://www.cubers.net/screenshots/screenshots-small/ac_complex_DM_SG_small00.jpg) | ![Subfusil en ac_mines](https://www.cubers.net/screenshots/screenshots-small/ac_mines_CTF_SMG_small00.jpg) |
|---|---|
| Escopeta a corta distancia (ac_complex) | Subfusil en ac_mines |

*Capturas oficiales de AssaultCube (cubers.net), no de la consola: en la
RG40XX H se juega a 640×480 con los menús en español y la fuente ×1,5.*

## ✨ Qué trae este port (v4)

- 🇪🇸 **Menús principales en español** (~570 etiquetas traducidas en
  `config-es/`; originales en inglés conservados en `config/en/` dentro
  del paquete). El editor, las licencias, la autenticación y parte del
  HUD siguen en inglés: ver «Idioma» abajo.
- 🎮 **Controles twin-stick**: stick izquierdo para moverse, derecho
  para apuntar (el juego no tiene soporte de mando; va con gptokeyb).
- 🔤 **Fuente del menú ×1,5** (`menufontscale`, parche propio,
  ajustable en el lanzador sin recompilar).
- 🖼️ Portada propia y paquete listo para el autoinstall de PortMaster.
- ⚙️ OpenGL de escritorio vía **gl4es** parcheado (un bug suyo
  corrompía el mundo 3D; ver `patches/` y `COMO-SE-HIZO.md`).
- 🤖 Partidas contra bots sin conexión, confirmadas en hardware.
- 📈 Hasta 60 fps según número de bots en la RG40XX H (35–40 con
  muchos bots).

## 🎮 Controles

| Mando | Acción |
|---|---|
| Stick izquierdo | Moverse |
| Stick derecho | Apuntar / cursor en menús |
| RT | Disparar / clic en menús |
| LT | Fuego alternativo |
| A | Saltar |
| B | Agacharse |
| X | Recargar |
| Y | Arma anterior |
| L1 | Granada rápida |
| R1 | Arma secundaria |
| Start | Menú (Esc) |
| Select | Marcador (Tab) |
| Cruceta | Navegar menús |

> En los menús se elige con el cursor del stick derecho y RT; la A no
> selecciona (salta). La velocidad de la mira se ajusta con
> `mouse_scale = 2560` en `assaultcube/assaultcube.gptk` dentro del
> paquete: **menor número = mira más rápida**. También hay
> sensibilidad dentro del juego, en Ajustes.

## 📦 Instalación del paquete

1. Copia `assaultcube-portmaster-v4.zip` sin descomprimir a
   `/userdata/roms/ports/autoinstall/`
2. Abre PortMaster para que lo instale
3. Lanza AssaultCube desde la sección Ports

Necesita dos sticks analógicos. El paquete jugable **no está en este
repo** (ver licencia abajo): se comparte por el canal de Telegram de
Smok. La release v4 de GitHub lleva las notas y las huellas para
verificar tu copia:

- SHA-256: `5a3d767c4227066b99c4a7341daaccfbc07e7a265730e94a780a0e8e99ea6611`
- MD5: `2f6da2d71bcd65828965dbacf943fac2`

## 🌐 Online: estado real

El cliente incluye el multijugador completo y el servidor maestro
responde, pero **el online por Wi-Fi aún no está probado en la
consola**: lo confirmado en hardware son las partidas contra bots sin
conexión. Si lo pruebas online, cuenta qué tal va (y manda el
`assaultcube/log.txt` si algo falla).

## 🇪🇸 Idioma: qué está traducido y qué no

Traducidas las etiquetas visibles de los menús principal,
multijugador, bots, ajustes y comandos de voz (~570). Sin traducir:
el editor de mapas (`menus_edit.cfg`), licencias, autenticación,
algunos títulos de submenú (en CubeScript el nombre del menú hace de
título y no se puede tocar sin romper la navegación) y los mensajes
del HUD que viven en el código C++. Los archivos de `config-es/`
incluyen también los no traducidos, para que el conjunto sea el que
lleva el paquete.

## ⚠️ Sobre el paquete y la licencia

El motor de AssaultCube es libre (licencia tipo zlib), pero sus
**assets** (mapas, texturas, sonidos) solo se pueden compartir dentro
del paquete oficial sin modificar. Por eso **este repositorio no
incluye el zip del juego ni los assets**: contiene nuestro trabajo
(parches, traducción, lanzador, controles y documentación). Una
publicación oficial en el catálogo de PortMaster exigiría descargar
los datos oficiales al instalar, en vez de incluirlos.

## 🐛 Limitaciones conocidas

- Online sin probar en hardware (ver arriba).
- Segfault de gl4es al salir del juego (no bloqueante: la
  configuración se guarda antes).
- Parte del HUD y menús secundarios en inglés (ver «Idioma»).
- Probado en RG40XX H con Knulli; otros dispositivos y firmwares sin
  probar (en ROCKNIX/H700 Panfrost ofrece OpenGL nativo y podría ir
  sin gl4es, pero no está verificado).

## 🛠️ Cómo se hizo

- [`COMO-SE-HIZO.md`](COMO-SE-HIZO.md) — la historia completa:
  compilación, los tres bugs cazados, controles, empaquetado y
  pruebas, y dónde tocar para afinar.
- [`BUILD.md`](BUILD.md) — diario técnico reproducible paso a paso
  (entorno multiarch, flags exactos, versiones).
- [`FUENTE-MENU.md`](FUENTE-MENU.md) — análisis de la fuente del menú
  que llevó al parche `menufontscale` de la v4.
- [`patches/`](patches/) — sin X11, arreglo gl4es de `GL_QUADS`,
  registro de impactos por rayo CPU y `menufontscale`.
- [`config-es/`](config-es/) — menús en español.
- [`port/`](port/) — lanzador, mapeo de mando, `port.json` y
  `gameinfo.xml`.
- [`RELEASE-v4.md`](RELEASE-v4.md) — notas de la v4.

## 🙏 Créditos

Port de **Smok**, como proyecto de aprendizaje. AssaultCube es obra de
Rabid Viper Productions y su comunidad; gl4es es de ptitSeb. Este port
no tiene afiliación con el proyecto oficial.
