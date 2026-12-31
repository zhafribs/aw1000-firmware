# Upstream attribution and licenses

AW1000 Custom firmware is our own project layer; it does not vendor upstream
source trees. Builds fetch these pinned open-source projects:

- **JuliusBairaktaris/openwrt-ppe-nss** (`ppe-nss`, commit `964f56de`)
  — OpenWrt main with PPE/NSS hardware offload; OpenWrt GPL-2.0 licensing and
  upstream notices apply; Qualcomm NSS firmware is subject to Qualcomm's
  license terms.
- **JuliusBairaktaris/nss-packages** (`ppe-nss`, commit `3cf39b41`)
  — NSS firmware/package feed, same license caveats.
- **JuliusBairaktaris/Qualcommax_NSS_Builder** (`main`, commit `2e6a5b1c`)
  — builder common config and overlays.
- **XT-Martinez/aw1000-feed** (`main`, commit `0dacd1ce`)
  — AW1000 packages and build recipe, GPL-2.0 per its package Makefiles/README.
  Our `scripts/build-inside.sh` is adapted from its `build/inside.sh` with
  attribution and modifications.

Our repository code is licensed under GPL-2.0-only (see `LICENSE`). Upstream
licenses and copyright notices remain with their authors.
