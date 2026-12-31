#!/bin/zsh
# Saves a finished ElevenLabs generation as the recording for a batch:  fetch.sh <batch id> "<signed url>"
cd "$(dirname "$0")/raw" && curl -sf -o "$1.mp3" "$2" -w "$1 %{http_code} %{size_download}\n"
