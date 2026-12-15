# AssaultCube → PortMaster (aarch64): cómo se construyó

Port personal de aprendizaje de Smok (RG40XX H / H700, Knulli). Diario
técnico cronológico: las secciones 1-10 son la build inicial (con sus
pendientes de entonces, ya resueltos después), la 11-13 los arreglos a
base de logs en hardware y la 14 el estado confirmado. La versión
ordenada y reproducible es `COMO-SE-HIZO.md`. Este repo publica parches,
traducción y documentación; el paquete jugable no va aquí (licencia de
assets, abajo).

**Licencias.** El motor de AssaultCube es código abierto (licencia tipo zlib,
ver `port/assaultcube/licenses/`). Los recursos del juego (mapas, texturas,
sonidos) solo pueden compartirse dentro del paquete oficial sin modificar,
así que este paquete es para uso personal y **no** es publicable tal cual:
una versión pública para PortMaster tendría que descargar los datos
oficiales en el momento de la instalación en vez de incluirlos.

## 1. Código fuente

```bash
git clone --depth 1 https://github.com/assaultcube/AC.git ac-src   # v1.3.0.2
git clone --depth 1 https://github.com/ptitSeb/gl4es.git gl4es-src # c32ca4a
```

AssaultCube es C++ (motor Cube), SDL2 + SDL2_image, OpenGL de escritorio
(fijo), OpenAL, libvorbisfile, zlib y ENet incluido en `source/enet`.
Sin soporte nativo de joystick (comprobado: no hay código SDL_Joystick ni
SDL_GameController en `source/src`), así que el mando va con gptokeyb.

## 2. Entorno de compilación (VM Ubuntu 24.04 x86_64)

Ojo con apt tras el proxy de esta VM: el archivo de configuración con las
credenciales no lo leía el usuario `_apt` y apt devolvía 407. Lo que
funciona es pasar el proxy por línea de comandos (las credenciales salen de
las variables de entorno, no se escriben en ningún archivo):

```bash
cat > /tmp/apt.sh <<'EOF'
#!/bin/bash
exec apt-get -o Dir::Etc::sourceparts=/tmp/aptsources \
  -o Dir::Etc::sourcelist=/dev/null \
  -o Acquire::http::Proxy="$http_proxy" \
  -o Acquire::https::Proxy="$https_proxy" "$@"
EOF
chmod +x /tmp/apt.sh
dpkg --add-architecture arm64
# /tmp/aptsources/ubuntu.sources: amd64 desde archive.ubuntu.com,
# arm64 desde ports.ubuntu.com/ubuntu-ports (suites noble*)
/tmp/apt.sh update
DEBIAN_FRONTEND=noninteractive /tmp/apt.sh install -y --no-install-recommends \
  libsdl2-dev libsdl2-image-dev libopenal-dev libvorbis-dev \
  libgl1-mesa-dev zlib1g-dev libx11-dev \
  gcc-aarch64-linux-gnu g++-aarch64-linux-gnu
DEBIAN_FRONTEND=noninteractive /tmp/apt.sh install -y --no-install-recommends \
  libsdl2-dev:arm64 libsdl2-image-dev:arm64 libopenal-dev:arm64 \
  libvorbis-dev:arm64 libgl1-mesa-dev:arm64 zlib1g-dev:arm64 libx11-dev:arm64
```

Detalle: `libsdl2-dev:amd64` y `:arm64` no coexisten (el segundo sustituye
al primero). Para la compilación nativa se extrajeron los .deb amd64 a un
sysroot sin instalarlos:

```bash
mkdir -p /tmp/debs sysroot-amd64 && cd /tmp/debs
/tmp/apt.sh download libsdl2-dev:amd64 libsdl2-image-dev:amd64 \
                     libsdl2-2.0-0:amd64 libsdl2-image-2.0-0:amd64
for d in *.deb; do dpkg-deb -x "$d" ../sysroot-amd64; done
```

## 3. Parche: sin X11

