# AssaultCube: fuente del menú más grande — análisis y parche propuesto

Pedido de Smok el 2026-12-11 («se podría ampliar la fuente del menú»).
Estado: implementado el 2026-12-12 en el paquete v4 de prueba
(`assaultcube-portmaster-v4.zip`, parche `patches/0004-menufontscale.patch`),
a la espera de confirmación en hardware. La v3 compartida con amigos no se
toca. Detalle en la sección 13 de `BUILD.md`.

## Por qué se ve tan pequeña

- La interfaz se dibuja en coordenadas virtuales: `VIRTH = 1800`
  (`source/src/protos.h:714`) y el HUD/menú usa una proyección
  `glOrtho(0, VIRTW*2, VIRTH*2, 0, -1, 1)` (`source/src/renderhud.cpp:847`,
  y el menú se dibuja bajo esa proyección en `renderhud.cpp:974`),
  o sea 3600 unidades virtuales de alto mapeadas a los 480 px de la RG40XX H.
- La fuente por defecto tiene `defaulth = 64` (`config/font_default.cfg`,
  `FONTH` en `protos.h:715`), así que cada carácter ocupa
  64/3600 × 480 ≈ **8,5 px de alto** en pantalla. Por eso cuesta leerla.

## Por qué no basta un ajuste de config

En `fontchar` (`source/src/rendertext.cpp`, `fontchar()`), el ancho/alto de
cada carácter es a la vez el trozo de textura que se recorta y el tamaño al
que se dibuja. Escalar esos valores en el `.cfg` recortaría mal la textura.
Tampoco hay variable de escala de fuente en el juego. Hace falta parche.

## Parche propuesto (solo menú, sin tocar HUD ni partida)

1. Nueva variable `menufontscale` (porcentaje, 100–200, por defecto 150 en
   el port), para poder afinarla sin recompilar.
2. En `rendermenu()` (`source/src/menus.cpp:152`), antes de dibujar,
   cambiar la proyección a una ventana centrada y reducida:
   `glOrtho(VIRTW - VIRTW/s, VIRTW + VIRTW/s, VIRTH + VIRTH/s, VIRTH - VIRTH/s, -1, 1)`
   con `s = menufontscale/100`, y restaurar la de `2*VIRTW × 2*VIRTH` al salir.
   El menú ya se centra en `(VIRTW, VIRTH)`, así que queda centrado y
   ×1,5 más grande: la fuente pasa de ~8,5 px a ~13 px en la RG40XX H.
   No hay cursor absoluto que remapear: la selección va por cruceta/stick
   y movimiento relativo del ratón (`source/src/main.cpp`, SDL_MOUSEMOTION).
3. Paginación: hoy `MAXMENU = 34` ítems por página (`menus.cpp:142`) con
   paso `step = FONTH*5/4 = 80`; una página llena mide ~2720 + título,
   y con escala 1,5 solo se ven 3600/1,5 = 2400 unidades de alto: los
   menús largos (servidores, ajustes) se saldrían por arriba/abajo.
   Hay que calcular el tamaño de página según la escala en los dos sitios
   que lo usan (`menus.cpp:1160` navegación y `menus.cpp:1481` dibujo),
   p. ej. `pagesize = min(MAXMENU - hitems, (int)(2*VIRTH/s/step) - 4)`.
4. Ancho: a 640×480, `VIRTW = 2400`; con escala 1,5 se ven 3200 unidades
   de ancho. Un menú típico en español (texto + columna derecha
   `menurighttabwidth`) ronda 2200–2600, así que cabe; los ajustes con
   sliders son los que hay que mirar en hardware.

## Riesgos / qué probar en hardware

- Menús largos paginando bien y sin recorte (ajustes, lista de servidores).
- Que el fondo del menú (`renderbg`) y las flechas de página queden dentro.
- Escala 125 si 150 se pasa de ancho en algún menú; es solo cambiar la variable.

## Alternativa descartada

Bajar `VIRTH` de 1800 a 1200–1440 agrandaría *toda* la interfaz (HUD,
radar, consola) y con los mismos problemas de desbordamiento en más sitios.
El parche de solo-menú es más pequeño y reversible.
