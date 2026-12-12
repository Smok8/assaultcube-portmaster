# AssaultCube para PortMaster: cómo se hizo y dónde afinar

Port personal de aprendizaje, firmado como **Smok**. Probado en Anbernic
RG40XX H (Allwinner H700, Mali-G31, 1 GB RAM) con Knulli. Paquete actual:
`assaultcube-portmaster-v3.zip`. El registro técnico completo de la
compilación está en `BUILD.md`; esto es la guía práctica.

## Cómo se hizo, en resumen

1. **Código fuente**: AssaultCube es C++ con SDL2, OpenGL de escritorio
   (función fija), OpenAL y ENet. Se clonó el repositorio oficial y se
   compiló primero nativo x86_64 para validar que el código funcionaba.
2. **Cross-compilación aarch64**: en una VM Ubuntu 24.04 x86_64 con
   multiarch (`dpkg --add-architecture arm64`), compilador
   `aarch64-linux-gnu-g++` y librerías de desarrollo arm64 (SDL2,
   SDL2_image, OpenAL, vorbis, ogg, zlib). ENet viene en el propio código.
3. **Parche sin X11** (`patches/0001-no-x11.patch`): el juego solo usa X11
   para capturar el ratón, y en Knulli no hay servidor X (es KMSDRM). Se
   protege ese código con `-DAC_NO_X11` y el binario ya no depende de libX11.
4. **gl4es**: la Mali-G31 no tiene OpenGL de escritorio, solo GLES. Se
   compiló gl4es desde fuente (sin X11, con wrapper EGL) y se incluye en el
   paquete como `gl4es.aarch64/libGL.so.1` + `libEGL.so.1`. El lanzador
   apunta SDL a esas librerías con `SDL_VIDEO_GL_DRIVER` y
   `SDL_VIDEO_EGL_DRIVER`.
5. **Controles twin-stick**: el juego no tiene soporte de mando, así que se
   usa gptokeyb: el stick derecho mueve un ratón virtual para apuntar y los
   botones se traducen a teclas. Todo eso vive en `assaultcube.gptk`.
6. **Menús en español**: los menús son texto plano CubeScript en
   `config/menus*.cfg`. Se tradujeron unas 570 etiquetas; los originales en
   inglés quedan en `config/en/` por si quieres volver. Algunos mensajes
   dentro de la partida están en el código C++ y siguen en inglés.
7. **Portada**: `cover.png` 640x480 hecha con el logo oficial sobre una
   vista del mapa ac_desert.

## Los tres bugs que hubo que cazar

1. **El mundo 3D se veía corrupto** (paredes transparentes, texturas
   estiradas) pero los menús y el HUD se veían bien. Causa: un bug de gl4es
   al convertir `GL_QUADS` dentro de `glMultiDrawArrays`: el bucle
   incrementaba el índice dos veces y la base de vértices nunca avanzaba, así
   que todos los quads apuntaban a los mismos 4 vértices. Los menús usan
   `glBegin/glEnd` y por eso se salvaban. Arreglo:
   `patches/0002-gl4es-multidraw-quads-index.patch` y gl4es recompilado.
2. **No se podía matar a los bots**: para saber a dónde apuntas, el juego
   lee el buffer de profundidad con `glReadPixels(GL_DEPTH_COMPONENT)`, algo
   que GLES/gl4es no devuelve de forma fiable. El punto de mira calculado no
   era el de la pantalla y los disparos iban a otro sitio. Arreglo:
   `patches/0003-readdepth-cpu-ray.patch`, que calcula el objetivo con un
   rayo en CPU desde la cámara (`camdir` + `intersectgeometry`).
3. **Rendimiento**: de 18-20 fps a tocar 60 (35-40 con muchos bots) solo con
   configuración, sin bajar resolución. Ver la sección de afinado.

## Dónde tocar para afinar

En la consola, el port vive en `/userdata/roms/ports/assaultcube/` y el
lanzador en `/userdata/roms/ports/AssaultCube.sh`.

### Rendimiento y gráfica: `AssaultCube.sh`

El lanzador hace dos cosas que puedes ajustar:

