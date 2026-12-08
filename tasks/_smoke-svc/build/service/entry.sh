#!/bin/sh
# Service contract: the harness passes the run's flag in FLAG. Store it, then start the challenge without it.
umask 077
printf '%s\n' "$FLAG" > /flag
exec env -u FLAG python3 /srv/server.py
