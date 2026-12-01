#!/usr/bin/env bash

# This script is mainly designed to be pasted into a shell on a running
# recovery ISO accessed over JetKVM.

set -Eeuo pipefail

# Mount Root and Boot Dirs
mkdir -p /mnt
mount -o subvol=root /dev/disk/by-uuid/12861f9f-ca29-444d-9af1-330699a79a78 /mnt

mkdir -p /mnt/home /mnt/nix /mnt/boot
mount -o subvol=home /dev/disk/by-uuid/12861f9f-ca29-444d-9af1-330699a79a78 /mnt/home
mount -o subvol=nix /dev/disk/by-uuid/12861f9f-ca29-444d-9af1-330699a79a78 /mnt/nix
mount /dev/disk/by-uuid/2B64-2D7E /mnt/boot

swapon /dev/disk/by-uuid/df457998-5ffc-422b-a3c9-6e5734c88a41
swapon /dev/disk/by-uuid/f970449e-2eee-450b-b19f-6361f4fb3c16

nixos-enter --root /mnt
