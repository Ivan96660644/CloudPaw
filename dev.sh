#!/bin/zsh
cd "${0:A:h}" || exit 1
previous=""
while true; do
  current=$(cksum main.swift)
  if [[ -n "$current" && "$previous" != "$current" ]]; then
    previous="$current"
    if swiftc -module-name CloudPaw main.swift -o CloudPaw.next; then
      for pid in $(pgrep -x CloudPaw); do
        if [[ "$(ps -p "$pid" -o command=)" == "$PWD/CloudPaw" ]] || lsof -a -p "$pid" -d txt -Fn | grep -Fxq "n$PWD/CloudPaw"; then
          kill -TERM "$pid"
        fi
      done
      mv -f CloudPaw.next CloudPaw || exit 1
      "$PWD/CloudPaw" &
      echo "CloudPaw PID $!"
    fi
  fi
  sleep 1
done
