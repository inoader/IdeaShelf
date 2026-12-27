#!/bin/zsh
set -eu
cd "${0:A:h}"
exec /bin/zsh ./panel/Install.command