El único uso de X11 es un workaround opcional de captura del puntero en
`source/src/main.cpp`. En Knulli/ROCKNIX no hay servidor X (SDL usa
KMSDRM/mali), así que se protege con una macro propia
(`patches/0001-no-x11.patch`): las tres guardas
`#ifdef SDL_VIDEO_DRIVER_X11` pasan a
`#if defined(SDL_VIDEO_DRIVER_X11) && !defined(AC_NO_X11)` y se compila con
`-DAC_NO_X11`. Resultado: el binario ya no enlaza `libX11.so.6`.

También se quitó `-ffast-math` de la rama g++ del Makefile (upstream avisa
de cuelgues históricos con optimizaciones agresivas de g++; preferimos
estabilidad a unos fps).

## 4. Compilación nativa x86_64 (validación)

```bash
cd ac-src/source/src
SYS=$PWD/../../../sysroot-amd64
make CXX=g++ -j4 \
  CXXFLAGS="-O2 -I$SYS/usr/include/SDL2 -I$SYS/usr/include/x86_64-linux-gnu" \
  CLIENT_INCLUDES="-I. -Ibot -I../enet/include -I$SYS/usr/include/SDL2 \
    -I$SYS/usr/include/x86_64-linux-gnu -I/usr/include -idirafter ../include" \
  CLIENT_LIBS="-L../enet/.libs -lenet -L$SYS/usr/lib/x86_64-linux-gnu \
    -lSDL2 -lSDL2_image -lz -lGL -lopenal -lvorbisfile -lX11"
```

Cliente y servidor enlazan limpios. Dependencias del cliente:
`libSDL2-2.0.so.0, libSDL2_image-2.0.so.0, libz.so.1, libGL.so.1,
libopenal.so.1, libvorbisfile.so.3, libstdc++.so.6, libm, libgcc_s, libc`
(+ `libX11.so.6` solo en nativo, sin el parche).

## 5. Cross-compilación aarch64

ENet se configura aparte para la arquitectura destino (el Makefile lo haría
para el host):

```bash
cd ac-src/source/enet
make distclean
./configure --host=aarch64-linux-gnu --enable-shared=no \
  --enable-static=yes CC=aarch64-linux-gnu-gcc
cd ../src && make clean
make CXX=aarch64-linux-gnu-g++ -j4 \
  CXXFLAGS="-O2 -DAC_NO_X11 -I/usr/include/SDL2" \
  CLIENT_INCLUDES="-I. -Ibot -I../enet/include -I/usr/include/SDL2 \
    -I/usr/include -idirafter ../include" \
  CLIENT_LIBS="-L../enet/.libs -lenet -L/usr/lib/aarch64-linux-gnu \
    -lSDL2 -lSDL2_image -lz -lGL -lopenal -lvorbisfile" \
  SERVER_LIBS="-L../enet/.libs -lenet -L/usr/lib/aarch64-linux-gnu \
    -lz -lpthread -lrt"
aarch64-linux-gnu-strip ac_client ac_server   # en la copia del paquete
```

Resultado: ELF ARM aarch64, sin X11. Símbolos máximos requeridos:
`GLIBC_2.38` (por los `__isoc23_*` de los headers de Ubuntu noble),
`GLIBCXX_3.4` base. Knulli (Batocera 42) y ROCKNIX actuales llevan
glibc ≥ 2.38; si un firmware antiguo fallara, el error saldría en el
`log.txt` del lanzador y habría que recompilar con un sysroot más viejo.

Las librerías SDL2, SDL2_image, OpenAL, libvorbisfile y zlib se toman del
firmware (práctica habitual en PortMaster; empaquetar las de Ubuntu
arrastraría cadenas png/jpeg/tiff/webp y podría tapar librerías del
sistema). El lanzador escribe la salida de `ldd` en el log para diagnosticar
cualquier librería ausente en el primer arranque.

## 6. gl4es (OpenGL de escritorio sobre GLES)

La Mali-G31 solo ofrece GLES; AssaultCube pide OpenGL de escritorio.
Se compila gl4es desde su código y se incluye en `gl4es.aarch64/`
(`libGL.so.1` + `libEGL.so.1`, solo dependen de libc/libm, glibc ≤ 2.34):

