#!/usr/bin/env sh
set -e
MIRROR=https://github.com/astronomer/astro-cli/releases/download
APP=astro
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT

# usage: dl <ver> <local checksums file> <os> <arch> <archive type> <required|optional>
# optional platforms (upstream does not publish windows archives for every
# release) are skipped when absent from the checksums file; required ones abort
dl() {
    local ver="$1"
    local lchecksums="$2"
    local os="$3"
    local arch="$4"
    local archive_type="${5:-tar.gz}"
    local need="${6:-required}"
    local platform="${os}_${arch}"
    local file="${APP}_${ver}_${platform}.${archive_type}"
    local url="${MIRROR}/v${ver}/${file}"
    local shasum
    shasum=$(awk -v f="$file" '$2 == f || $2 == "*" f {print $1}' "$lchecksums")
    if [ -z "$shasum" ]; then
        if [ "$need" = "required" ]; then
            echo "ERROR: $file not found in checksums for $ver" >&2
            exit 1
        fi
        return 0
    fi
    if ! printf '%s' "$shasum" | grep -Eq '^[0-9a-f]{64}$'; then
        echo "ERROR: invalid sha256 '$shasum' for $file" >&2
        exit 1
    fi
    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$shasum"
}

dl_ver() {
    local ver="$1"
    local checksums="${APP}_${ver}_checksums.txt"
    local url="${MIRROR}/v${ver}/${checksums}"
    local lchecksums="${DIR}/${checksums}"
    if ! curl -fsSL --proto '=https' --tlsv1.2 -o "$lchecksums" "$url"; then
        echo "ERROR: failed to download $url" >&2
        exit 1
    fi

    printf "  # %s\n" "$url"
    printf "  '%s':\n" "$ver"

    dl "$ver" "$lchecksums" darwin amd64
    dl "$ver" "$lchecksums" darwin arm64
    dl "$ver" "$lchecksums" linux 386
    dl "$ver" "$lchecksums" linux amd64
    dl "$ver" "$lchecksums" linux arm64
    dl "$ver" "$lchecksums" windows 386 zip optional
    dl "$ver" "$lchecksums" windows amd64 zip optional
    dl "$ver" "$lchecksums" windows arm64 zip optional
}

for v in "${@:-1.48.0}"; do
    dl_ver "$v"
done
