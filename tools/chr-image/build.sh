#!/bin/sh
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: sh tools/chr-image/build.sh <release-tag> <output.tar>" >&2
    exit 2
fi

image_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
base_image=$(cat "$image_dir/base-image.txt")
version=${base_image%@*}
version=${version##*:}
tag=$1

case "$tag" in
    "chr-image-$version-r"*) revision=${tag#chr-image-"$version"-r} ;;
    *) echo "The tag must match the pinned RouterOS version $version." >&2; exit 2 ;;
esac
case "$revision" in
    ''|0*|*[!0-9]*) echo "Use a positive revision in the release tag." >&2; exit 2 ;;
esac

commit=$(git -C "$image_dir" rev-parse HEAD)
tag_commit=$(git -C "$image_dir" rev-parse --verify "refs/tags/$tag^{commit}")
if [ "$commit" != "$tag_commit" ] ||
    [ -n "$(git -C "$image_dir" status --porcelain -- .)" ]; then
    echo "Check out $tag with a clean CHR image build directory." >&2
    exit 2
fi

docker buildx build \
    --platform linux/amd64,linux/arm64 \
    --build-arg "BASE_IMAGE=$base_image" \
    --label "org.opencontainers.image.source=https://github.com/mischadiehm/containerlab" \
    --label "org.opencontainers.image.revision=$commit" \
    --label "org.opencontainers.image.base.name=${base_image%@*}" \
    --label "org.opencontainers.image.base.digest=${base_image##*@}" \
    --tag "ghcr.io/narrowin/vrnetlab_mikrotik_routeros:$tag" \
    --provenance=false --sbom=false \
    --output "type=oci,dest=$2" "$image_dir"
