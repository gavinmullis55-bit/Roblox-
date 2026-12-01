# Publish Storm Hatchers

On December 1, 2026, **Storm Hatchers** was created through the signed-in Studio account **YTBanapple** as a private creator/collaborator cloud experience, Universe ID **10780252905**. The production place was uploaded with exactly six production scripts and no test harness. Public access and live saving/rejoining remain unverified.

The starting Place ID is **119210337968856**: [Storm Hatchers game page](https://www.roblox.com/games/119210337968856). Studio's publish log associates this place with the new universe and records `PublishSuccessful` at 19:28:20 UTC. The page is linked for the owner; live joining and public access have not been verified. See [sanitized upload metadata](../reports/engine-2026-12-01/cloud-upload.txt).

The uploaded production artifact was `dist/StormHatchers.rbxlx`, SHA256 `4b1140ee2a1bfe8ca527fd4a6b5063282186d127d58eb05a723d14855283ba81`. Computer, Phone and Tablet were selected; VR and Console were off. Device selection is not physical-device testing.

The browser's Creator Hub session currently requires Roblox sign-in to continue release verification. Studio is already signed in and the private upload succeeded; live saving/rejoining and public-release checks are still pending.

## Remaining release steps

1. Sign in to the browser's Creator Hub session and verify owner access to the game page linked above. The starting Place ID is confirmed by the Studio publish log; it is distinct from the Universe ID.
2. Test the uploaded game through Roblox, including saving and rejoining, and finish the outstanding device/gameplay checks in the acceptance checklist.
3. Verify the maximum player count is 12, complete content ratings and intended-audience settings, and satisfy the account-specific release requirements shown by Roblox.
4. Verify access for the intended audience and record the actual published revision and play-link result.

Use `default.project.json` for subsequent production builds. Keep all separate smoke, multiplayer and UI-probe artifacts unpublished; they are testing tools.

Roblox's first publication creates the cloud game, which initially has limited creator/collaborator access. Public release and audience configuration are separate steps. Follow the current [official creation and publishing guide](https://create.roblox.com/docs/production/publishing/publish-games-and-places).

## Optional: connect cloud publishing

GitHub Actions can build and publish later versions. The Open Cloud publishing API updates an existing place; configure the starting Place ID of the new experience above before using this workflow.

1. In Roblox Creator Hub create an Open Cloud API key limited to the new game. Use the user-owned key with the `universe:publish` operation described in the [official publishing guide](https://create.roblox.com/docs/cloud/guides/usage-place-publishing). Do not paste the key into chat or source files.
2. In [GitHub Actions secrets](https://github.com/gavinmullis55-bit/Roblox-/settings/secrets/actions), add `ROBLOX_API_KEY`.
3. In [Actions variables](https://github.com/gavinmullis55-bit/Roblox-/settings/variables/actions), set `ROBLOX_PLACE_ID` to the starting Place ID `119210337968856`.
4. The manual **Publish to Roblox** action builds and tests the exact selected source, sends the place to Roblox, and polls the operation to completion. It does not change audience settings.
5. Verify the published revision in Roblox and keep the runtime validation record current. This upload does not complete the public-release or audience steps above.

## Remaining evidence

Record actual playtest results in `docs/PLAYTEST.md` and the evidence summary in `docs/VALIDATION.md`. Local unsaved practice runs do not verify live persistence, and a successful upload alone does not verify multiplayer, mobile, or public access.
