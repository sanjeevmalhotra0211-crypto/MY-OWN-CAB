# My Own Cab - Flutter app (passenger + driver in one app)

Builds on GitHub Actions. You do not need Flutter on your computer.

## 1. Upload to GitHub
Create a new GitHub repository, unzip this package and upload everything (drag and drop the folders) to the `main` branch.
IMPORTANT: the hidden folder `.github/workflows/build-apk.yml` must be in the repo. If it did not upload, in GitHub click Add file -> Create new file, type the name `.github/workflows/build-apk.yml` and paste the content of that file.

## 2. Firebase (free OTP login)
1. Go to console.firebase.google.com, create a project.
2. Authentication -> Sign-in method -> enable **Phone**.
3. Project settings -> Add app -> **Android**, package name: `in.myowncab.my_own_cab`. You can skip downloading google-services.json.
4. From Project settings -> General, note: **Project ID**, **Web API Key** (FB_API_KEY), **Android App ID** (FB_APP_ID, looks like 1:123:android:abc), **Sender ID** (project number).
5. For testing add test numbers under Authentication -> Phone -> "Phone numbers for testing" (unlimited, free).
6. Add the SHA-1 and SHA-256 fingerprints of the build (see step 4 below) in Project settings -> your Android app.
Note: Firebase's free SMS quota in India is small. Check current limits on Firebase pricing page before going live.

## 3. GitHub secrets
Repo -> Settings -> Secrets and variables -> Actions -> New secret:
- `API_BASE`  = `https://yourdomain.com/api/index.php`   (admin panel API URL, must be https)
- `FB_API_KEY`, `FB_APP_ID`, `FB_SENDER_ID`, `FB_PROJECT_ID`
- `DEBUG_KEYSTORE_BASE64` (recommended, so the fingerprint stays the same every build). Create once on any computer:
  `keytool -genkey -v -keystore debug.keystore -alias androiddebugkey -storepass android -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"`
  then `base64 -w0 debug.keystore` and paste the output as the secret.

## 4. Build
Actions tab -> "Build My Own Cab APK" -> Run workflow. When done, download `my-own-cab-apk` from Artifacts. The log prints SHA-1/SHA-256: add them in Firebase, then run the build again if OTP fails.

## Notes
- Maps use OpenStreetMap (free). Destination search uses Nominatim (free, light usage only).
- Notifications are in-app (checked every 30 seconds while the app is open). Background push via FCM is not included yet.
- The wallet recharge opens Cashfree's secure page inside the app.

## App icon and logo
- Splash screen uses your full logo on a dark background (assets/logo_full.png).
- App icon is the location pin. Light mode: white background. Dark mode: dark background. Android 13+ "Themed icons" also works (monochrome pin).
- Some phone launchers do not switch the icon with dark mode; then they show the dark version.

## New in this version
- Big map with fast as-you-type place search (Photon / OpenStreetMap, India only) for pickup and drop. Pickup can be typed.
- Nearby bikes, autos and cabs on the map (professional top-view icons that rotate with direction).
- Searching screen with radar and a pointer on every captain who received your request (nearest 3 first, then next 3 every 15 seconds).
- Ride accepted screen with captain photo, name, vehicle number, PIN, ETA, call and chat.
- Chat between passenger and driver: text, location, photo / screenshot. Admin can read every chat inside the ride page.
- Driver photo is compulsory at registration.
- Bell for drivers on new request, chime for passenger when a captain accepts, soft tone when search starts.
- Push notifications with sound when the app is closed (needs the Firebase service account in the admin panel, see admin README).

## Honest limits of this version
- When the driver app is closed, the ride request comes as a loud notification with the bell sound on the phone. Tapping it opens the big Accept screen. A popup drawn over other apps is not included.
- Free in-app voice calling (WebRTC) is not included. Use the Call button (normal phone call) and chat.
- Public free map, search and route servers (OpenStreetMap, Photon, OSRM) are meant for light use. For many users switch to a paid map provider.
- Drivers appear on the map only while their app is open. A driver who closed the app can still get requests (last known location is used for 30 minutes).
