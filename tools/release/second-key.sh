#!/bin/bash
# Makes a further release key, kept for the day the first one is lost or
# leaks (docs/os.md, "The release keys"). For the maintainer, in a terminal
# of their own:
#
#   tools/release/second-key.sh FOLDER [NAME]
#
# FOLDER is there already and outside any git repository: best on a USB drive,
# so that the key is never on the computer's own disk. It gets
# paritas-NAME.key (secret, with a passphrase) and paritas-NAME.pub; NAME is
# "second" unless given ("third").
#
# minisign asks for the passphrase itself, three times: two to set it, one to
# prove the pair by signing a text with it. This script never sees it, copies
# the key nowhere and sends nothing.
#
# Needs: minisign 0.10 or newer. It also runs in Git Bash on Windows.
set -euo pipefail
umask 077
fail() { echo "$*" >&2; exit 1; }

[ $# -ge 1 ] && [ $# -le 2 ] || fail "usage: $0 FOLDER [NAME]"
name=${2:-second}
[[ $name =~ ^[a-z0-9-]+$ ]] || fail "a name has small letters, digits and - only: $name"
command -v minisign > /dev/null || fail "minisign is missing. Install it, then run this again:
  Debian, Ubuntu:  sudo apt install minisign
  Fedora:          sudo dnf install minisign
  Arch:            sudo pacman -S minisign
  Windows:         winget install jedisct1.minisign, then open a new Git Bash"
version=$(minisign -v | tr -d '\r' | sed -n 's/^minisign \([0-9][0-9.]*\).*/\1/p')
[ -n "$version" ] || fail "minisign -v does not say its version"
[ "$(printf '0.10\n%s\n' "$version" | sort -V | head -1)" = 0.10 ] \
  || fail "minisign $version is too old: 0.10 or newer is needed"
# From version 2 on, minisign makes keys of another kind (SLH-DSA), which the
# updater and the installer do not know: -E asks for Ed25519.
kind=()
[ "${version%%.*}" -lt 2 ] || kind=(-E)
[ -t 0 ] && [ -t 1 ] || fail "run it in a terminal: the passphrase is typed, never given in another way"

# E:\folder, in Git Bash.
folder=$1
! command -v cygpath > /dev/null || folder=$(cygpath -u "$folder")
[ -d "$folder" ] || fail "no folder $1: make it first (is the drive plugged in?)"
folder=$(cd "$folder" && pwd -P)
[ -w "$folder" ] || fail "cannot write to $folder"
up=$folder
while :; do
  if [ -e "$up/.git" ] || { [ -f "$up/HEAD" ] && [ -d "$up/objects" ]; }; then
    fail "$folder is in a git repository ($up): a secret key must never be in one"
  fi
  [ "$up" != "$(dirname "$up")" ] || break
  up=$(dirname "$up")
done
for other in "$folder"/*.key; do
  [ ! -e "$other" ] || fail "$other is there already: every key gets a place of its own"
done
secret=$folder/paritas-$name.key
public=$folder/paritas-$name.pub
[ ! -e "$public" ] || fail "$public is there already"

work=$(mktemp -d)
done=
end() {
  # Shown again, however minisign ended.
  stty echo 2> /dev/null || true
  rm -rf "$work"
  # A key that is not proved is no key to rely on. Nothing was signed with it.
  if [ -z "$done" ]; then
    rm -f "$secret" "$public"
    echo "No key was made." >&2
  fi
}
trap end EXIT
trap 'exit 1' INT TERM HUP
# In Git Bash, minisign for Windows cannot turn the echo off itself.
quiet() {
  local status=0
  stty -echo 2> /dev/null || true
  "$@" || status=$?
  stty echo 2> /dev/null || true
  return $status
}

echo "Choose a passphrase that is used nowhere else: six or more random words."
quiet minisign -G ${kind[@]+"${kind[@]}"} -p "$public" -s "$secret" \
  -c "Paritas, $name release key (SECRET)"
[ -s "$secret" ] && [ -s "$public" ] || fail "minisign made no key"
key=$(sed -n 2p "$public" | tr -d '\r')
# 42 bytes that begin with "Ed": what the updater and the installer read.
[[ $key =~ ^RW[QRST][A-Za-z0-9+/]{53}$ ]] || fail "minisign $version made a key of another kind: $key"

echo "This text proves a key." > "$work/text"
sign() { minisign -S -l -s "$secret" -m "$work/text" -x "$work/text.minisig" -t "a test"; }
if printf '\n' | sign > /dev/null 2>&1; then fail "the passphrase is empty"; fi
echo
echo "To prove the key, a text is signed with it: type the passphrase once more."
for try in 1 2 3; do
  if quiet sign; then break; fi
  [ $try -lt 3 ] || fail "the text could not be signed: is the passphrase the one you meant to set?"
  echo "Once more."
done
minisign -V -q -P "$key" -m "$work/text" -x "$work/text.minisig" || fail "the signature does not match the key"
if echo "Another text." > "$work/text" && minisign -V -q -P "$key" -m "$work/text" -x "$work/text.minisig" 2> /dev/null; then
  fail "minisign takes a signature of another text"
fi
done=1

cat <<TEXT

The key is made, and proved: a text signed with it was checked.

PUBLIC, for everyone (also in $public):

$(tr -d '\r' < "$public")

SECRET: $secret
  1. Copy it to a second drive. Keep the two in different places, offline.
  2. Not beside the first release key, nor where that one's backup is: what
     takes one must not take the other.
  3. Keep the passphrase apart from both, on paper or in a password manager.
     Without it the key is worth nothing, and nobody can reset it.
  4. Never put it in a repository, a cloud folder, an e-mail or a chat. It does
     not go to GitHub before the day it is needed.
  5. Twice a year, see that both copies can be read and the passphrase is known.

Next: the two public lines go into the updater and the installer, in a release
signed with the FIRST key. docs/os.md, "The release keys", says how.
TEXT
