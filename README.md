<p align="center"><img src="doc/assets/mascot.svg" alt="The tumpel salamander" width="160"></p>

# tumpel infra

This repository holds the OpenTofu configuration for one stage of the tumpel control plane on Cloudflare. It creates the D1 database, the R2 buckets and their event queue, the Access application that guards the browser pages, the stage hostnames under tumpel.dev and the scoped API tokens the Worker uses. The control plane Worker lives in [tumpel/control-plane](https://github.com/tumpel/control-plane).

## Apply

From a checkout of the commit to apply, on Linux with Node.js 22 or later:

```sh
npm ci
TUMPEL_STAGE=dev npm run apply -- <D1-database-id>
```

The command uses the Workers Builds variables `CLOUDFLARE_TOFU_TOKEN`, `TUMPEL_ACCOUNT_ID`, `TFSTATE_ACCESS_KEY_ID`, `TFSTATE_SECRET_ACCESS_KEY`, `TUMPEL_APPROVER_EMAILS` (a JSON array), and `TUMPEL_BOOTSTRAP_API_TOKEN`. The stage defaults to `dev`.

The command verifies the OpenTofu download against its published SHA-256 checksum, applies the saved plan after checking for deletes outside the retired resources, and uploads secrets if the control plane Worker exists. It writes the outputs for the code deploy to `tumpel-builder-secrets/infra-outputs-<stage>.json` with the checkout's commit as `infra_fingerprint`.

## Proof model Worker

`infra-worker/` owns `tumpel-infra-dev`. It serves `POST /proof-model/v1/chat/completions` on `proof-model.dev.tumpel.dev` and answers 204 to other requests. Deploy it from this checkout with `npx wrangler deploy --config infra-worker/wrangler.jsonc`.

## Guest Ubuntu package pins

Run the resolver on Linux with Node.js 22 or later, `dpkg-deb`, `tar`, and `unsquashfs` available on `PATH`. Pass the guest's root package names as a JSON array of strings and the two Ubuntu 24.04 base rootfs squashfs files pinned by the guest image builder. The order of the package names is significant.

```sh
npm run guest-packages-resolve -- roots.json amd64.squashfs arm64.squashfs guest-packages.mjs
```

The output exports `UBUNTU_PACKAGES` for the control-plane guest image builder. The resolver reads the Ubuntu archives and Launchpad publication history and caches downloaded `.deb` files under `$TUMPEL_IMAGE_DIR/packages`, defaulting to `~/development/.tmp/tumpel-images/packages`.
