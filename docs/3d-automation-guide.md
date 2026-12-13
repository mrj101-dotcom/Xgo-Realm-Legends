# Realm Legends — 3D Automation Guide

How to go from source 3D meshes to live token metadata, without doing it
by hand for every item. Original Xgo guide; adapt the commands to your own
setup. Nothing here deploys a contract or uploads anything on its own.

## The pipeline

```
source meshes + assets/manifest.json
  -> headless batch rendering (Blender CLI / Node)
  -> automated <tokenId>.json + contract.json generation
  -> IPFS pinning
  -> contract / backend sync
```

## 1. Source meshes

Keep one mesh per item, named by token id, under `assets/meshes/`:

- `assets/meshes/ember-sword.glb` — token 1
- `assets/meshes/healing-potion.glb` — token 2
- `assets/meshes/realm-crate.glb` — token 3

Use GLB / glTF so Blender, web viewers and game engines can all read the
same file. Keep the mesh, its textures and its turntable animation together;
a looping turntable is what most marketplaces play as `animation_url`.

## 2. Describe every item once — `assets/manifest.json`

The manifest is the single source of truth. One entry per token id, with
name, rarity, type, mesh path, and attributes. The example manifest in this
project lists 5 items (Ember Sword, Healing Potion, Realm Crate, Dragon
Scale, Phoenix Feather). Add a new item by adding one entry — do not edit
generated JSON files by hand.

Rarity framing used by the generator (see `scripts/generate-metadata.js`):

| Rarity | Frame |
|---|---|
| Common | common-grey |
| Uncommon | uncommon-green |
| Rare | rare-blue-gold |
| Epic | epic-purple-gold |
| Legendary | legendary-orange-gold |

## 3. Headless batch rendering (Blender CLI)

Render a still image and a looping turntable video for every mesh, with no
GUI. A minimal Blender Python render script takes a mesh path, an output
path and a frame range; run it once per item from a shell loop, for example:

```bash
for f in assets/meshes/*.glb; do
  id=$(basename "$f" .glb)
  blender -b --python scripts/render-turntable.py -- \
    --mesh "$f" --image "assets/renders/${id}.png" \
    --video "assets/renders/${id}.mp4"
done
```

Notes:

- Run Blender headless (`-b`); a display is not needed.
- Keep lighting, camera angle and background identical for every item so
  the collection looks consistent on a marketplace grid.
- Render the still at the same resolution for every item (1024×1024 is a
  good default) and keep the video short and looping (a few seconds).
- If you do not have Blender, a Node-based renderer or any tool that can
  turn a GLB into a PNG + MP4 works — the rest of the pipeline only cares
  that `assets/renders/<tokenId>.png` and `<tokenId>.mp4` exist.

## 4. Generate metadata — `scripts/generate-metadata.js`

```bash
node scripts/generate-metadata.js
node scripts/generate-metadata.js assets/manifest.json out/metadata ipfs://YOUR_CID
```

The script reads `assets/manifest.json` and writes one file per token
(`out/metadata/<tokenId>.json`) plus `out/metadata/contract.json`. Each
token file has `name`, `description`, `image`, looping `animation_url`,
`external_url`, structured `attributes` (rarity, type, stats) and a
`properties.rarity_frame`. It validates the manifest first (duplicate
token ids fail loudly) and performs no upload — pinning is a separate,
deliberate step below.

## 5. IPFS pinning

Pin the whole output folder so the directory CID is stable:

```bash
ipfs add -r out/metadata
# or upload the folder in Pinata / web3.storage and note the CID
```

Then re-run the generator with the real CID as the base URI and re-pin, so
every `image` and `animation_url` points at the pinned files. Never point
metadata at a file on your own computer — marketplaces cannot see it.

Arweave works the same way if you prefer permanent storage; the only
change is the base URI you pass to the generator.

## 6. Contract / backend sync

1. Deploy `GameItems.sol` on a testnet first (see `README.md`).
2. Call `setBaseURI("ipfs://<cid>/{id}.json")` so `uri(id)` resolves to
   the pinned metadata.
3. Call `setContractURI("ipfs://<cid>/contract.json")` for the
   collection-level metadata (ERC-7572).
4. Configure each token on-chain (`configureToken`, `setListing`,
   `configureBundle`, `configureAction`) to match the manifest — max
   supply, bundle children and action costs must agree with what the
   metadata promises, or buyers will see one thing and get another.
5. In your game backend, listen for `TokenTaskExecuted`,
   `BundleUnpacked` and `ItemBought` events and grant perks / quest
   rewards off-chain; the contract records the action, it does not grant
   the perk itself.

## Checklist before you publish a batch

- [ ] Every mesh rendered with the same lighting / framing
- [ ] Manifest has no duplicate token ids and matches the contract config
- [ ] Generated JSON parses and every `image` / `animation_url` resolves
- [ ] Folder pinned, CID noted, generator re-run with the real CID
- [ ] `uri(id)` returns the pinned file for every id
- [ ] Contract is paused / unpaused as intended and listings are correct