```bash
cat > /tmp/aarch64-toolchain.cmake <<'EOF'
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
set(CMAKE_C_COMPILER aarch64-linux-gnu-gcc)
set(CMAKE_CXX_COMPILER aarch64-linux-gnu-g++)
set(CMAKE_FIND_ROOT_PATH /usr/aarch64-linux-gnu /usr/lib/aarch64-linux-gnu)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
EOF
cd gl4es-src
cmake -S . -B build-aarch64 -DCMAKE_TOOLCHAIN_FILE=/tmp/aarch64-toolchain.cmake \
  -DCMAKE_BUILD_TYPE=Release -DNOX11=ON -DEGL_WRAPPER=ON
cmake --build build-aarch64 -j4
aarch64-linux-gnu-strip lib/libGL.so.1 lib/libEGL.so.1   # en la copia del paquete
```

En el lanzador se sigue la convención PortMaster: se carga
`$controlfolder/libgl_${CFW_NAME}.txt` (o `libgl_default.txt`) desde la
carpeta del juego, que decide si hace falta gl4es y añade
`gl4es.aarch64/` al `LD_LIBRARY_PATH`; si gl4es está en uso se exportan
`SDL_VIDEO_GL_DRIVER`/`SDL_VIDEO_EGL_DRIVER` apuntando a las librerías
incluidas. Si el render sale negro en algún firmware, el lanzador lleva
comentadas las variables `LIBGL_FB=1` / `LIBGL_ES=2` para probar.

## 7. Traducción de menús al español

AssaultCube no trae español, pero los menús son CubeScript en texto plano.
Se tradujeron solo las etiquetas visibles de `config/menus.cfg`,
`menus_multiplayer.cfg`, `menus_bot.cfg`, `menus_settings.cfg` y
`menus_voicecom.cfg` (~570 etiquetas): nunca nombres de menú
(`newmenu`/`showmenu`), comandos, variables ni mapas. Verificado: mismo
número de líneas y mismos destinos `showmenu` que los originales, que se
conservan en `config/en/` para poder volver. `menus_edit.cfg`,
`menus_licenses.cfg` y `menus_auth.cfg` quedan en inglés (en
`config-es/` van incluidos tal cual, para que el conjunto sea el del
paquete), igual que los
mensajes del HUD metidos en el código C++ y algunos títulos de submenú
(el nombre del menú hace de título en CubeScript).

## 8. Portada y captura

Convención PortMaster: `screenshot.png` obligatorio, exactamente 640x480,
en la raíz del paquete; `cover.png` opcional también en la raíz, y
`gameinfo.xml` apunta a `./assaultcube/cover.png` para EmulationStation.
Aquí van las dos, 640x480:

- `screenshot.png`: vista del mapa ac_desert
  (`packages/maps/official/preview/ac_desert.jpg`, 320x240) escalada con
  ffmpeg a 640x480. Es un sustituto hasta tener captura real en consola.
- `cover.png` (raíz y `assaultcube/`): esa misma vista oscurecida con el
  logo oficial de `packages/misc/startscreen.png` recortado (sin el
  «LOADING...»), negro hecho transparente con colorkey y superpuesto.

```bash
ffmpeg -i ac-src/packages/maps/official/preview/ac_desert.jpg \
  -vf scale=640:480:flags=lanczos port/screenshot.png
ffmpeg -i ac-src/packages/maps/official/preview/ac_desert.jpg \
  -i ac-src/packages/misc/startscreen.png -filter_complex \
  "[0:v]scale=640:480:flags=lanczos,eq=brightness=-0.18:saturation=0.9[bg];\
   [1:v]crop=1024:435:0:100,colorkey=0x000000:0.12:0.08,scale=620:-1:flags=lanczos[logo];\
   [bg][logo]overlay=10:36" port/cover.png
```

## 9. Paquete PortMaster

