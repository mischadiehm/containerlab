#!/bin/sh
set -eu

if [ "$#" -lt 3 ] || [ "$#" -gt 4 ] || [ ! -f "$1" ]; then
    echo "Usage: sh tools/chr-image/publish.sh <archive.tar> <release-tag> <registry user> [ghcr.io|registry.narrowin.com] < token" >&2
    exit 2
fi

archive=$(CDPATH='' cd -- "$(dirname -- "$1")" && pwd)/$(basename -- "$1")
tag=$2
case "$tag" in
    chr-image-*-r*) ;;
    *) echo "Use a chr-image-<version>-r<revision> release tag." >&2; exit 2 ;;
esac
version=${tag#chr-image-}
version=${version%-r*}
case "$version" in
    ''|[!0-9]*|*[!a-zA-Z0-9._-]*) echo "Invalid RouterOS version in $tag." >&2; exit 2 ;;
esac
case "${tag##*-r}" in
    ''|0*|*[!0-9]*) echo "Use a positive revision in the release tag." >&2; exit 2 ;;
esac

registry=${4:-ghcr.io}
case "$registry" in
    ghcr.io) repository=$registry/narrowin/vrnetlab_mikrotik_routeros; version= ;;
    registry.narrowin.com) repository=$registry/narrowin/chr ;;
    *) echo "Unsupported publish registry $registry." >&2; exit 2 ;;
esac
skopeo_image=quay.io/skopeo/stable@sha256:9ce297b1309340cb31cf4cd7529a638b912da0bbe30894e210dbf9aae9d8a5d5

# The registry token is read from stdin and kept in this disposable container.
# shellcheck disable=SC2016
docker run --rm -i --mount "type=bind,src=$archive,dst=/chr-image.tar,readonly" \
    --entrypoint /bin/sh "$skopeo_image" -eu -c '
        auth_dir=$(mktemp -d)
        authfile=$auth_dir/auth.json
        source=oci-archive:/chr-image.tar
        repository=$1
        skopeo login --authfile "$authfile" --username "$2" --password-stdin "${repository%%/*}"
        skopeo inspect --raw "$source" > "$auth_dir/source.json"
        source_digest=$(sha256sum < "$auth_dir/source.json")
        publish_tag() {
            destination=docker://$repository:$1
            if skopeo inspect --authfile "$authfile" --raw "$destination" > "$auth_dir/remote.json" 2> "$auth_dir/error"; then
                if [ "$source_digest" != "$(sha256sum < "$auth_dir/remote.json")" ]; then
                    if [ "${2:-}" = keep-existing ]; then
                        printf "Keeping the existing version tag %s:%s. Use %s:%s for this revision.\n" "$repository" "$1" "$repository" "$release_tag"
                        return
                    fi
                    echo "$repository:$1 already points to a different image." >&2
                    exit 1
                fi
            else
                if ! grep -qi "manifest unknown" "$auth_dir/error"; then
                    cat "$auth_dir/error" >&2
                    exit 1
                fi
                skopeo copy --authfile "$authfile" --all --preserve-digests "$source" "$destination"
                skopeo inspect --authfile "$authfile" --raw "$destination" > "$auth_dir/remote.json"
                if [ "$source_digest" != "$(sha256sum < "$auth_dir/remote.json")" ]; then
                    echo "$repository:$1 differs from the build archive." >&2
                    exit 1
                fi
            fi
            printf "Verified %s:%s at sha256:%s\n" "$repository" "$1" "${source_digest%% *}"
        }

        release_tag=$3
        publish_tag "$release_tag"
        if [ -n "$4" ]; then
            publish_tag "$4" keep-existing
        fi
    ' publish "$repository" "$3" "$tag" "$version"
