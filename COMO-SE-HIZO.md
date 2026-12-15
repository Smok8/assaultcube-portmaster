# 🛠️ Cómo se hizo AssaultCube para PortMaster

Port personal de aprendizaje, firmado como **Smok**. Probado en
Anbernic RG40XX H (Allwinner H700, Mali-G31, 1 GB RAM, 640×480) con
Knulli. Paquete actual: `assaultcube-portmaster-v4.zip`, confirmado en
hardware (100 % jugable contra bots, menús en español, fuente del
menú ×1,5 legible).

Este documento cuenta el port de principio a fin: qué se compiló, qué
parches lleva y por qué, cómo se mapeó el mando, cómo se empaquetó y
qué probó cada capa. El diario técnico con los comandos exactos, en
orden cronológico, es [`BUILD.md`](BUILD.md); aquí está la versión
ordenada y reproducible. Al final, dónde tocar para afinar sin
recompilar.

## 🎮 Qué es AssaultCube (y qué no es)

AssaultCube 1.3.0.2 es un FPS libre sobre el motor Cube (C++, SDL2,
OpenGL de escritorio de función fija, OpenAL, ENet). Mapas pequeños,
partidas rápidas, bots offline y multijugador online. Web oficial:
https://assault.cubers.net

Lo que **no** trae, y condiciona todo el port:

- **Sin soporte de mando**: no hay código SDL_Joystick ni
  SDL_GameController en el fuente. El twin-stick se resuelve fuera
  del juego, con gptokeyb traduciendo mando a teclado/ratón.
- **Sin español**: los menús son CubeScript en texto plano, así que
  la traducción es editar archivos `.cfg`, no tocar código.
- **OpenGL de escritorio**: la Mali-G31 solo ofrece GLES. Hace falta
  gl4es (OpenGL sobre GLES) incluido en el paquete.
- **Assets con licencia restringida**: el motor es libre (tipo zlib),
  pero mapas/texturas/sonidos solo se pueden compartir dentro del
  paquete oficial sin modificar. Por eso este repo lleva parches,
  traducción y documentación, y **no** el zip jugable ni los assets.
  Una publicación oficial en PortMaster exigiría descargar los datos
  oficiales al instalar.

Antes de compilar se comprobó que no existía un port público de
AssaultCube en PortMaster con lanzador reutilizable; se hizo desde
cero.

## 🔍 Fuentes y versiones exactas

```bash
git clone --depth 1 https://github.com/assaultcube/AC.git ac-src   # v1.3.0.2
git clone --depth 1 https://github.com/ptitSeb/gl4es.git gl4es-src # c32ca4a
```

- Juego: AssaultCube **1.3.0.2** (rama oficial, shallow clone).
- gl4es: commit `c32ca4a`, compilado sin X11 y con wrapper EGL.
- ENet: el incluido en `source/enet`, configurado aparte para
  aarch64 (estático).
- Librerías del sistema (SDL2, SDL2_image, OpenAL, libvorbisfile,
  zlib): las pone el firmware en la consola, práctica habitual en
  PortMaster. Empaquetar las de Ubuntu arrastraría cadenas
  png/jpeg/tiff/webp y podría tapar librerías del sistema. El
  lanzador escribe la salida de `ldd` en el log para diagnosticar
  cualquier librería ausente en el primer arranque.

## 🔧 Compilación: primero nativo, luego cruzado

### Entorno

VM Ubuntu 24.04 x86_64 con multiarch:

```bash
dpkg --add-architecture arm64
# amd64 desde archive.ubuntu.com, arm64 desde ports.ubuntu.com (noble*)
apt-get install -y gcc-aarch64-linux-gnu g++-aarch64-linux-gnu \
  libsdl2-dev libsdl2-image-dev libopenal-dev libvorbis-dev \
  libgl1-mesa-dev zlib1g-dev libx11-dev
apt-get install -y libsdl2-dev:arm64 libsdl2-image-dev:arm64 \
  libopenal-dev:arm64 libvorbis-dev:arm64 libgl1-mesa-dev:arm64 \
  zlib1g-dev:arm64 libx11-dev:arm64
```

Detalles que costaron tiempo y quedan en `BUILD.md` §2 y §13:

