# Building The Last Vespers APK on GitHub Actions

This project includes a ready-to-run workflow at `.github/workflows/build-android-apk.yml`.
It uses **Godot 3.5.3-stable** headless + official Android export templates on `ubuntu-latest`.

## Steps
1. Unzip this archive and push the contents of `TheLastVespers/` (including the hidden `.github/` folder) to a GitHub repository.
2. Open the **Actions** tab on GitHub.
   - The build runs automatically on every push to `main` or `master`.
   - You can also click **Build Android APK (Godot 3.5) → Run workflow** manually.
3. When the job completes (~2–3 minutes; faster after caching), download **`TheLastVespers-Android-APK`** from the **Artifacts** section and install `TheLastVespers.apk` on your Android phone.

## Notes
- No GitHub Secrets are required: the workflow generates a standard `debug.keystore` automatically for installable debug APKs.
- Supports both `arm64-v8a` and `armeabi-v7a` Android devices in immersive landscape mode.
- Uses `GLES2` with `fallback_to_gles2=true` and automatically enables `TouchControls` on Android.
