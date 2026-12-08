![Timer Guy Logo](./static/svg/logo.svg)

_Workout creation app for interval training and probably more eventually_

Name tbd

- Works offline
- Will eventually be climbing specific

## Scale tab

The **Scale** tab listens for a WH-C06 hanging scale's Bluetooth LE
advertisements (company ID `0x0100`, weight in bytes 10–11 of the manufacturer
data) and plots the readings live. It never connects to the scale. Set the
scale to kg and turn HOLD/lock off before pressing Start.

- **Android app:** works directly; grant the Nearby devices permission.
- **Web:** Chrome on Android with
  `chrome://flags/#enable-experimental-web-platform-features` enabled and the
  app served over HTTPS. Chrome on desktop/Linux cannot receive the
  advertisements.

## Builds

GitHub Actions builds both targets on every push to `main`:

- **Web** — `.github/workflows/deploy-pages.yml` builds the web app and deploys it
  to GitHub Pages at <https://bocsir.github.io/timer-guy/>. The build output is
  deployed as a Pages artifact, so no commits are pushed back to `main`.
- **Android** — `.github/workflows/build-android.yml` builds a release APK and
  publishes it to the [latest Android release](https://github.com/bocsir/timer-guy/releases/tag/android-latest).
  The APK is also available as a workflow artifact.

Both workflows can be run manually from the Actions tab. Pushing a `v*` tag
creates a versioned Android release instead of updating `android-latest`.

For web deploys, the repository's **Settings → Pages → Source** must be set to
**GitHub Actions**. `docs/` is now ignored and used only for local builds.

### Android signing

The CI build uses the same release keystore as local builds when these repository
secrets are configured:

| Secret | Description |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 ~/upload-keystore.jks` |
| `ANDROID_KEY_ALIAS` | Keystore alias (e.g. `upload`) |
| `ANDROID_STORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_PASSWORD` | Key password |

Without them, the APK falls back to debug signing, which is installable for
sideloading but cannot update an app previously installed with the release key.