- `libsdl2-dev:amd64` y `:arm64` no coexisten (el segundo sustituye
  al primero): para la compilación nativa se extrajeron los `.deb`
  amd64 a un sysroot con `dpkg-deb -x`, sin instalarlos.
- En la pasada de la v4 la cadena `libsdl2-dev:arm64` no instalaba
  (glib/ibus): SDL2/SDL2_image arm64 fueron extraídos a
  `sysroot-arm64/` con `apt-get download` + `dpkg-deb -x`, añadiendo
  sus includes y `-Wl,--allow-shlib-undefined` al enlazar (las
  dependencias transitivas las pone el firmware en la consola).
- Se quitó `-ffast-math` de la rama g++ del Makefile: upstream avisa
  de cuelgues históricos con optimizaciones agresivas de g++;
  preferimos estabilidad a unos fps.

### Validación nativa x86_64

Antes de cruzar, cliente y servidor se compilaron nativos para
validar que el código funcionaba tal cual (comando completo en
`BUILD.md` §4). Dependencias del cliente: SDL2, SDL2_image, zlib,
libGL, OpenAL, libvorbisfile y las de C++.

### Cross-compilación aarch64

ENet se configura aparte para el destino (el Makefile lo haría para
el host) y luego el juego:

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

Resultado: ELF ARM aarch64, sin X11 (ver parche 0001). Símbolos
máximos requeridos: `GLIBC_2.38` (por los `__isoc23_*` de los
headers de Ubuntu noble) y `GLIBCXX_3.4` base. Knulli (Batocera 42)
y ROCKNIX actuales llevan glibc ≥ 2.38; si un firmware antiguo
fallara, el error saldría en el `log.txt` del lanzador y habría que
recompilar con un sysroot más viejo.

### gl4es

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
aarch64-linux-gnu-strip lib/libGL.so.1 lib/libEGL.so.1
```

Va en el paquete como `gl4es.aarch64/libGL.so.1` + `libEGL.so.1`
(solo dependen de libc/libm, glibc ≤ 2.34). En el lanzador se sigue
la convención PortMaster: se carga
`$controlfolder/libgl_${CFW_NAME}.txt` (o `libgl_default.txt`), que
decide si hace falta gl4es y añade `gl4es.aarch64/` al
`LD_LIBRARY_PATH`; si gl4es está en uso se exportan
`SDL_VIDEO_GL_DRIVER`/`SDL_VIDEO_EGL_DRIVER` apuntando a las
librerías incluidas.

## 🩹 Los cuatro parches

| Parche | Dónde | Qué arregla |
|---|---|---|
| `0001-no-x11` | juego, `main.cpp` | Sin servidor X en KMSDRM |
| `0002-gl4es-multidraw-quads-index` | gl4es, `drawing.c` | Mundo 3D corrupto |
| `0003-readdepth-cpu-ray` | juego, `rendergl.cpp` | No se podía matar a los bots |
| `0004-menufontscale` | juego, `menus.cpp` | Fuente del menú ilegible a 640×480 |

### 0001 — Sin X11

El único uso de X11 es un workaround opcional de captura del puntero
en `source/src/main.cpp`. En Knulli/ROCKNIX no hay servidor X (SDL
usa KMSDRM/mali), así que las tres guardas
`#ifdef SDL_VIDEO_DRIVER_X11` pasan a
`#if defined(SDL_VIDEO_DRIVER_X11) && !defined(AC_NO_X11)` y se
compila con `-DAC_NO_X11`. Resultado: el binario ya no enlaza
`libX11.so.6` y no cambia el comportamiento en KMSDRM.

### 0002 — El mundo 3D corrupto (bug de gl4es)

Primera prueba real en la RG40XX H: el juego arrancaba, menús y HUD
se veían estables, pero el mundo 3D salía corrupto (paredes
transparentes, texturas estiradas, geometría que parpadeaba). Se
descartaron en consola, uno a uno: `LIBGL_FB=1/2`, `LIBGL_ES=1/2`,
vsync + `maxfps 60`, `depthbits 24` + `stencilbits 8`,
`LIBGL_BATCH=1`, `LIBGL_NOVAOCACHE=1` y `LIBGL_USEVBO=0`. Ninguno
era la causa.