```
port/
├── port.json            (arch aarch64, reqs analog_2, porter Smok)
├── README.md
├── screenshot.png       (640x480)
├── cover.png            (640x480)
├── gameinfo.xml
├── AssaultCube.sh       (lanzador)
└── assaultcube/
    ├── assaultcube.aarch64   (cliente)
    ├── ac_server.aarch64     (servidor dedicado)
    ├── assaultcube.gptk      (mapeo twin-stick)
    ├── cover.png
    ├── gl4es.aarch64/        (libGL.so.1, libEGL.so.1)
    ├── libs.aarch64/         (vacío; por si hay que añadir librerías)
    ├── licenses/
    ├── packages/  config/ (+ config/en/)  bot/  mods/  screenshots/
    └── conf/                 (se crea al arrancar: config y guardados)
```

El lanzador sigue la plantilla PortMaster (controlfolder, `control.txt`,
`mod_${CFW_NAME}.txt`, `get_controls`, `libs.${DEVICE_ARCH}`,
`SDL_GAMECONTROLLERCONFIG`, libgl, `$GPTOKEYB`, `pm_platform_helper`,
`pm_finish`) con dos defensas aprendidas del port anterior:

- `$directory` puede venir relativo en Knulli (`userdata/roms`): se
  normaliza a ruta absoluta y además se prueban varias ubicaciones
  candidatas (relativa al propio `.sh`, `/userdata/...`, `/roms/...`),
  aceptando el binario directo en `ports/assaultcube/` (así lo deja
  PortMaster al aplanar la carpeta) o anidado un nivel.
- El log (`assaultcube/log.txt`) se abre antes de cualquier salida
  anticipada, con rutas probadas, entorno gráfico y `ldd` del binario.

El juego se arranca con `--home="$GAMEDIR/conf" --init` para que
configuración y guardados vivan dentro del port, en la tarjeta.

Mapeo gptokeyb (`assaultcube.gptk`): stick izquierdo WASD, stick derecho
ratón (apuntar), RT disparar, LT fuego alternativo, A saltar, B agacharse,
X recargar, Y arma anterior, L1 granada rápida, R1 arma secundaria,
Start menú (Esc), Select marcador (Tab), cruceta para menús.
`mouse_scale = 6144` (menor = mira más rápida), ajustable.

## 10. Verificación local y pendiente en hardware (histórico, v1)

Verificado aquí: compilación nativa y aarch64 limpias, `file`/`readelf`
del binario (ARM aarch64, sin X11), gl4es aarch64, traducción sin tocar
nombres de menú, estructura del paquete y zip íntegro (ver informe).

Solo el hardware real puede probar: que gl4es renderice bien en la
Mali-G31 (sin pantalla negra ni artefactos), audio OpenAL, tacto de los
controles twin-stick y navegación de menús con cursor, rendimiento a
640x480 y en 16:9, que el firmware traiga SDL2_image/OpenAL/libvorbisfile
y glibc ≥ 2.38, guardado de configuración entre sesiones, y el online
por Wi-Fi contra el servidor maestro `ms.cubers.net`.

## 11. Corrupción del mundo 3D en RG40XX H y fix-v7 (2026-12-11)

En la primera prueba real (Knulli, Mali-G31) el juego arrancaba y menús/HUD
se veían estables, pero el mundo 3D salía corrupto: paredes transparentes,
texturas estiradas, geometría que parpadeaba y temblaba. Se descartaron en
consola `LIBGL_FB=1`, `LIBGL_FB=2`, `LIBGL_ES=1/2`, vsync + `maxfps 60`,
`depthbits 24` + `stencilbits 8`, `LIBGL_BATCH=1`, `LIBGL_NOVAOCACHE=1` y
`LIBGL_USEVBO=0`.

La causa está en gl4es, no en la Mali. AssaultCube dibuja el mundo con
`glMultiDrawArrays` porque gl4es anuncia `GL_EXT_multi_draw_arrays`, y con
`mergestrips=1` muchos strips de 4 vértices se convierten en `GL_QUADS`.
Al convertir esos quads a triángulos, `src/gl/drawing.c` generaba los índices
con este bucle:

