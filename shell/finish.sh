#!/bin/bash
# stdin is the shell's one parsed command, supplied via a dedicated pipe.
[[ ${VESPER_HISTORY-} == 1 ]] || exit 0
IFS= read -r cmd || exit 0
if IFS= read -r extra; then exit 0; fi
cd -- "$3" || exit 0
printf '%s\n' "$cmd" | /bin/bash "$VESPER_SHELL_DIR/echo.sh" record "$1" "$2"
