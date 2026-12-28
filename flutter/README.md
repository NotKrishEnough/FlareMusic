# FlareMusic Flutter UI

This directory contains the Flutter presentation layer for the premium redesign.

## Architecture

- Flutter owns the presentation layer and navigation.
- The Android host remains responsible for Media3 playback, the media session, background playback, notifications, and existing account integrations.
- Flutter communicates with the Android host through the channel `com.xin.flaremusic/player`.

## Current status

This is the UI migration foundation. It is intentionally isolated from the existing Android launcher until the Flutter SDK/add-to-app host is configured and the native bridge is wired and tested. The existing Android app remains the working build during this stage.

## Flutter setup

Run `flutter pub get` from this directory, then `flutter analyze` and `flutter test`.