La causa está en gl4es, no en la Mali. AssaultCube dibuja el mundo
con `glMultiDrawArrays` (gl4es anuncia `GL_EXT_multi_draw_arrays`) y
con `mergestrips=1` muchos strips de 4 vértices se convierten en
`GL_QUADS`. Al convertir esos quads a triángulos, `src/gl/drawing.c`
generaba los índices con este bucle:

```c
for (int k=0, j=indfirst; k+3<indcnt; k+=4, k+=4) { /* j nunca avanza */ }
```

El segundo incremento debía ser `j+=4`, como en la ruta correcta de
`glDrawArrays`. Tal como estaba, todos los quads apuntaban a los
mismos cuatro vértices y parte del buffer de índices quedaba sin
inicializar: de ahí paredes ausentes, triángulos aleatorios y
parpadeo, mientras menús y HUD (que usan `glBegin/glEnd`) se veían
bien. El parche es una línea; gl4es se recompiló con los mismos
flags.

Defensa extra en el lanzador: `mergestrips 0` forzado en
`init.cfg`. Evita además otro límite: la conversión de quads usa
índices de 16 bits, que podrían desbordar en mapas con más de
65.535 vértices de mundo. Hubo también un lanzador fallback con
`ati_mda_bug 1` (obliga a `glDrawArrays` por strip); con el parche
no hizo falta.

Este arreglo de gl4es se reutilizó después en otros ports (por
ejemplo Hedgewars lleva el mismo gl4es parcheado), y la receta SDL
de este lanzador (depth 16, stencil 0, sin pedir perfil ni versión
de contexto) es la que luego resolvió el arranque de OpenArena en la
misma Mali.

### 0003 — No se podía matar a los bots

Con el mundo ya sólido, los disparos a bots no registraban: ni
sonido de impacto ni bajas, apuntando bien. Causa: `readdepth()` en
`source/src/rendergl.cpp` calculaba el objetivo de la mira
(`worldpos`) leyendo el buffer de profundidad con
`glReadPixels(..., GL_DEPTH_COMPONENT, GL_FLOAT, ...)`. GLES no
tiene lectura de profundidad y gl4es no la emula de forma fiable en
la Mali, así que `worldpos` salía mal y los disparos iban a otro
sitio. El propio comentario upstream ya avisaba de que un
`glReadPixels` incorrecto hace «shooting and such impossible».

El parche deja de leer profundidad: lanza un rayo en CPU desde la
cámara en la dirección de vista (`camdir`, de la matriz modelview en
`readmatrices()`) y lo acorta con `intersectgeometry()` hasta el
primer contacto con el mapa, igual que hacía el código original tras
obtener el punto. `cursordepth` queda a 0.9 (solo se comprueba en
modo edición). Sin entidades en el rayo, como antes: los impactos a
jugadores los resuelve `raydamage()` contra `worldpos`. Con esto la
v3 quedó 100 % jugable y se compartió con amigos.

### 0004 — Fuente del menú ×1,5 (v4)

A 640×480 la fuente del menú salía a ~8,5 px: la proyección HUD
mapea 2·VIRTH=3600 unidades virtuales sobre el alto del panel y no
hay ajuste de escala (en `fontchar()` el tamaño del glifo es a la
vez el recorte de textura y el tamaño dibujado). Análisis previo en
[`FUENTE-MENU.md`](FUENTE-MENU.md).

El parche añade la variable persistente `menufontscale` (100–200,
defecto 150). En `rendermenu()` se estrecha la proyección ortográfica
alrededor del centro de pantalla antes de dibujar el menú y se
restaura al salir, así que solo crece el menú (de ~8,5 px a ~13 px)
y el HUD y la partida no se tocan. El menú de marcador conserva la
proyección original: su tabla es ancha y se recortaría. No hay
cursor absoluto que remapear: la navegación es por teclas
(cruceta/gptokeyb, RT como clic) y el ratón solo gira la cámara
(movimiento relativo). La paginación se calcula según la escala en
los dos sitios que la usan (navegación y dibujo, vía
`menupagesize()`): a ×1,5 una página llena pasa de 34 a unas 22–26
ítems según cabecera/pie.

El lanzador fuerza `menufontscale 150` en `init.cfg`; para afinar
(125 si se pasa, 100 = original) se edita la línea `for kv in ...`
de `AssaultCube.sh`, sin recompilar. Confirmado en hardware: «ahora
sí se ve mejor».

## 🇪🇸 Menús en español

