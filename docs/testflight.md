# Flagify on TestFlight

## One-time setup

1. Keep the repository owner as the only writer and administrator. Protect
   `main` with a branch ruleset requiring pull requests and passing
   `build-and-test` checks. Block force pushes and deletion. For tags matching
   `v*`, restrict creation, updates and deletion to the owner via a tag
   ruleset with owner-only bypass. Only tag reviewed commits from `main`.
2. In **Settings → Actions → General**, require approval for all outside
   collaborators' workflow runs. Review workflow and build changes before
   approving or merging. Pull requests run simulator CI without Apple secrets.
3. In **Settings → Environments**, create `testflight`. Under **Selected
   branches and tags**, add branch `main` and tag `v*` as separate rules.
   Set the owner as the sole required reviewer and allow self-review.
   Approve only the expected TestFlight job after checking the ref and commit.
4. After Apple Developer Program approval, register the explicit App ID
   `com.glabs.Flagify` and create an iOS app record with that ID in App Store
   Connect. Under **Users and Access → Integrations**, request API access if
   needed and generate a dedicated [team key](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api/)
   with the **Developer** role, the minimum for [uploading](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/).
   Team keys cover all apps. Check [cloud signing access](https://developer.apple.com/help/account/certificates/cloud-managed-certificates/)
   separately. Download the private key once and store it securely.
5. Add four **environment secrets** only in `testflight` — `APPLE_TEAM_ID`
   (membership Team ID), `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_PRIVATE_KEY`
   (the complete multiline .p8 including its header and footer).
6. In **TestFlight → Internal Testing**, create a group with automatic
   distribution and invite yourself. Install TestFlight on the iPhone.

## Upload a build

Use **Actions → TestFlight → Run workflow** on `main`, or push a new tag
such as `v1.0.1`. Approve the deployment. GitHub archives the app, signs
during export and uploads it for processing. Answer any export compliance
questions in App Store Connect, then install the build in TestFlight.

Each new run uses its run number as the build number. Start a fresh run to
retry, even for the same commit. Re-runs are skipped. There is no schedule.
[TestFlight builds expire after 90 days](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/),
so upload a fresh build at least every **80 days** to avoid a gap.
