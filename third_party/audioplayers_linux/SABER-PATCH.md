# Why this copy exists

This is `audioplayers_linux` 4.3.0 from pub.dev with one change, pulled
in through `dependency_overrides` in the app's `pubspec.yaml`.

Upstream plays a recording faster by sending GStreamer a seek with a
rate on it. That hands the samples to the audio sink more quickly
without touching them, so a voice note at 1.5x comes out sounding
higher — chipmunk speech. Every other platform audioplayers supports
keeps the pitch; only Linux does not.

The fix is one element: `scaletempo` goes into the audio chain, between
the panorama filter and the sink, where it stretches the audio in time
instead. It comes from `gst-plugins-good`; if it isn't installed the
chain is built exactly as it was before, so playback still works and
only the pitch rises again.

See `linux/audio_player.cc`, in the constructor. Nothing else is
changed, apart from dropping the dev dependencies and the workspace
marker from `pubspec.yaml`, neither of which applies outside upstream's
own repository.

When upstream adds this (there is no release with it as of 4.3.0, the
current version), this directory and the override can both go.
