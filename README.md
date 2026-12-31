# AW1000 Custom Firmware

Open-source custom firmware project for the **Arcadyan AW1000 Gen1** (IPQ8072A
+ Quectel RG500Q-EA), built on the open **ppe-nss** OpenWrt tree with
AW1000-specific packages from `XT-Martinez/aw1000-feed`.

Goal: match or improve on the previous Sopek setup while staying legal and
maintainable — open-source base, pinned upstream commits, our own scripts,
theme, backend and defaults.

## Status

Phase 4: the custom firmware is built and **flashed on the router**. The router
is running OpenWrt SNAPSHOT `r0-964f56d` (kernel 7.3.11) with the AW1000 Custom
layer:

- clean flash on 2027-01-01; Wi-Fi networks and timezone restored, root
  password set (kept locally outside the repo)
- Quectel RG500Q-EA on LTE B3 + B8 CA (`Digi`, IPv4 WAN up)
- NSS core 0 booted (`qca-nss0-retail-12.5.bin`), Wi-Fi radios and `wwan0_1`
  routed through NSS, PPE flowtable offload active
- security checks all pass (`aw1000ctl health`: WAN DROP/REJECT, invalid drop,
  SYN flood protection, WPS disabled, BCP38 active on `wwan0_1`, root password
  set)
- `aw1000-tui` works against the live `aw1000ctl` backend over HTTPS
- Tailscale configured as `aw1000-router` (service enabled, settings persisted
  in UCI); subnet route `192.168.1.0/24` and exit node are advertised and
  approved in the Tailscale admin console
- DNS: router-wide Cloudflare `1.1.1.1` / `1.0.0.1` (and IPv6
  `2606:4700:4700::1111` / `::1001`) set as WWAN upstreams; LAN clients use
  `192.168.1.1` automatically
- IPv6: enabled on WWAN (`pdptype=ipv4v6`); Digi delegates a `/64` prefix to
  the LAN and IPv6 internet access works on LAN clients
- Adblock enabled with the default feeds (~350k blocked domains), ttyd LAN
  terminal enabled (`/bin/login` on `192.168.1.1:7681`), ZeroTier backend
  installed and left disabled until a network ID is configured

The flashed image is the release in `out/` (ignored by git):

- `openwrt-qualcommax-ipq807x-arcadyan_aw1000-squashfs-sysupgrade.bin`
  (`sha256 0e1bff2faa1d3e2ec16b953dbeac6db79687d047d6b918862aa33cac5b248afd`)
- `openwrt-qualcommax-ipq807x-arcadyan_aw1000-squashfs-factory.ubi`
- `openwrt-qualcommax-ipq807x-arcadyan_aw1000-initramfs-uImage.itb`
- package manifest, build info, `PROVENANCE.txt`, `SHA256SUMS`

Run `bash scripts/verify-release.sh` to check the release checksums, board
metadata and key package list.

Backups are kept privately under `~/arcadyan-aw1000/backups/`:

- `2026-12-31-sopek-current` — the removed Sopek firmware backup
- `2027-01-01-custom` — current custom firmware config/status backup

A copy of the project, release images and both backup sets is also kept on the
Ventoy stick under `arcadyan-aw1000/`.

U-Boot web recovery was confirmed working at `192.168.1.254` with static PC IP
`192.168.1.2/24` before flashing.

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

## Our layer (`aw1000-custom`)

- `aw1000ctl` — router-side ucode CLI/JSON backend for `status`, `health`,
  band info, lockband/pcilock config, band/mode setting, WAN restart and cell
  scan/lock/unlock. It uses the open AW1000 `aw1000-at` + `aw1000_modem` stack.
- **AW1000 dashboard** — custom LuCI page (`AW1000` menu) showing modem,
  uplink, temperature and security checks, plus Footstrap router-wide dark
  teal defaults and a dedicated theme stylesheet/logo.
- **Full NSS/PPE build** — builds include the builder's `ppe-nss` flavour
  config (`kmod-nss-wifi-drv`, `ATH11K_NSS_WIFI`, NSS firmware 12.5), so the
  NSS core carries Wi-Fi and `wwan0_1` traffic and the PPE flowtable offloads
  routed connections.
- **Security defaults** — first-boot firewall hardening (WAN input DROP,
  forward REJECT, invalid-packet drop, SYN flood protection), WPS removed,
  BCP38 enabled on the cellular IPv4 data device (`wwan0_1`) and a root
  password check surfaced in the dashboard.
- **TUI port** — `aw1000-tui` (host-side tool in `~/nixos-btw/scripts/system`)
  now talks to `aw1000ctl` instead of the old Sopek scripts/config files.
- **Tests** — `bash tests/run.sh` runs the backend/parser and defaults checks
  with `ucode`; `python3 tests/aw1000-tui.py` (in the host tools repo) covers
  the ported TUI client.

## Build

On NixOS, podman is available through nix:

```sh
cd ~/arcadyan-aw1000/firmware
nix shell nixpkgs#podman -c ./scripts/build.sh prepare   # fetch feeds + .config only
nix shell nixpkgs#podman -c ./scripts/build.sh all       # full image build
```

Other hosts: run `./scripts/build.sh prepare` / `all` with podman installed.
Upstream trees are fetched into `.upstream/` and ignored by git.

After a build, verify the collected release artifacts with:

```sh
bash scripts/verify-release.sh
bash tests/run.sh
```

## Deferred work

See `docs/UNFINISHED.md`. Ask "list unfinished work" anytime to list features
not installed yet.