AssaultCube no trae español, pero los menús son CubeScript en texto
plano (`config/menus*.cfg`). Se tradujeron solo las etiquetas
visibles de `menus.cfg`, `menus_multiplayer.cfg`, `menus_bot.cfg`,
`menus_settings.cfg` y `menus_voicecom.cfg` (~570 etiquetas): nunca
nombres de menú (`newmenu`/`showmenu`), comandos, variables ni
mapas, porque tocarlos rompe la navegación. Verificado: mismo
número de líneas y mismos destinos `showmenu` que los originales,
que se conservan en `config/en/` dentro del paquete para poder
volver al inglés.

Quedan en inglés, a propósito o por límite del formato:

- `menus_edit.cfg` (editor de mapas), `menus_licenses.cfg` y
  `menus_auth.cfg`. En `config-es/` van incluidos tal cual, para que
  el conjunto sea el que lleva el paquete.
- Algunos títulos de submenú: el nombre del menú hace de título en
  CubeScript.
- Los mensajes del HUD metidos en el código C++.

Son texto plano: puedes corregir o ampliar traducciones en
`assaultcube/config/menus*.cfg` en la propia consola.

## 🎮 Controles: la cadena completa

El juego espera teclado y ratón; la cadena es:

```
mando → gptokeyb (assaultcube.gptk) → teclas/ratón virtuales → juego
```

Mapeo (`port/assaultcube.gptk` en este repo):

| Mando | Tecla/ratón | Acción |
|---|---|---|
| Stick izquierdo | WASD | Moverse |
| Stick derecho | Ratón | Apuntar / cursor en menús |
| RT | Clic izquierdo | Disparar / clic en menús |
| LT | Clic derecho | Fuego alternativo |
| A | Espacio | Saltar |
| B | Shift izquierdo | Agacharse |
| X | R | Recargar |
| Y | Q | Arma anterior |
| L1 | G | Granada rápida |
| R1 | 2 | Arma secundaria |
| Start | Esc | Menú |
| Select | Tab | Marcador |
| Cruceta | Flechas | Navegar menús |

- `mouse_scale = 2560` es la velocidad de la mira con el stick
  derecho: **menor número = mira más rápida**. Es el ajuste
  principal si la mira va lenta o nerviosa; también hay
  sensibilidad dentro del juego, en Ajustes. (En paquetes
  anteriores llegó a ser 6144: demasiado lenta en hardware.)
- `deadzone_triggers = 3000`, `mouse_delay = 10`.
- En los menús se elige con el cursor del stick derecho y RT; la A
  no selecciona. Es la consecuencia de mapear a ratón, y queda
  avisado en el README para que nadie se atasque en el primer menú.

## 🚀 El lanzador: defensivo por diseño

`AssaultCube.sh` sigue la plantilla PortMaster (controlfolder,
`control.txt`, `mod_${CFW_NAME}.txt`, `get_controls`,
`libs.${DEVICE_ARCH}`, `SDL_GAMECONTROLLERCONFIG`, libgl,
`$GPTOKEYB`, `pm_platform_helper`, `pm_finish`) con defensas
aprendidas en hardware:

- `$directory` puede venir relativo en Knulli (`userdata/roms`): se
  normaliza a ruta absoluta y se prueban varias ubicaciones
  candidatas (relativa al propio `.sh`, `/userdata/...`,
  `/roms/...`), aceptando el binario directo en
  `ports/assaultcube/` (así lo deja PortMaster al aplanar la
  carpeta al instalar) o anidado un nivel.
- El log (`assaultcube/log.txt`) se abre antes de cualquier salida
  anticipada, con rutas probadas, entorno gráfico, `ldd` del
  binario, banner de gl4es (confirma qué backend GLES se activó),
  gobernador de CPU y la salida del juego. Es el primer sitio donde
  mirar y el archivo que pedir a quien pruebe el port en otra
  consola.
- Variables de gl4es: `LIBGL_ES=1` (backend GLES 1.1, el adecuado
  para este juego), `LIBGL_VSYNC=1`, `LIBGL_BATCH=1` (fusiona
  dibujados pequeños), `LIBGL_NOERROR=1`, `LIBGL_FASTMATH=1`, y se
  limpian los experimentos de la fase de diagnóstico (`LIBGL_FB`,
  `LIBGL_NOVAOCACHE`, `LIBGL_USEVBO`…). También pide el gobernador
  de rendimiento de CPU/GPU mientras juegas.
