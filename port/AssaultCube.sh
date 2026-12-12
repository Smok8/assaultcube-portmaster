#!/bin/bash
# AssaultCube for PortMaster (personal learning port by Smok)
# Twin-stick via gptokeyb: left stick WASD, right stick mouse aim.
# Desktop OpenGL is provided by the bundled gl4es (libGL.so.1) on GLES devices.

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

# PortMaster environment ($directory, $DEVICE_ARCH, $GPTOKEYB, helpers...).
# Guarded so the script still runs (and logs) outside PortMaster.
if [ -f "$controlfolder/control.txt" ]; then
  source "$controlfolder/control.txt"
  [ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
  type get_controls >/dev/null 2>&1 && get_controls
fi
DEVICE_ARCH=${DEVICE_ARCH:-aarch64}
BINARY="assaultcube.${DEVICE_ARCH}"

# --- Locate the game directory defensively -----------------------------------
# Knulli hands launchers a relative $directory ("userdata/roms", no leading
# slash) and PortMaster flattens the "assaultcube" folder into ports/, so the
# binary normally sits directly in ports/assaultcube/. Manual installs may
# nest it one level deeper. Try every plausible location, in order.
SCRIPTDIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
CANDIDATES=""
[ -n "$directory" ] && CANDIDATES="$CANDIDATES /${directory#/}/ports/assaultcube"
[ -n "$SCRIPTDIR" ] && CANDIDATES="$CANDIDATES $SCRIPTDIR/assaultcube $SCRIPTDIR"
CANDIDATES="$CANDIDATES /userdata/roms/ports/assaultcube /roms/ports/assaultcube /storage/roms/ports/assaultcube"

GAMEDIR=""
for d in $CANDIDATES; do
  if [ -f "$d/$BINARY" ]; then GAMEDIR="$d"; break; fi
  if [ -f "$d/assaultcube/$BINARY" ]; then GAMEDIR="$d/assaultcube"; break; fi
done

# --- Open the log before any early exit --------------------------------------
if [ -n "$GAMEDIR" ]; then
  LOGFILE="$GAMEDIR/log.txt"
else
  LOGFILE="/tmp/assaultcube-log.txt"
fi
: > "$LOGFILE" 2>/dev/null || LOGFILE="/tmp/assaultcube-log.txt"
exec > >(tee "$LOGFILE") 2>&1

echo "=== AssaultCube PortMaster launcher ==="
echo "date: $(date)"
echo "script: $0"
echo "directory var: ${directory:-<unset>}  DEVICE_ARCH: $DEVICE_ARCH  CFW: ${CFW_NAME:-<unset>}"
echo "candidates:$CANDIDATES"
echo "GAMEDIR: ${GAMEDIR:-<not found>}"

if [ -z "$GAMEDIR" ]; then
  echo "ERROR: $BINARY not found in any candidate directory."
  echo "Install the zip through PortMaster (autoinstall) or copy the"
  echo "'assaultcube' folder next to AssaultCube.sh in ports/."
  exit 1
fi

cd "$GAMEDIR" || { echo "ERROR: cannot cd to $GAMEDIR"; exit 1; }
chmod +x "./$BINARY" ./ac_server.${DEVICE_ARCH} 2>/dev/null

# User config/saves live inside the port folder (survives reinstalls of the
# game data, stays on the SD card).
CONFDIR="$GAMEDIR/conf"
mkdir -p "$CONFDIR"

export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
[ -n "$sdl_controllerconfig" ] && export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"

# Desktop OpenGL via gl4es: the CFW's libgl file decides whether gl4es is
# needed and adds $GAMEDIR/gl4es.${DEVICE_ARCH} to LD_LIBRARY_PATH.
# It must be sourced from $GAMEDIR (we already cd'ed there).
if [ -f "${controlfolder}/libgl_${CFW_NAME}.txt" ]; then
  source "${controlfolder}/libgl_${CFW_NAME}.txt"
elif [ -f "${controlfolder}/libgl_default.txt" ]; then
  source "${controlfolder}/libgl_default.txt"
else
  # No PortMaster libgl helper: use bundled gl4es directly.
  export LD_LIBRARY_PATH="$GAMEDIR/gl4es.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
fi
if [[ ":$LD_LIBRARY_PATH:" == *":$GAMEDIR/gl4es.${DEVICE_ARCH}:"* ]]; then
  export SDL_VIDEO_GL_DRIVER="$GAMEDIR/gl4es.${DEVICE_ARCH}/libGL.so.1"
  export SDL_VIDEO_EGL_DRIVER="$GAMEDIR/gl4es.${DEVICE_ARCH}/libEGL.so.1"
  # Keep the gl4es banner in log.txt for this test: it proves which GLES
  # backend actually engaged (the game Driver string alone does not).
  export LIBGL_NOBANNER=0
  export LIBGL_VSYNC=1
  # AssaultCube is fixed-function OpenGL; use the GLES 1.1 backend.
  # The bundled libGL.so.1 in fix-v7 also fixes a gl4es bug in
  # glMultiDrawArrays(GL_QUADS): the quad index base never advanced,
  # producing see-through/flickering world geometry while HUD stayed fine.
  export LIBGL_ES=1
  # Performance (18-20 fps on RG40XX H, 2026-12-11): merge small draws and
  # skip glGetError checks to cut gl4es CPU overhead on the A53.
  export LIBGL_BATCH=1
  export LIBGL_NOERROR=1
  export LIBGL_FASTMATH=1
  # Do not inherit accumulated experiments from earlier launchers/firmware.
  unset LIBGL_FB LIBGL_NOVAOCACHE LIBGL_USEVBO LIBGL_GL LIBGL_VERSION
  echo "gl4es env: LIBGL_ES=$LIBGL_ES LIBGL_VSYNC=$LIBGL_VSYNC LIBGL_BATCH=$LIBGL_BATCH LIBGL_NOERROR=$LIBGL_NOERROR LIBGL_NOBANNER=$LIBGL_NOBANNER"
fi

# Force vsync + 60 fps cap in the game's own config. Defaults are vsync -1
# (system default, effectively off here) and maxfps 200, which on a 60 Hz
# panel means tearing/flicker. init.cfg is executed by the game at startup;
# set the lines idempotently without touching anything else.
# menufontscale enlarges only the menu (150 = x1.5, test in v4); edit the
# value below (100-200, e.g. 125 if too big, 100 = original) to tune it.
INITCFG="$CONFDIR/config/init.cfg"
mkdir -p "$CONFDIR/config"
touch "$INITCFG"
for kv in "vsync 1" "maxfps 60" "depthbits 16" "stencilbits 0" "ati_mda_bug 0" "mergestrips 0" "dynlight 0" "waterreflect 0" "texreduce 1" "minlod 25" "fov 85" "menufontscale 150"; do
  key="${kv%% *}"
  if grep -q "^$key " "$INITCFG"; then
    sed -i "s/^$key .*/$kv/" "$INITCFG"
  else
    echo "$kv" >> "$INITCFG"
  fi
done
echo "init.cfg vsync/maxfps: $(grep -E '^(vsync|maxfps|depthbits|stencilbits|ati_mda_bug|mergestrips) ' "$INITCFG" | tr '\n' ' ')"
echo "--- system GL libs (diagnostic) ---"
ls -la /usr/lib64/libGL* /usr/lib/libGL* /usr/lib64/libEGL* /usr/lib64/libGLES* 2>/dev/null
echo "SDL_VIDEODRIVER: ${SDL_VIDEODRIVER:-<unset>}"

echo "LD_LIBRARY_PATH: $LD_LIBRARY_PATH"
echo "SDL_VIDEO_GL_DRIVER: ${SDL_VIDEO_GL_DRIVER:-<unset>}"
echo "--- ldd $BINARY ---"
ldd "./$BINARY" 2>&1
echo "--- launching ---"

# Ask CPU/GPU for performance governor while playing (best effort; the
# firmware may reset it on exit). Helps frame drops with many bots.
for gov in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor /sys/class/devfreq/*/governor; do
  [ -w "$gov" ] && echo performance > "$gov" 2>/dev/null
done
echo "cpu governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || echo unknown)"

# Gamepad -> keyboard/mouse mapping (game has no native joystick support).
if [ -n "$GPTOKEYB" ]; then
  $GPTOKEYB "$BINARY" -c "$GAMEDIR/assaultcube.gptk" &
elif command -v gptokeyb >/dev/null 2>&1; then
  gptokeyb "$BINARY" -c "$GAMEDIR/assaultcube.gptk" &
else
  echo "WARNING: gptokeyb not found; gamepad will not work."
fi

type pm_platform_helper >/dev/null 2>&1 && pm_platform_helper "$GAMEDIR/$BINARY"

"./$BINARY" --home="$CONFDIR" --init "$@"
EXITCODE=$?
echo "AssaultCube exited with code $EXITCODE"

type pm_finish >/dev/null 2>&1 && pm_finish
exit $EXITCODE
