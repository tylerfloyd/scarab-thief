# Scarab Thief

An endless dig-and-trap game. The rules, the level maker and the bot are written in Blood 0.0.19 and compiled to WebAssembly. JavaScript draws, plays sound and reads the controls.

- `rules.blood`: movement, digging, crumbling floors, mummies
- `carve.blood`: the level maker, and how difficulty follows the player
- `hunt.blood`: the bot that plays each chamber and grades it
- `wasm.blood`: functions the browser calls
- Twists (darkness, a cursed scarab, rising sand, sleepers, a sprinter, the Pharaoh): `twists` in `carve.blood` says which chamber has which, `rules.blood` plays them
- `*_tests.blood`: tests
- `art.js`, `music.js`, `page.html`, `pack.mjs`: art, music, page, and the script that joins it all into `index.html`
- `lab.mjs`, `cal.mjs`: measure many chambers at once. `node cal.mjs 30 40` tries 40 at each of six levels

## Build

    blood test
    mkdir -p out
    blood build tomb.root -o out/tomb.wasm --cdylib --target wasm32-unknown-unknown
    node pack.mjs

WebAssembly builds need `wasm-ld` and a Clang newer than 18. Point `BLOOD_CC` at it if it isn't your default.

## Deploy

Merging to `main` tests, builds and publishes the game to Cloudflare (`.github/workflows/ci.yml`). It needs the repository secrets `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.

The misspelled `scarabtheif.com` redirects here through a separate Worker in `redirect/`. The pipeline does not deploy it: run `npx wrangler deploy -c redirect/wrangler.jsonc` after changing it.

## Apple TV

`apple-tv/` is a native tvOS app that runs the same Blood rules and draws with the same `art.js`. It needs a Mac with Xcode and Blood.

```sh
apple-tv/build-engine.sh            # compile the rules for Apple TV and copy art.js; run after changing either
node apple-tv/render-music.mjs      # only after changing music.js: records it as loops (needs Chrome)
node apple-tv/render-icon.mjs       # only after changing the scarab in art.js: redraws the app icon (needs Chrome)
open apple-tv/ScarabThief.xcodeproj # pick your team under Signing, pick your Apple TV, press Run
```

`apple-tv/STORE.md` has the App Store text. Raise `CURRENT_PROJECT_VERSION` before each new upload.

To check that the rules match the web build, compare `node apple-tv/parity.mjs` with the app launched with `-fingerprint`.