- Ajustes del juego forzados en `conf/config/init.cfg` en cada
  arranque: `vsync 1`, `maxfps 60`, `depthbits 16`, `stencilbits 0`,
  `ati_mda_bug 0`, `mergestrips 0`, `dynlight 0` (sin luces/sombras
  dinámicas), `waterreflect 0`, `texreduce 1` (texturas a mitad),
  `minlod 25` (detalle lejano reducido), `fov 85` y
  `menufontscale 150`.

Ojo con lo último: como el lanzador reescribe esas líneas en cada
arranque, si cambias esos valores dentro del menú de ajustes del
juego, volverán a los del lanzador al reiniciar. Para cambiarlos de
forma permanente, edita el `.sh`.

El juego se arranca con `--home="$GAMEDIR/conf" --init` para que
configuración y guardados vivan dentro del port, en la tarjeta:
`conf/config/init.cfg` (lo forzado), `saved.cfg` (lo que guarda el
juego al salir; borrarlo devuelve los valores por defecto) y
`autoexec.cfg` si lo creas (tus ajustes, por ejemplo `hitsound 1`).

Con esos ajustes de rendimiento se pasó de 18–20 fps a tocar 60
(35–40 con muchos bots), sin bajar resolución. Si aún quieres más
fps, en orden de coste visual: `texreduce 2` (texturas a un cuarto),
menos bots (cada bot piensa en la CPU; es lo que más pesa en las
caídas) y resolución interna 512×384 (el empujón grande, a cambio
de nitidez).

## 🖼️ Portada y captura

Convención PortMaster: `screenshot.png` obligatorio, exactamente
640×480, en la raíz del paquete; `cover.png` opcional también en la
raíz, y `gameinfo.xml` apunta a `./assaultcube/cover.png` para
EmulationStation. Aquí van las dos, 640×480, hechas con material
oficial del juego:

- `screenshot.png`: vista del mapa ac_desert
  (`packages/maps/official/preview/ac_desert.jpg`, 320×240) escalada
  con ffmpeg a 640×480.
- `cover.png` (raíz y `assaultcube/`): esa misma vista oscurecida
  con el logo oficial de `packages/misc/startscreen.png` recortado
  (sin el «LOADING...»), negro hecho transparente con colorkey y
  superpuesto.

```bash
ffmpeg -i ac-src/packages/maps/official/preview/ac_desert.jpg \
  -vf scale=640:480:flags=lanczos port/screenshot.png
ffmpeg -i ac-src/packages/maps/official/preview/ac_desert.jpg \
  -i ac-src/packages/misc/startscreen.png -filter_complex \
  "[0:v]scale=640:480:flags=lanczos,eq=brightness=-0.18:saturation=0.9[bg];\
   [1:v]crop=1024:435:0:100,colorkey=0x000000:0.12:0.08,scale=620:-1:flags=lanczos[logo];\
   [bg][logo]overlay=10:36" port/cover.png
```

## 📦 Empaquetado

```
port/
├── port.json            (arch aarch64, reqs analog_2, porter Smok)
├── README.md
├── screenshot.png       (640×480)
├── cover.png            (640×480)
├── gameinfo.xml
├── AssaultCube.sh       (lanzador)
└── assaultcube/
    ├── assaultcube.aarch64   (cliente)
    ├── ac_server.aarch64     (servidor dedicado)
    ├── assaultcube.gptk      (mapeo twin-stick)
    ├── cover.png
    ├── gl4es.aarch64/        (libGL.so.1, libEGL.so.1)
    ├── licenses/
    ├── packages/  config/ (+ config/en/)  bot/  mods/  screenshots/
    └── conf/                 (se crea al arrancar: config y guardados)
```

`port.json` lleva `"version": 4` fijo: ese campo es la versión del
esquema de PortMaster (máximo 4), no la del paquete; la versión del
paquete va en el nombre del zip. Subirlo por paquete hace que el
autoinstall rechace el zip sin extraer nada (lección aprendida con
Hedgewars; ver su `BUILD.md`).

### Historia de versiones