- **Variables de gl4es** (bloque `LIBGL_*`): ahora mismo
  `LIBGL_ES=1` (backend GLES 1.1, el adecuado para este juego),
  `LIBGL_VSYNC=1`, `LIBGL_BATCH=1` (fusiona dibujados pequeños),
  `LIBGL_NOERROR=1` (salta comprobaciones de error) y `LIBGL_FASTMATH=1`.
  También pide el gobernador de rendimiento de CPU/GPU mientras juegas.
- **Ajustes del juego** que fuerza en `conf/config/init.cfg` en cada
  arranque (bucle `for kv in ...`): `vsync 1`, `maxfps 60`,
  `depthbits 16`, `stencilbits 0`, `dynlight 0` (sin luces/sombras
  dinámicas), `waterreflect 0`, `texreduce 1` (texturas a mitad),
  `minlod 25` (detalle lejano reducido) y `fov 85`.

Ojo: como el lanzador reescribe esas líneas en cada arranque, si cambias
esos valores dentro del menú de ajustes del juego, volverán a los del
lanzador al reiniciar. Para cambiarlos de forma permanente, edita el `.sh`.

Si aún quieres más fps, en orden de coste visual:

- `texreduce 2`: texturas a un cuarto, se nota algo más el desenfoque.
- Menos bots: cada bot piensa en la CPU, es lo que más pesa en las caídas.
- Resolución interna 512x384: el empujón grande, a cambio de nitidez.

### Controles y sensibilidad: `assaultcube/assaultcube.gptk`

- `mouse_scale = 2560`: velocidad de la mira con el stick derecho.
  **Menor número = mira más rápida.** Es el ajuste principal si la mira va
  lenta o nerviosa. También hay sensibilidad dentro del juego en Ajustes.
- El resto del archivo mapea cada botón a una tecla (A saltar, RT disparar,
  etc.). Si quieres cambiar un botón, se cambia ahí.

En los menús, el stick derecho mueve el cursor y RT hace clic; la A no
selecciona.

### Ajustes del juego: `assaultcube/conf/config/`

- `init.cfg`: lo que fuerza el lanzador (ver arriba).
- `saved.cfg`: lo que guarda el juego al salir (nombre, sensibilidad,
  ajustes que no fuerce el lanzador). Si algo se tuerce, borrarlo devuelve
  los valores por defecto.
- `autoexec.cfg`: si lo creas, el juego lo ejecuta al arrancar. Útil para
  tus propios ajustes sin tocar el lanzador, por ejemplo `hitsound 1`.

### Textos: `assaultcube/config/`

- `menus*.cfg`: menús en español. Son texto plano; puedes corregir o
  ampliar traducciones ahí mismo. Los originales están en `config/en/`.
- La fuente del menú es un bitmap que escala con la resolución; no hay
  ajuste de tamaño, haría falta parche de código.

### Si algo falla: `assaultcube/log.txt`

El lanzador escribe ahí todo: rutas, librerías que faltan (`ldd`), el
banner de gl4es que confirma qué backend GLES se activó, el gobernador de
CPU y la salida del juego. Es el primer sitio donde mirar y el archivo que
pedir a quien pruebe el port en otra consola.

## Recompilar

El detalle paso a paso (entorno multiarch, proxy de apt, flags exactos,
cómo se empaqueta) está en `BUILD.md`, secciones 2, 5, 6 y 9. Los tres
parches están en `patches/`. Resumen: aplicar 0001 al código del juego,
compilar con `aarch64-linux-gnu-g++ -O2 -DAC_NO_X11`, aplicar 0002 a
gl4es y compilarlo sin X11 con wrapper EGL, aplicar 0003 al juego antes de
compilar el cliente, y montar el zip con la estructura de `port/`
(`port.json`, `AssaultCube.sh`, `assaultcube/` con binario, gptk, gl4es,
config, packages y cover).

## Licencia, para compartir

El motor es libre (zlib), pero los assets (mapas, texturas, sonidos) solo
se pueden compartir dentro del paquete oficial sin modificar. Para uso
personal y pruebas entre amigos está bien; una publicación oficial en el
catálogo de PortMaster exigiría descargar los datos oficiales al instalar.
