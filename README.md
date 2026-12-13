# AssaultCube para PortMaster 🎯

Port de aprendizaje de **AssaultCube** para consolas portátiles Linux con PortMaster, probado en una **Anbernic RG40XX H** (Allwinner H700, Mali-G31, 1 GB RAM, 640×480, Knulli).

AssaultCube es un FPS libre y de código abierto sobre el motor Cube: partidas rápidas contra bots o en línea, mapas pequeños y acción directa. Web oficial: https://assault.cubers.net

![AssaultCube en juego](https://uploads.golmedia.net/uploads/articles/article_media/2417323671622033532gol1.jpg)

*Captura de AssaultCube en partida contra bots (vía [GamingOnLinux](https://www.gamingonlinux.com/2021/05/classic-freeware-shooter-assaultcube-is-making-a-comeback/)).*

## ✨ Qué trae este port (v4)

- 🇪🇸 **Menús en español** (~570 etiquetas traducidas; originales en inglés conservados)
- 🎮 **Controles twin-stick**: stick izquierdo para moverse, derecho para apuntar
- 🔤 **Fuente del menú ×1,5** en la v4 (`menufontscale`, ajustable en el lanzador)
- 🖼️ Portada propia y paquete listo para autoinstall de PortMaster
- ⚙️ OpenGL de escritorio vía **gl4es** parcheado (ver `patches/`)
- 🤖 Partidas contra bots sin conexión; online por Wi-Fi pendiente de verificar en hardware
- 📈 Hasta 60 fps según número de bots en la RG40XX H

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
| L1 | Granada |
| R1 | Arma secundaria |
| Start | Menú (Esc) |
| Select | Marcador (Tab) |
| Cruceta | Navegar menús |

> En los menús se elige con el cursor del stick derecho y RT; la A no selecciona.

## 📦 Instalación del paquete

1. Copia `assaultcube-portmaster-v4.zip` sin descomprimir a `/userdata/roms/ports/autoinstall/`
2. Abre PortMaster para que lo instale
3. Lanza AssaultCube desde la sección Ports

Necesita dos sticks analógicos.

## Sobre el paquete y la licencia ⚠️

El motor de AssaultCube es libre (licencia tipo zlib), pero sus **assets** (mapas, texturas, sonidos) solo se pueden compartir dentro del paquete oficial sin modificar. Por eso **este repositorio no incluye el zip del juego ni los assets**: contiene nuestro trabajo (parches, traducción, lanzador, controles y documentación). El paquete jugable se comparte por el canal de Telegram de Smok. Una publicación oficial en PortMaster exigiría descargar los datos oficiales al instalar.

Hashes del paquete v4 para verificar tu copia:
- SHA-256: `5a3d767c4227066b99c4a7341daaccfbc07e7a265730e94a780a0e8e99ea6611`
- MD5: `2f6da2d71bcd65828965dbacf943fac2`

## ⚠️ Limitaciones conocidas

- Online aún sin probar en hardware (el master server responde; falta la prueba real)
- Segfault de gl4es al salir del juego (no bloqueante, la configuración se guarda)
- Algunos textos del HUD están en el código C++ y siguen en inglés
- Probado en RG40XX H con Knulli; otros dispositivos/firmwares sin probar

## 🛠️ Cómo se hizo

- [`COMO-SE-HIZO.md`](COMO-SE-HIZO.md) — resumen y dónde tocar para afinar
- [`BUILD.md`](BUILD.md) — compilación reproducible completa
- [`FUENTE-MENU.md`](FUENTE-MENU.md) — análisis de la fuente del menú (v4)
- [`patches/`](patches/) — sin X11, arreglo gl4es de `GL_QUADS`, registro de impactos por rayo CPU y `menufontscale`
- [`config-es/`](config-es/) — menús en español
- [`port/`](port/) — lanzador, mapeo de mando, `port.json` y `gameinfo.xml`

## 🙏 Créditos

Port de **Smok**, como proyecto de aprendizaje. AssaultCube es obra de sus autores; este port no tiene afiliación con el proyecto oficial.