```c
for (int k=0, j=indfirst; k+3<indcnt; k+=4, k+=4) { /* j nunca avanza */ }
```

El segundo incremento debía ser `j+=4`, como en la ruta correcta de
`glDrawArrays`. Tal como estaba, todos los quads apuntaban a los mismos
cuatro vértices y parte del buffer de índices quedaba sin inicializar: de ahí
paredes ausentes, triángulos aleatorios y parpadeo, mientras menús y HUD
(que usan `glBegin/glEnd`) se veían bien.

Fix aplicado localmente en
`patches/0002-gl4es-multidraw-quads-index.patch` y gl4es recompilado para
aarch64 con los mismos flags (`NOX11=ON`, `EGL_WRAPPER=ON`). La prueba
`fix-v7/` contiene:

- `AssaultCube.sh`: lanzador limpio, sin los experimentos acumulados
  (`LIBGL_FB`, `LIBGL_BATCH`, `LIBGL_NOVAOCACHE`, `LIBGL_USEVBO` fuera),
  con `LIBGL_ES=1`, banner de gl4es visible en el log para confirmar el
  backend, y `mergestrips 0` forzado en `conf/config/init.cfg`. Esto último
  evita además otro límite: la conversión de quads usa índices de 16 bits,
  que podrían desbordar en mapas con más de 65.535 vértices de mundo.
- `gl4es.aarch64/libGL.so.1`: gl4es recompilado con el parche.
- `gl4es.aarch64/libEGL.so.1`: sin cambios, se incluye para copiar la
  carpeta completa.
- `AssaultCube-fallback.sh`: igual, pero con `ati_mda_bug 1`, que obliga al
  juego a usar `glDrawArrays` por strip en vez de `glMultiDrawArrays`.

Destinos en la consola: `AssaultCube.sh` va a `/userdata/roms/ports/` y las
dos librerías a `/userdata/roms/ports/assaultcube/gl4es.aarch64/`
(sustituyendo las anteriores; conviene guardar copia de las viejas).

Pendiente entonces de confirmar en hardware (confirmado después, §12): si el mundo se ve sólido con fix-v7,
queda cerrado y hay que meter librería y lanzador en el paquete. Si sigue
corrupto, probar el lanzador fallback y enviar el `log.txt` (ahora incluye el
banner de gl4es con el backend GLES usado). Si sale pantalla negra o no
arranca, volver a las librerías anteriores y enviar también el log.

Nota de investigación (2026-12-11): no se encontró un port público de
AssaultCube/Sauerbraten en PortMaster con lanzador reutilizable. En ports
conocidos hay dos patrones contradictorios en Knulli: Quakespasm evita forzar
`SDL_VIDEO_GL_DRIVER`/`SDL_VIDEO_EGL_DRIVER` en KNULLI, mientras la plantilla
PortMaster y The Citadel sí apuntan ambos a la pareja gl4es incluida. Si
fix-v7 y el fallback no arreglan el mundo, el siguiente A/B es probar el
patrón Quakespasm (no forzar drivers SDL en Knulli) y revisar el contenido
real de `libgl_knulli.txt` en la consola. En ROCKNIX/H700, Panfrost ofrece
OpenGL nativo, así que allí conviene probar sin gl4es. Aparte del render,
AssaultCube usa lectura del depth buffer para puntería/coordenadas, algo que
GLES/gl4es no soporta bien; puede requerir un parche de juego separado aunque
la geometría se vea sólida.

## 12. Registro de impactos y paquete v3 (2026-12-11)

Con el mundo ya sólido (sección 11), en la RG40XX H los disparos a bots no
registraban: ni sonido de impacto ni bajas, apuntando bien y contra el
equipo contrario. Causa: `readdepth()` en `source/src/rendergl.cpp`
calculaba el objetivo de la mira (`worldpos`) leyendo el buffer de
profundidad con `glReadPixels(..., GL_DEPTH_COMPONENT, GL_FLOAT, ...)`.
GLES no tiene lectura de profundidad y gl4es no la emula de forma fiable en
la Mali, así que `worldpos` salía mal y los disparos fallaban. El propio
comentario upstream ya avisaba de que un `glReadPixels` incorrecto hace
"shooting and such impossible".

