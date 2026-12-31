#!/usr/bin/env sh
# Runs before every `firebase deploy` of the website. Stops one that would
# publish a page with a blank, such as {{CONTACT_EMAIL}}, still in it.
if grep -rn '{{' hosting/public; then
  echo 'Fill in the blanks above before publishing.' >&2
  exit 1
fi
