# Instagram passkeys in Eject on iOS

**The current Eject build can’t use an Instagram passkey in its own browser.** A successful password check can still lead to a separate verification challenge. If Instagram only offers a passkey after the password, Eject cannot choose a different method for the account. [Meta says passkey availability depends on the app, device and browser](https://www.meta.com/help/meta-account/3281706418698612/).

## Staying in Eject

In Instagram, choose **… → Passkeys & sign-in help → Try desktop sign-in**. This opens Instagram’s login page in the existing filtered tab using WebKit’s desktop preference. Select **Log in**. In the signed-out simulator check, the desktop page offered **Log in with Facebook** and the mobile page did not. For people with linked accounts, that can be another way to start sign-in. If Instagram offers a [login request](https://about.fb.com/news/2021/07/keeping-instagram-safe-and-secure/), confirm that it is yours on a device that is already signed in. Complete verification before tapping **Return to mobile Instagram**.

The simulator check reached the Facebook login form inside Eject and returned to mobile Instagram with Reels hidden. It did not establish which checks follow for a signed-in account. Requesting a desktop page does not grant passkey access.

[Apple’s in-app Safari view supports passkeys](https://developer.apple.com/forums/thread/771848). Eject only opens that Instagram view [on request](../README.md#optional-safari-view-for-passkeys). [Apple isolates its website data](https://developer.apple.com/documentation/safariservices/sfsafariviewcontroller) from Eject’s main browser. Logging in there cannot create a session in the main tab.

## What SocialLite does

On December 13, 2026, I inspected the signed iPhone and iPad build of [SocialLite](https://apps.apple.com/us/app/sociallite-block-reels-shorts/id6757661674) installed on Apple silicon. REA identified version 3.1.8, build 1323, bundle ID `social.Social-lite`. This was static inspection without signing into the app.

- **Observed permissions.** The main executable lacks the iOS browser entitlement. Its sole `webcredentials` entry is for `account.sociallite.app`. Neither SocialLite nor Eject appeared in the credential associations returned by Apple’s CDN for [instagram.com](https://app-site-association.cdn-apple.com/a/v1/instagram.com) or [www.instagram.com](https://app-site-association.cdn-apple.com/a/v1/www.instagram.com).
- **Observed login help.** The app’s English resources describe approving a login through Instagram on an already signed-in device. The [SocialLite FAQ](https://sociallite.app/faq/) describes local sign-in sessions and suggests trying another second factor if sign-in fails.
- **Inference and limits.** The permissions provide no evidence of a supported way for this build to use Instagram passkeys in its own WKWebView. The binary imports WKWebView, SFSafariViewController and ASWebAuthenticationSession. Imports and help text cannot identify which branch runs for a particular person. No signed-in SocialLite challenge was tested.

<details>
<summary>REA inspection records</summary>

| Observation | Evidence ID |
| --- | --- |
| Bundle metadata | `ev_028fcecb70c9b08a4bee77716e65403084f95fba7692bc2fe48dead6f7523c36` |
| Code-signing entitlements | `ev_1c05673ae81f93b41a459e43f8031d24a6c3d3dd897be38a2210652016db5a5a` |
| English login instructions | `ev_bded50cd8b72b54346f9edc6def14870fa185fdf0037b767a16ca391cffc2d7e` |
| Mach-O imports, partial inventory | `ev_2dc4442d3308553b0b704349aebcaaaa8c3ba3689eda210d1f8d82f17d9496dd` |

</details>

## What would enable passkeys in Eject’s own tab?

[WebKit explains the two supported cases](https://bugs.webkit.org/show_bug.cgi?id=250912). Eject’s local iOS provisioning profile has neither permission.

1. **Website association.** Under [Apple’s WKWebView passkey guidance](https://developer.apple.com/documentation/authenticationservices/supporting-passkeys), Instagram would have to [authorize Eject in its website association file](https://developer.apple.com/documentation/xcode/supporting-associated-domains). Editing Eject’s entitlements alone cannot do this.
2. **Apple-approved browser.** [Apple’s iOS release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-16_4-release-notes) identify `com.apple.developer.web-browser` for WKWebView passkey AutoFill. [WebKit handles website authentication requests for browsers](https://developer.apple.com/documentation/authenticationservices/passkey-use-in-web-browsers). Apple distinguishes eligibility from the user’s choice of default browser. Its documentation does not say the user must select Eject as default for WebAuthn. This needs verification with an approved build. The [separate public-key credential entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser.public-key-credential) lists macOS and Mac Catalyst.

Before [applying to Apple](https://developer.apple.com/contact/request/default-browser-entitlement/), address the [browser requirements](https://developer.apple.com/documentation/xcode/preparing-your-app-to-be-the-default-browser). [Eject currently registers only its own URL scheme](../project.yml), routes only [two sites and selected sign-in hosts](../Eject/PageRoute.swift) internally and declares the full photo-library usage key that Apple disallows for browser apps. A browser build would need HTTP and HTTPS handling, a supported launch experience, direct browsing of requested destinations and a system photo picker without that key. Apple permits certain restrictions for locked-down modes. Its approval of this product is uncertain.

If Apple grants the permission, add it to the signed app, refresh the provisioning profile and test a real Instagram challenge on iPhone with the existing Eject toolbar. Buying a membership alone does not grant the entitlement.
