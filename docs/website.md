# Website

Three static pages in `hosting/public`, on Firebase Hosting in the
`perseus-b1d4c` project:

| Page | Needed by |
|---|---|
| `/privacy` | Both stores, and Settings > About. `/privacy#california` is the California notice |
| `/support` | App Store Connect's support URL. `/` goes here |
| `/delete-account` | Play's data safety form |

## Publishing

```sh
firebase deploy --only hosting --project perseus-b1d4c
```

`tool/check_site.sh` runs first and stops the deploy while a blank is left in a
page: `{{OPERATOR_NAME}}`, `{{CONTACT_EMAIL}}` or `{{EFFECTIVE_DATE}}`. The same
deploy publishes the [password manager files](password-managers.md).

## Before the first publish

The policy promises that a deleted account, session or track is erased within 30
days. Perseus does that in its hourly job run, so deploy a version that has it
first (`docs/deleting-data.md` in that repo).

Two settings outside the code to check: Google Analytics keeps data for at most
14 months, and Cloud Logging keeps logs for 30 days.

## Keeping it true

The policy describes what the app does today. Change it with any change to what
is collected, who receives it, or how long it is kept, and move its dates.
