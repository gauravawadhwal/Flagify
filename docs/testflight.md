# Flagify on TestFlight

In GitHub (including GitHub Mobile), open **Actions → TestFlight → Run workflow**,
select **main** and run it. A green GitHub job means Apple accepted the build
request. Follow the archive and distribution in **App Store Connect → Flagify →
Xcode Cloud**. To retry, start a new run. Re-runs are skipped.

Alternatively, push a new tag such as `v1.0.1` on a reviewed commit from
`main`. Xcode Cloud handles the tag directly. GitHub only handles manual builds.

## One-time Apple setup

1. Register `com.glabs.Flagify` and create the matching iOS app in App Store
   Connect. Enable Xcode Cloud. In **TestFlight → Internal Testing**, create
   an internal group and add yourself. Keep access to start builds, change
   workflows and use the API key limited to the owner.
2. On a Mac with Xcode and Homebrew, check out `main` and run
   `CI_TEAM_ID=YOUR_TEAM_ID ./ci_scripts/ci_post_clone.sh` with your Apple
   Developer team ID. Open `Flagify.xcodeproj` and check automatic signing.
   XcodeGen creates the [shared, archive-enabled Flagify scheme](https://developer.apple.com/documentation/xcode/setting-up-your-project-to-use-xcode-cloud).
   Leave the project uncommitted. Apple runs the executable
   [post-clone script](https://developer.apple.com/documentation/xcode/writing-custom-build-scripts)
   in `ci_scripts` next to the project path. It installs XcodeGen if needed
   and regenerates the project using Apple's built-in `CI_TEAM_ID`.
3. In Xcode, choose **Product → Xcode Cloud → Create Workflow**. Select
   Flagify and grant Xcode Cloud access to the Flagify GitHub repository.
   Use `Flagify.xcodeproj` and the `Flagify` scheme. Configure the workflow
   before starting the first build.
   - Name it exactly **TestFlight**. Enable manual starts on `main` and
     **Tag Changes** matching `v*`. Remove automatic branch, pull request
     and scheduled starts.
   - Add **Archive** for **iOS** with **TestFlight (Internal Testing Only)**
     distribution. Add the **TestFlight Internal Testing** post-action and
     choose your internal group.
   - If builds already exist, set Xcode Cloud's next build number above
     the highest uploaded build number for this version.
4. Save and run once on `main`. Verify the build reaches the group and
   install it with TestFlight. Flagify uses only Apple frameworks and
   supplies no encryption of its own. Revisit the
   [export compliance declaration](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations)
   if that changes.

## Pull request tests

A second Xcode Cloud workflow runs the unit tests on every new or updated pull
request to `main`. Xcode Cloud merges the pull request with `main` first, then
tests the result. GitHub shows the result as **Flagify | Tests**. Failure
details are in **App Store Connect → Flagify → Xcode Cloud → Builds**.

Create it after the first TestFlight build, in Xcode or in **App Store Connect →
Flagify → Xcode Cloud → Manage Workflows → +**:

- Name it **Tests**. The name **TestFlight** is taken by the workflow above.
- Use the latest released Xcode and macOS and leave **Clean** off.
- Start it only on [**Pull Request Changes**](https://developer.apple.com/documentation/xcode/configuring-start-conditions),
  from any source branch to the target branch `main`. Keep **Auto-cancel
  Builds** on. Remove the default **Branch Changes** condition.
- Its only action is [**Test**](https://developer.apple.com/documentation/xcode/configuring-your-xcode-cloud-workflow-s-actions)
  for **iOS** with the `Flagify` scheme, **Required To Pass**, **Use Scheme
  Settings** and one current iPhone simulator. Every extra simulator uses
  more Xcode Cloud hours. Add no archive and no post-actions.
- The workflow list may show **Tests** in two rows after saving. Deleting one
  has removed both, so leave them.

Tests and TestFlight builds share the team's monthly Xcode Cloud hours. To push
a commit without testing it, put `[ci skip]` in its message.

GitHub's **iOS CI** workflow no longer runs by itself. It can still be started
by hand on a branch from **Actions → iOS CI → Run workflow**.

## One-time GitHub setup

1. Keep the owner as the sole writer and administrator. Protect `main`
   (the default branch) with pull requests, a passing **Flagify | Tests**
   status and no force pushes or deletion. Don't require `build-and-test`,
   which no longer runs on pull requests. Restrict creation, updates and deletion
   of `v*` tags to the owner with a tag ruleset. Review workflow and build
   script changes before merging. Pull request tests run on Xcode Cloud
   and use no GitHub secrets.
2. In **Settings → Environments → testflight**, allow only the **branch**
   `main` under **Selected branches and tags**. Remove any tag rule.
   Leave required reviewers off. The dispatch job checks both the original
   and triggering GitHub accounts against the repository owner.
3. In **App Store Connect → Users and Access → Integrations**, use a dedicated
   [team API key](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api/)
   with the **Admin** role. Team keys cover all apps. Store the downloaded
   key securely. Set only these **environment secrets** in `testflight` —
   `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_PRIVATE_KEY` (complete multiline
   .p8 with header and footer). GitHub no longer needs `APPLE_TEAM_ID`.

[TestFlight builds expire after 90 days](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/).
Start a fresh build every 80 days to avoid a gap.
