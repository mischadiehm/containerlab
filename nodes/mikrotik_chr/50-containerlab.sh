#!/bin/sh
# Copyright 2026 NetPilot Labs
# Licensed under the BSD 3-Clause License.
# SPDX-License-Identifier: BSD-3-Clause

printf '%s\n' 'chr-launch: startup hook invoked by /start.sh'
exec /bin/sh /chr-launch.sh --chr-startup-hook "$@"
