# Publish without running builds on your PC

The GitHub Actions runner builds the Roblox place in the cloud.

## One-time Roblox account step

This chat does not have an authenticated Roblox account or a target experience. The owner must create/select a **new, empty experience** through an authorized Roblox creator workflow and provide its Creator Hub link. Do not use an existing game with content you want to preserve: place publishing replaces that place's content.

The current Open Cloud place-publishing API updates an existing place; it does not remove the need for the initial experience/account setup. If your Creator Hub cannot create a new experience directly, initial creation requires Roblox Studio on a machine you choose, or an existing empty experience. No agent work in this project uses your PC.

## Connect cloud publishing

1. In Roblox Creator Hub create an Open Cloud API key limited to the new game. Use the user-owned key with the `universe:publish` operation described in the [official publishing guide](https://create.roblox.com/docs/cloud/guides/usage-place-publishing). Do not paste the key into chat or source files.
2. In [GitHub Actions secrets](https://github.com/gavinmullis55-bit/Roblox-/settings/secrets/actions), add `ROBLOX_API_KEY`.
3. In [Actions variables](https://github.com/gavinmullis55-bit/Roblox-/settings/variables/actions), add `ROBLOX_PLACE_ID` containing the new experience's starting Place ID.
4. The manual **Publish to Roblox** action builds and tests the exact selected source, sends the place to Roblox, and polls the operation to completion. It does not change audience settings.
5. Complete the runtime checklist, content maturity questions, device support, maximum players (12), and access settings in Creator Hub. Only then make the experience available to the intended audience.

## Remaining evidence

A published upload is not a multiplayer or mobile playtest. Record actual playtest results in `docs/PLAYTEST.md` before describing the game as fully verified/playable.
