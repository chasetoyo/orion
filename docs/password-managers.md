# Password managers

How Bitwarden, iCloud Passwords and Google Password Manager know that a saved
login belongs to Orion.

Orion has no domain of its own, so its logins are tied to the Firebase project's own
domain, `perseus-b1d4c.firebaseapp.com`. That is the name people see in their
password manager. Changing it later leaves saved logins under the old name.

---

## The domain's side

Firebase Hosting serves `hosting/public/.well-known/`:

| File | Read by | Says |
|---|---|---|
| `apple-app-site-association` | iOS | team ID and bundle ID of the app |
| `assetlinks.json` | Android | package name and signing key fingerprint |

`firebase.json` sets `appAssociation` to `NONE`, or Hosting may serve files of
its own in place of these. Publish a change with:

```sh
firebase deploy --only hosting --project perseus-b1d4c
```

Everything in `hosting/public` is public. The rest of it is the
[website](website.md), so the same command publishes that too.

`assetlinks.json` lists the **debug** key, which is what signs Android release
builds today. When Android gets a real release key, add its SHA-256 fingerprint
to the list and publish again. If Google Play signs the app, use the
fingerprint from the Play Console.

## The app's side

* **iOS** needs the Associated Domains entitlement,
  `webcredentials:perseus-b1d4c.firebaseapp.com`. Apple fetches the file when
  the app is installed or updated, so publish it before installing.
* **Android** points at the file with `asset_statements` in the manifest.
  Bitwarden matches Android apps by package, `androidapp://com.chasetoyo.orion`,
  and reads `assetlinks.json` only for passkeys.
* **The fields** carry autofill hints. An email field uses
  `emailAutofillHints`: iOS reads only the first hint and has no
  `newUsername`, so `username` leads.
* **Saving** is asked for by `AuthGate` when a session starts. A rejected login
  is never offered.
