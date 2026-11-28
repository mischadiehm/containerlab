# Build the CHR image

For a new RouterOS version, update `base-image.txt` with the version and the
official multi-platform digest. The build adds only `iproute2-tc` and its
package dependencies, and verifies that both `/start.sh` and the RouterOS disk
bytes still match the base. No startup hook or `/start.sh` patch is needed.

The native `mikrotik_chr` kind mounts its launcher and uses it directly as
the container entrypoint. It handles QEMU, tc data connections, management
provisioning and startup-config import. The only additional package needed
from MikroTik is `iproute2-tc`; their `/start.sh` remains unused by the kind
and remains available for standalone startup.

Commit the inputs on `md/chr-startup-hooks`. Push a tag named
`chr-image-<RouterOS-version>-r<revision>` on that commit. The tag triggers the
**Build CHR image** workflow in the fork. The workflow builds AMD64 and ARM64 in
one OCI archive and uploads it as an artifact. Each platform records the
containerlab commit and official base image in its OCI labels.

The workflow publishes the index to `registry.narrowin.com/narrowin/chr` as
both `chr-image-<RouterOS-version>-r<revision>` and `<RouterOS-version>`. Set
the fork's Actions variable `CHR_REGISTRY_USERNAME` and secret
`CHR_REGISTRY_TOKEN` to a credential with read and create access to that
repository. The first publication sets the plain version tag. For later
revisions of the same version, pull the revision tag to select that build.

For example, this selects the appropriate architecture for the Docker host:

```sh
docker pull registry.narrowin.com/narrowin/chr:7.25.2
```

To publish a downloaded `chr-image.tar` artifact to the Narrowin registry,
pass an authorized login to the same publisher:

```sh
printf '%s\n' "$CHR_REGISTRY_TOKEN" |
  sh tools/chr-image/publish.sh chr-image.tar chr-image-7.25.2-r1 "$CHR_REGISTRY_USERNAME" registry.narrowin.com
```

Set `CHR_GHCR_TOKEN` to a dedicated credential with write access to
`ghcr.io/narrowin/vrnetlab_mikrotik_routeros` to publish automatically. Set the
`CHR_GHCR_USERNAME` variable if the credential belongs to a different account
from the fork owner. Without the secret, download the tag's `chr-image.tar`
artifact and publish it from the checkout using an authorized GHCR login.

```sh
gh auth token | sh tools/chr-image/publish.sh chr-image.tar chr-image-7.26beta7-r1 "$(gh api user --jq .login)"
```

The publisher verifies the index digest and preserves published tags.

The [MLAG lab main branch](https://github.com/narrowin/mikrotik-mlag-testsuite/tree/main)
pins the qualified GHCR digest. Publishing a tag leaves that pin in place.
Update the topology pins and image inventory together after qualification.
