# A new system logs in as root on the console without a password, so that
# one can be chosen there. It is chosen before anything else: nobody at the
# keyboard gets a shell on a system without a root password. Not asked
# over SSH, which took a key, nor on the web page's Console, which took the
# web password.
if [ "$(id -u)" = 0 ] && [ -t 0 ] && [ -z "${SSH_CONNECTION:-}" ] && [ "${PARITAS_CONSOLE:-}" != web ] \
  && passwd -S root 2> /dev/null | grep -q '^root NP '; then
  echo
  echo "No root password is set yet: choose one now (it is kept on the USB stick)."
  echo "Ctrl-C logs out instead."
  trap 'echo; exit 1' INT TERM QUIT
  tries=0
  until paritas system root-password; do
    tries=$((tries + 1))
    [ "$tries" -lt 3 ] || { echo "No password was set: logging out."; exit 1; }
    echo "Not set: try again."
  done
  unset tries
  trap - INT TERM QUIT
  echo
fi
