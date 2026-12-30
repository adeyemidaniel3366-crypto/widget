#!/usr/bin/env bash
# Fetches the Android versions the native widget tests draw on, into the
# folder Robolectric looks in first. Its own download has no retry, and
# Maven Central often answers build machines with "too many requests", so
# this uses Google's copy of Maven Central and checks what arrives.
# The versions belong to the Robolectric version in app/build.gradle.kts.
set -euo pipefail
name=android-all-instrumented
from=https://maven-central.storage-download.googleapis.com/maven2/org/robolectric/$name
to=${1:-$HOME/.m2/repository}/org/robolectric/$name

for version in 8.0.0_r4-robolectric-r1-i7 14-robolectric-10818077-i7; do
  mkdir -p "$to/$version"
  cd "$to/$version"
  for file in "$name-$version.pom" "$name-$version.jar"; do
    get() { curl -fsSL --retry 5 --retry-all-errors --retry-delay 3 -o "$1" "$from/$version/$1"; }
    [ -s "$file.sha512" ] || get "$file.sha512"
    good() { echo "$(head -c 128 "$file.sha512")  $file" | sha512sum -c --status 2> /dev/null; }
    good || get "$file"
    good || { echo "::error::$file does not match its checksum"; rm -f "$file"; exit 1; }
    echo "ready: $file"
  done
done