Parche `patches/0003-readdepth-cpu-ray.patch`: `readdepth()` ya no lee
profundidad; lanza un rayo en CPU desde la cámara en la dirección de vista
(`camdir`, de la matriz modelview en `readmatrices()`) y lo acorta con
`intersectgeometry()` hasta el primer contacto con el mapa, igual que hacía
el código original tras obtener el punto. `cursordepth` queda a 0.9 (solo
se comprueba en modo edición). Sin entidades en el rayo, como antes: los
impactos a jugadores los resuelve `raydamage()` contra `worldpos`.

Recompilación aarch64 con el entorno de la sección 5 (la VM se había
reiniciado: se recreó el multiarch arm64 con el proxy por línea de comandos
y se reinstaló `libsdl2-dev:arm64` y compañía; ENet reconfigurado para
aarch64). Cliente y servidor dedicados recompilados y strippeados; el
servidor no necesitaba el parche pero salió de la misma pasada.

Paquete `assaultcube-portmaster-v3.zip`: binario nuevo, lanzador fix-v9
(optimizaciones de rendimiento: sin luces dinámicas ni reflejos de agua,
`texreduce 1`, detalle lejano menor, profundidad 16 bits, gobernador de
rendimiento CPU/GPU, `LIBGL_BATCH`/`LIBGL_NOERROR`/`LIBGL_FASTMATH`, FOV 85),
`assaultcube.gptk` con `mouse_scale 2560`, gl4es parcheado de la sección 11,
menús en español y portada. Atribución pública: **Smok** en README,
`port.json` (porter) y lanzador; sin el nombre real en ningún archivo del
paquete. Verificado: 2.360 entradas, `testzip` limpio, 48.451.797 bytes,
SHA-256 `374df6a62dca54267f48b2064e7156a7422f131502aa7adcd2857143dd56b94e`,
binario ELF ARM aarch64 stripped sin X11, `bash -n` del lanzador correcto.

Pendiente entonces de confirmación en hardware (confirmado: v3 100 % jugable): que los disparos a bots registren
(sonido de impacto y bajas), fps con los ajustes fix-v9 según número de
bots, y el online. La fuente del menú sigue pequeña en 4:3 y el segfault
de gl4es al salir tras guardar config sigue abierto.

## 13. Fuente del menú ×1,5 y paquete v4 (2026-12-12)

La v3 quedó confirmada en hardware (100 % jugable, bots incluidos) y
compartida con amigos; la v4 es la build con la fuente del
menú más grande, pedida el 2026-12-11. Análisis previo en `FUENTE-MENU.md`.

Parche `patches/0004-menufontscale.patch` (sobre `source/src/menus.cpp`,
con 0001+0003 ya aplicados): nueva variable persistente
`menufontscale` (100-200, defecto 150). En `rendermenu()` se estrecha la
proyección ortográfica alrededor del centro de pantalla
(`glOrtho(VIRTW-VIRTW/s, VIRTW+VIRTW/s, VIRTH+VIRTH/s, VIRTH-VIRTH/s, -1, 1)`
con `s = menufontscale/100`) antes de dibujar el menú y se restaura la de
`2*VIRTW × 2*VIRTH` al salir, así que solo crece el menú (de ~8,5 px a
~13 px en 640x480) y el HUD y la partida no se tocan. El menú de marcador
(`scoremenu`) conserva la proyección original: su tabla es ancha y se
recortaría. No hay cursor absoluto que remapear: la navegación del menú es
por teclas (cruceta/gptokeyb, RT como clic) y el movimiento del ratón solo
gira la cámara (`SDL_MOUSEMOTION` relativo en `main.cpp`). La paginación se
calcula según la escala en los dos sitios que la usan (navegación en
`menukey()` y dibujo en `gmenu::render()`, vía `menupagesize()`): a ×1,5
una página llena pasa de 34 a unas 22-26 ítems según cabecera/pie, para que
quepa en los 2400 unidades visibles de alto. El lanzador fuerza
`menufontscale 150` en `init.cfg` como el resto de ajustes; para afinar
(125 si se pasa, 100 = original) se edita la línea `for kv in ...` de
`AssaultCube.sh`.

