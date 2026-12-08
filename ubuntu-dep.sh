#!/bin/bash

sudo apt install build-essential \
  libgtk-3-dev libx11-dev libxt-dev \
  libxpm-dev libjpeg-dev libgif-dev libtiff-dev libpng-dev \
  libgnutls28-dev libncurses-dev libjansson-dev libxml2-dev librsvg2-dev \
  silversearcher-ag \
  # Qt6 xcb platform plugin libraries, required by EAF's PyQt6 on X11/XWayland
  libxcb-icccm4 libxcb-keysyms1 libxcb-xkb1 libxkbcommon-x11-0
