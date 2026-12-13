# Eject

<img src="docs/home.png" alt="Eject home screen with YouTube, Instagram and four quick links" width="260" align="right">

Eject is a small iOS browser for YouTube and Instagram. It hides Shorts and Reels while you use the mobile websites. The same filters are available through a bundled Safari extension.

- Open either site, or jump straight to Messages, Explore, Subscriptions or Library.
- Tap the domain to switch sites. The pink eject button returns to the launcher. Eject keeps your place in each site while memory permits.
- Choose **Open a link** to paste a YouTube, youtu.be or Instagram address. A shared Short opens in the regular YouTube player. Instagram allows the shared clip while limiting swipes to the next one.
- Press and hold the Eject icon for quick actions. **Settings → Start page** changes where a fresh launch takes you.

Eject works on iOS 17 or later. It uses SwiftUI and WebKit with no third-party runtime packages, API keys, analytics, subscriptions or Eject account.

<br clear="right">

## Install on your iPhone

1. On your Mac, open [Eject.xcodeproj](Eject.xcodeproj) in Xcode. The project is ready to build. You can skip Node and XcodeGen.
2. Connect your iPhone, unlock it and trust the Mac if prompted. Sign in under **Xcode → Settings → Accounts** if needed.
3. Click the blue Eject project. In **Signing & Capabilities**, select your team for **Eject**, **EjectSafari** and **EjectReels**. Leave automatic signing enabled. If the bundle ID is unavailable, edit the **EJECT_IDENTIFIER** setting at project level to a unique value. Both extensions inherit the same prefix.
4. Choose the **Eject** scheme and your iPhone, then press **⌘R**. Follow any Developer Mode prompt on the phone. Open each site in Eject and sign in directly with that service.

An unsigned IPA needs signing before installation. Xcode builds and signs from source. [Apple explains Personal Team limits](https://developer.apple.com/help/account/basics/about-your-developer-account), including the seven-day provisioning period. If you use a free team, you may need to run the project again to renew the install.

## Sign in to Instagram with a passkey

1. In Eject, choose **Settings → Use Instagram passkeys**. From an Instagram page, you can also tap **… → Passkeys & sign-in help → Use Instagram passkeys**.
2. On your iPhone, open **Settings → Apps → Safari → Extensions → Eject — Content Blocker** and turn on **Allow Extension**. On iOS 17, skip **Apps**. This is separate from the **Eject** web extension.
3. Return to Eject and sign in to Instagram from the beginning. At Instagram’s passkey prompt, tap **Continue** and follow the iPhone prompt. Stay in this view to browse. **Done** returns to the launcher.

[Apple’s in-app Safari view supports website passkeys](https://developer.apple.com/forums/thread/771848). It keeps website data separate from Eject’s standard view and the Safari app. Instagram, Messages, Explore, shortcuts and pasted Instagram links will use this view until you choose **Settings → Turn off passkey mode**. Switching modes doesn’t transfer or erase a login.

The content blocker hides the Reels tab and some feed cards in this view and in Safari. It can’t stop swiping from one shared clip to another or intercept every in-page route. If the blocker is off, Eject offers setup before each visit and lets you explicitly open once without filtering. For the full filter with passkeys, use the Safari app with the web extension below.

## Use the filters in Safari

[Google may decline embedded sign-in](https://support.google.com/accounts/answer/7675428?hl=en). Safari is a separate way to use a signed-in account. Signing in there keeps you signed in there, with no credential or cookie transfer to Eject.

1. After installing Eject, open **Settings → Apps → Safari → Extensions → Eject**. On iOS 17, Safari is directly under Settings.
2. Enable Eject and set each YouTube and Instagram entry to **Allow**, including **m.youtube.com**.
3. Type `m.youtube.com` or `www.instagram.com` into Safari and reload any existing tabs. You can copy the addresses from **Eject → Settings → Use in Safari**.

### Safari without signing an app

You can also run the two filter files using the independently maintained [Userscripts extension](https://github.com/quoid/userscripts#ios-ipados). This path only provides filtering in Safari. Use one filtering extension at a time.

1. Install Userscripts on iPhone and select a dedicated folder in **On My iPhone**.
2. Save [youtube.user.js](Filters/youtube.user.js) and [instagram.user.js](Filters/instagram.user.js) directly in that folder.
3. Enable Userscripts in Safari’s extension settings and allow it on the two services. Reload the sites. Only install scripts you trust, since scripts can access the pages they run on.

## What stays local

Eject stores your start page and Instagram mode in app preferences. WebKit and Safari Services manage cookies and local site storage on your device. **Clear website data** clears both views inside Eject, including external links. It leaves the Safari app alone. The filters make no network requests of their own. The websites still receive normal web traffic and process your account activity.

## Limits

- [iOS isolates installed apps](https://support.apple.com/en-sg/guide/security/sec15bfe098e/web). Opening the official apps or following a link into them bypasses Eject. Keep those apps installed if you rely on their notifications or creator tools.
- Mobile web support varies for publishing, calls, protected media, offline downloads and background playback. Eject does not add native push notifications.
- YouTube and Instagram frequently change their pages. New layouts, languages or in-message video overlays can get past filters. Eject is a focus tool, not a parental lock.

## Shortcuts

Use **Open URLs** in Apple Shortcuts with one of the following addresses. Add the shortcut to your Home Screen for a dedicated entry point.

| Destination | Address |
| --- | --- |
| Eject launcher | `eject://home` |
| YouTube | `eject://youtube` |
| Subscriptions | `eject://subscriptions` |
| Library | `eject://library` |
| Instagram | `eject://instagram` |
| Messages | `eject://messages` |
| Explore | `eject://explore` |

## Development and verification

The checked-in Xcode project was generated from [project.yml](project.yml) with XcodeGen 2.49.1. Regenerate with `xcodegen generate` when changing targets or adding source files. The app and Safari web extension bundle [the same scripts](Filters). The app injects the selected script at document start in an isolated content world. The Safari web extension uses [explicit host matches](Safari/manifest.json). The separate [content blocker](ReelsBlocker/reels.json) supplies Instagram-only CSS rules to Safari.

Use **⌘U** with an iPhone simulator selected for the native tests. The WebKit fixture suite uses Node 20 or later and Playwright as development tools only.

```sh
npm ci
npx playwright install webkit
npm test
```

The fixtures cover mixed feeds, recycled cards, profile and channel tabs, shared links, history, viewer controls and ordinary DM scrolling. The native tests load the packaged scripts in WKWebView and cover navigation, shortcut destinations and recovery after WebKit terminates a tab.

During development, signed-out live checks on an iPhone 16 Pro simulator running iOS 18.6 covered both sites, YouTube search and playback, a pasted Shorts URL, sign-in screens, site switching, start-page persistence, local data clearing and the Safari extension. In passkey mode, simulator checks covered the Reels tab with the blocker off and on, the Instagram login form, the Messages shortcut and a language preference across relaunch. Actual passkey authentication, signed-in feeds, private messages, physical-device behavior and the optional third-party Userscripts installation still need real-account verification.
