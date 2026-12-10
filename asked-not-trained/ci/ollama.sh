#!/bin/sh
# Puts Ollama on a GitHub runner (from its release, without an installer where it can be avoided), starts it
# and pulls one model. It is a local judge: no key, nothing leaves the machine.
# Usage: ollama.sh <Linux|macOS|Windows> <model>
set -eu
os="$1"
model="$2"
url="http://127.0.0.1:11434"

ollama_bin="ollama"
case "$os" in
    Linux)
        curl -fsSL https://ollama.com/install.sh | sh
        ;;
    macOS)
        brew install ollama
        ;;
    Windows)
        # the release zip carries ollama.exe and its libraries: no installer, nothing on PATH but this job
        curl -fsSL -o ollama.zip https://github.com/ollama/ollama/releases/latest/download/ollama-windows-amd64.zip
        mkdir -p ollama-bin
        # the tar of Windows reads zip files; the one of Git Bash does not
        /c/Windows/System32/tar.exe -xf ollama.zip -C ollama-bin
        ollama_bin=$(find "$PWD/ollama-bin" -name ollama.exe | head -1)
        ;;
    *) echo "unknown system: $os" >&2; exit 2 ;;
esac
"$ollama_bin" --version

if ! curl -s -m 2 "$url" >/dev/null; then
    nohup "$ollama_bin" serve > ollama-serve.log 2>&1 &
fi
up=0
for _ in $(seq 1 60); do
    if curl -s -m 2 "$url" >/dev/null; then up=1; break; fi
    sleep 2
done
if [ "$up" -ne 1 ]; then echo "Ollama did not start"; tail -20 ollama-serve.log 2>/dev/null; exit 1; fi
"$ollama_bin" pull "$model"
"$ollama_bin" list