Recompilación: la VM había perdido el multiarch y el apt del sistema estaba
ocupado con su replay; se usó el wrapper aislado de Endless Sky
(`~/workspace/endless-sky/apt.sh`, listas/caché en workspace) para instalar
`g++-aarch64-linux-gnu` y las dev arm64 de OpenAL/vorbis/Mesa/zlib. La
cadena `libsdl2-dev:arm64` no instala (glib/ibus, como ya pasó en Endless
Sky), así que SDL2/SDL2_image arm64 van extraídos a `sysroot-arm64/` con
`apt.sh download` + `dpkg-deb -x`, añadiendo sus includes
(`usr/include`, `usr/include/aarch64-linux-gnu`, `usr/include/SDL2`) y
`-Wl,--allow-shlib-undefined` al enlazar (dependencias transitivas de SDL
no instaladas; en la consola las pone el firmware). Mismos flags
`-O2 -DAC_NO_X11`, ENet aarch64 ya configurado de la v3, cliente strippeado.
Las librerías gl4es parcheadas de la v3 van sin cambios (mismos SHA-256) y
el servidor dedicado sigue siendo el de la v3.

Paquete `assaultcube-portmaster-v4.zip`: binario nuevo, lanzador fix-v9 +
`menufontscale 150`, `assaultcube.gptk` con `mouse_scale 2560`, gl4es
parcheado, menús en español y portada. README actualizado a v4 con la nota
de la fuente y cómo afinarla. Atribución pública: **Smok**; sin el nombre
real en README/port.json/gameinfo.xml/lanzador/gptk (grep limpio).
Verificado: 2.360 entradas, `testzip` limpio, 48.452.684 bytes,
SHA-256 `5a3d767c4227066b99c4a7341daaccfbc07e7a265730e94a780a0e8e99ea6611`,
binario ELF ARM aarch64 stripped sin X11 (NEEDED idénticos a la v3),
`menufontscale` presente en el binario, bits de ejecución preservados,
`bash -n` del lanzador correcto.

Confirmado en hardware el mismo día: la fuente ×1,5 se ve mejor y la v4
quedó como versión actual, compartida por Telegram y con repo y release
v4 en GitHub (notas y huellas; el zip jugable no va en el repo por la
licencia de assets).

## 14. Estado confirmado y pendientes reales

- ✅ v4 jugable en RG40XX H/Knulli: bots registrando impactos, menús
  principales en español (~570 etiquetas; editor, licencias,
  autenticación, algunos títulos y parte del HUD en inglés), fuente del
  menú ×1,5, hasta 60 fps según bots (35-40 con muchos).
- 🌐 Online por Wi-Fi sin probar en hardware: el cliente es el completo
  y el servidor maestro responde, pero no hay prueba real desde la
  consola. No darlo por funcionando hasta probarlo.
- 🐛 Segfault de gl4es al salir, no bloqueante (la configuración se
  guarda antes), sin cazar todavía.
- Otros dispositivos/firmwares sin probar. En ROCKNIX/H700, Panfrost
  ofrece OpenGL nativo y convendría probar sin gl4es.
- `port.json` lleva `version: 4` fijo: es la versión del esquema de
  PortMaster (máximo 4), no la del paquete; la versión del paquete va
  en el nombre del zip. Subirlo hace que el autoinstall rechace el zip
  sin extraer nada (lección de Hedgewars v3.1/v5/v6).
- La receta SDL de este lanzador (depth 16, stencil 0, sin pedir perfil
  ni versión de contexto, gl4es parcheado) se reutilizó después en
  Hedgewars y resolvió el arranque de OpenArena en la misma Mali-G31.
