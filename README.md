# AW1000 Custom Firmware

Open-source custom firmware project for the **Arcadyan AW1000 Gen1** (IPQ8072A
+ Quectel RG500Q-EA), built on the open **ppe-nss** OpenWrt tree with
AW1000-specific packages from `XT-Martinez/aw1000-feed`.

Goal: match or improve on the previous Sopek setup while staying legal and
maintainable — open-source base, pinned upstream commits, our own scripts,
theme, backend and defaults.

## Status

Phase 2: repository, pinned upstreams, build recipe, initial config and
build validation (`prepare`) are in progress. **No firmware has been flashed.**

Current router has a verified backup at:

`/home/zhafrisbs/aw1000-backups/2026-12-31-sopek-current`

U-Boot web recovery was confirmed working at `192.168.1.254` with static PC IP
`192.168.1.2/24`.

## Base stack

- `JuliusBairaktaris/openwrt-ppe-nss` (`ppe-nss`): OpenWrt main, Linux 7.3,
  PPE + NSS hardware offload
- `JuliusBairaktaris/nss-packages` (`ppe-nss`)
- `JuliusBairaktaris/Qualcommax_NSS_Builder` (`main`)
- `XT-Martinez/aw1000-feed` (`main`): AW1000 defaults, Quectel `qmi_wwan_q` +
  `quectel-cm` QMI stack, modem pages, cell/band locking, LEDs, dashboard widgets
- Our layer: `configs/`, `feed/aw1000-custom/`, `files/`, `patches/`

All upstreams are pinned in `upstream.lock`. See `NOTICE.md` for attribution
and licenses.

## Build

On NixOS, podman is available through nix:

```sh
cd ~/aw1000-firmware
nix shell nixpkgs#podman -c ./scripts/build.sh prepare   # fetch feeds + .config only
nix shell nixpkgs#podman -c ./scripts/build.sh all       # full image build
```

Other hosts: run `./scripts/build.sh prepare` / `all` with podman installed.
Upstream trees are fetched into `.upstream/` and ignored by git.

## Deferred work

See `docs/UNFINISHED.md`. Ask "list unfinished work" anytime to list features
not installed yet.
