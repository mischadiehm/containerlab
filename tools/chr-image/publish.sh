#!/bin/sh
set -eu

if [ "$#" -ne 3 ] || [ ! -f "$1" ]; then
    echo "Usage: sh tools/chr-image/publish.sh <archive.tar> <release-tag> <GHCR user> < token" >&2
    exit 2
fi

archive=$(CDPATH='' cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")
tag=$2
case "$tag" in
    chr-image-*) ;;
    *) echo "Use a chr-image-* release tag." >&2; exit 2 ;;
esac
destination=ghcr.io/narrowin/vrnetlab_mikrotik_routeros:$tag
skopeo_image=quay.io/skopeo/stable@sha256:9ce297b1309340cb31cf4cd7529a638b912da0bbe30894e210dbf9aae9d8a5d5

# The registry token is read from stdin and kept in this disposable container.
# shellcheck disable=SC2016
docker run --rm -i --mount "type=bind,src=$archive,dst=/chr-image.tar,readonly" \
    --entrypoint /bin/sh "$skopeo_image" -eu -c '
        auth_dir=$(mktemp -d)
        authfile=$auth_dir/auth.json
        source=oci-archive:/chr-image.tar
        destination=docker://$1
        skopeo login --authfile "$authfile" --username "$2" --password-stdin ghcr.io
        skopeo inspect --raw "$source" > "$auth_dir/source.json"
        source_digest=$(sha256sum < "$auth_dir/source.json")
        if skopeo inspect --authfile "$authfile" --raw "$destination" > "$auth_dir/remote.json" 2> "$auth_dir/error"; then
            if [ "$source_digest" != "$(sha256sum < "$auth_dir/remote.json")" ]; then
                echo "The published tag already points to a different image." >&2
                exit 1
            fi
        else
            if ! grep -qi "manifest unknown" "$auth_dir/error"; then
                cat "$auth_dir/error" >&2
                exit 1
            fi
            skopeo copy --authfile "$authfile" --all --preserve-digests "$source" "$destination"
        fi
        skopeo inspect --authfile "$authfile" --raw "$destination" > "$auth_dir/remote.json"
        if [ "$source_digest" != "$(sha256sum < "$auth_dir/remote.json")" ]; then
            echo "The registry index digest differs from the build archive." >&2
            exit 1
        fi
        printf "Published %s@sha256:%s\n" "${1%:*}" "${source_digest%% *}"
    ' publish "$destination" "$3"
