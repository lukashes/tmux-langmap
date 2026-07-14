#!/bin/sh
CURRENT_DIR=$(cd "$(dirname "$0")" && pwd)
exec "$CURRENT_DIR/scripts/mirror.sh"
