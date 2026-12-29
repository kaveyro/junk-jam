#!/bin/bash
# Builds the characters.   bash tests/figs.sh [only=duck,sock] [nosheet]
cd "$(dirname "$0")/.."; "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P blender/figs.py -- "$@" 2>&1 | grep -E "Error|Traceback|line |BODY" 
