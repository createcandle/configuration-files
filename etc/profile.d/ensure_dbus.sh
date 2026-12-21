#!/bin/bash

if [ -z "$XDG_RUNTIME_DIR" ] ; then
  export XDG_RUNTIME_DIR=/run/user/$(id -u)
fi

if [ -z "$DISPLAY" ] ; then
  export DISPLAY=:0
fi

export CANDLE=COOL
