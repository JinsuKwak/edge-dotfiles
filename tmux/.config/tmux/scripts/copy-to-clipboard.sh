#!/usr/bin/env sh

if [ -n "${WAYLAND_DISPLAY:-}" ] && command -v wl-copy >/dev/null 2>&1; then
  wl-copy
elif [ -n "${DISPLAY:-}" ] && command -v xclip >/dev/null 2>&1; then
  xclip -selection clipboard -in
elif [ -n "${DISPLAY:-}" ] && command -v xsel >/dev/null 2>&1; then
  xsel --clipboard --input
else
  cat >/dev/null
fi