| Versión | Qué cambió | Estado |
|---|---|---|
| v1 | Primer paquete (sin parches 0002/0003) | Mundo 3D corrupto en hardware |
| fix-v2…v9 | Iteraciones de lanzador/gl4es a base de logs | Diagnóstico |
| v2 | gl4es con parche 0002 | Mundo sólido; disparos sin registrar |
| v3 | Parche 0003 + ajustes de rendimiento | ✅ 100 % jugable, compartida |
| v4 | Parche 0004, fuente del menú ×1,5 | ✅ Confirmada, versión actual |

Huellas de la v4: 2.360 entradas, 48.452.684 bytes, SHA-256
`5a3d767c4227066b99c4a7341daaccfbc07e7a265730e94a780a0e8e99ea6611`,
MD5 `2f6da2d71bcd65828965dbacf943fac2`. (La v3: SHA-256
`374df6a62dca54267f48b2064e7156a7422f131502aa7adcd2857143dd56b94e`.)

## 🧪 Pruebas: qué probó cada capa y qué no

**En la VM de build** (antes de tocar hardware):

- Compilación nativa x86_64 y cruzada aarch64 limpias; `file` y
  `readelf` del binario (ELF ARM aarch64 stripped, sin X11, NEEDED
  esperados, glibc máxima 2.38).
- gl4es aarch64 con el parche 0002, solo depende de libc/libm.
- Traducción sin tocar nombres de menú ni destinos `showmenu`
  (mismo número de líneas que los originales).
- Paquete: estructura, `testzip` limpio, número de entradas, tamaño
  y huellas; `bash -n` del lanzador; bits de ejecución preservados;
  `menufontscale` presente en el binario de la v4; atribución
  pública solo como Smok (grep limpio en README, `port.json`,
  `gameinfo.xml`, lanzador y gptk).

**En hardware real** (RG40XX H, Knulli), iterando con logs:

- v1: arranca, menús/HUD bien, mundo corrupto → diagnóstico que
  llevó al parche 0002 (descartando variables de gl4es una a una).
- Con 0002: mundo sólido, pero disparos sin registrar → parche 0003.
- v3: confirmada 100 % jugable contra bots, hasta 60 fps según
  bots, y compartida con amigos por Telegram.
- v4: fuente ×1,5 confirmada legible («ahora sí se ve mejor»).

**Sin probar todavía**:

- 🌐 Online por Wi-Fi contra el servidor maestro `ms.cubers.net`
  (el cliente es el completo y el master responde, pero no hay
  prueba real desde la consola).
- Otros dispositivos y firmwares (16:9, ROCKNIX — donde Panfrost
  podría dar OpenGL nativo sin gl4es —, ArkOS).
- El segfault de gl4es al salir sigue abierto: no bloquea (la
  configuración se guarda antes), pero está sin cazar.
- Feedback de amigos en otras consolas.

## 🔁 Reproducir el paquete desde cero

1. Clona juego y gl4es en las versiones de arriba.
2. Prepara el entorno multiarch (o sysroots extraídos, ver
   `BUILD.md` §2/§13) y quita `-ffast-math` del Makefile.
3. Aplica al juego los parches 0001, 0003 y 0004; compila ENet
   aarch64 y luego cliente y servidor con los flags de arriba.
4. Aplica a gl4es el parche 0002 y compílalo sin X11 con wrapper
   EGL.
5. Monta la estructura `port/` con binarios strippeados, gl4es,
   `assaultcube.gptk`, lanzador, `port.json` (version 4 fijo),
   `gameinfo.xml`, portada y captura 640×480, menús de `config-es/`
   en `config/` y originales en `config/en/`, y los datos del juego
   de tu copia oficial.
6. Verifica: `testzip`, entradas, huellas, `bash -n`, `readelf` sin
   X11. Instala por autoinstall y prueba en hardware: menú en
   español y legible, partida contra bots registrando impactos,
   fps, salida limpia y `log.txt` sin errores de librerías.

## 📚 Fuentes y créditos

- AssaultCube, de Rabid Viper Productions y su comunidad:
  https://assault.cubers.net (motor tipo zlib; assets solo dentro
  del paquete oficial sin modificar).
- gl4es, de ptitSeb: OpenGL de escritorio sobre GLES.
- PortMaster y gptokeyb: el ecosistema que hace posible el mando.
- Port de aprendizaje de **Smok**, sin afiliación con el proyecto
  oficial. Diario técnico completo en [`BUILD.md`](BUILD.md).
