# Requirements

## Problem
Each received item needs a photo showing item name, weight, date, time and location.
Today this takes either repeated menu edits in a timestamp app, or a second photo editor.

## Version 1
- Take the photo first, then enter details.
- Stamp item, weight, location name, date, time and GPS coordinates on the
  photo, as plain text with no background.
- Location name is editable (default "Kailasa Thiruvannamalai"). Coordinates
  come from the phone and cannot be edited.
- The street address is stored in the photo's metadata, not drawn on it.
- Date, time and location are those of the capture, not of the save. Retake if
  more than 2 minutes pass before the location is read.
- Precise location is required. Decimals use a dot; commas are rejected.
- Pinch to zoom the photo before saving.
- View previously saved photos inside the app.
- Save the stamped photo to the gallery, then return to the camera.
- Android 12 and newer (releases from the last 5 years).
- Shipped as an APK to 2-3 users. Data stays on each phone.

## Added in 1.2.0
- Home screen with Take photo and Gallery tiles. The camera reopens after Save.
- Text position: four corners or center, moved as one block, previewed before
  saving and remembered.
- Uses the phone's camera. Its own watermark must be turned off.
- Refuses a photo if the phone clock differs from the location time by more
  than 10 minutes.

## Changed in 1.3.0
- Activation keys removed.
- Item name and weight (with its unit) are typed into plain text fields; the
  item list and unit dropdown are removed.
- Gallery photos can be swiped through and zoomed.
- Orange and white theme and logo from ask.nithyananda.ai. Light only.

## Not in version 1
- Accounts, sync between users, reports.
- Reading the weight from the scale. Possible later, offline, as a pre-fill to confirm.

## Open
- Starting item list.
