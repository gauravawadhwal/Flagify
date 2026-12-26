# Flagify on TestFlight

In GitHub (including GitHub Mobile), open **Actions → TestFlight → Run workflow**,
select **main** and run it. A green GitHub job means Apple accepted the build
request. Follow the archive and distribution in **App Store Connect → Flagify →
Xcode Cloud**. To retry, start a new run. Re-runs are skipped.

The build goes to your internal group. Friends who joined by link get it only when
you add it to their group: see [Share with friends by link](#share-with-friends-by-link).

Alternatively, push a new tag such as `v1.0.1` on a reviewed commit from
`main`. Xcode Cloud handles the tag directly. GitHub only handles manual builds.

## Share with friends by link

Anyone with the link can install Flagify through Apple's TestFlight app, up to
10,000 people. They need iOS 17 or later. TestFlight isn't open to children under 13.
You see people who join by link as anonymous.

### Set up once

All of this is in **App Store Connect → Apps → Flagify → TestFlight**.

1. Make sure the workflow uses **TestFlight and App Store** (step 3 of the Apple
   setup below), then make a new build. Earlier builds are internal only and stay so.
2. In the sidebar under **Additional**, click **Test Information**. Fill in the
   [texts below](#texts-for-apple), a feedback email and the review contact's name,
   phone (with **+** and the country code) and email. Testers can see the feedback
   email. Leave **Sign-in required** off. Keep these contact details out of this
   repository.
3. In the sidebar, click **+** next to **External Testing**, name the group and click
   **Create**.
4. Select the group and click **Add Builds**. Pick the new build and click **Add**.
   Paste **What to Test**, leave **Automatically notify testers** on and click
   **Submit Review**.
5. Once Apple approves the build, open the group's testers tab and click **Create
   Public Link**. Choose **Open to Anyone**, set a **Tester Limit** if you like, and
   click **Confirm**. Copy the link and send it to your friends. **Manage** next to
   **Public Link** turns it off again.

### Send friends an update

Start a build as above. When it is ready, repeat step 4 with it. The link stays the
same. Apple reviews the first build of each version in full, and later builds of the
same version might not need that. So leave `MARKETING_VERSION` in `project.yml` alone
unless you want a new version.

**Do this at least every 80 days**, even if nothing has changed: a build stops working
90 days after its upload.

### Texts for Apple

**Beta App Description**

> Flagify helps you learn the world's flags, countries and capitals.
>
> Practice: see a flag and pick its country.
> Speak: see a flag and say its country out loud.
> Map: explore a continent, then fill it in by naming each place.
>
> Choose Easy, Normal or Hard. There are no accounts, ads or tracking.

**What to Test**

> Thanks for trying Flagify! Please play a few rounds in each tab.
>
> Practice: do the flags and names look right?
> Speak: tap Start and allow the microphone and speech recognition. Does it understand you?
> Map: pick a continent, look around, then play. Try Countries and Capitals.
>
> Please tell me about anything wrong, confusing or cut off on your screen. Take a
> screenshot in the app to send it as feedback.

**Review notes**

> Flagify needs no account or setup. It has no purchases, ads or web content.
>
> Microphone and speech recognition are used only in the Speak tab. To test it, open
> Speak, tap Start, allow both requests and say the name of the country whose flag is
> shown. "Listening…" shows while the microphone is on. Stop, or another tab, turns
> it off. Hint and Skip help if you don't know a flag. Audio isn't saved or sent to the
> developer. Practice and Map work without these permissions.
>
> Map outlines come from Natural Earth. Territories show the country they belong to in
> brackets, and Western Sahara is marked as disputed.

**Privacy Policy URL**

> https://github.com/gauravawadhwal/flagify/blob/main/docs/privacy.md

Update these texts, [the privacy policy](privacy.md) and `PrivacyInfo.xcprivacy` when
the app starts to use the microphone, the network or saved data in a new way.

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
   - Turn on **Restrict Editing** under **General** and **Clean** under
     **Environment**. Apple requires
     [both](https://developer.apple.com/documentation/xcode/creating-a-workflow-that-builds-your-app-for-distribution)
     for builds that leave your team.
   - Add **Archive** for **iOS** and set **Deployment Preparation** to
     **TestFlight and App Store**. Builds made with **TestFlight (Internal Testing
     Only)** can never be given to external testers. This choice publishes nothing.
   - Add the **TestFlight Internal Testing** post-action and choose your internal
     group. Leave out **TestFlight External Testing**, so that friends get only the
     builds you pick.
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
Start a fresh build every 80 days to avoid a gap, and
[give it to your friends too](#send-friends-an-update).
