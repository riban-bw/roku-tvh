# riban Tvheadend Client for Roku

riban Tvheadend Client is a Roku app for [Tvheadend](https://tvheadend.org). Use it to watch live TV from a TV guide, browse and play recordings, and manage timers. It can also play video and music from a DLNA media server, and DVDs from a drive on the server.

| | |
|---|---|
| ![Home menu](docs/screenshots/home.jpg) | ![Recordings](docs/screenshots/recordings.jpg) |
| Home menu | Recordings, with details and disk usage |
| ![TV guide grid](docs/screenshots/guide-grid.jpg) | ![TV guide list](docs/screenshots/guide-list.jpg) |
| TV guide, grid view (programmes on now in green) | TV guide, list view |
| ![Timers](docs/screenshots/timers.jpg) | ![New timer](docs/screenshots/new-timer.jpg) |
| Timers | New timer |

## Features

- **Recordings:** sort, search and A-Z jump; full details with a picture (from Tvheadend, or TMDB); resume where you stopped, shared with other Rokus and Kodi; delete; disk usage. The list follows changes on the server as they happen.
- **TV guide:** a channel list and a timeline grid, with search across all channels. Record a programme or a series, edit and cancel timers, and watch live TV.
- **Timers:** upcoming and in-progress recordings; edit times, padding and priority; add manual timers.
- **Player:** step, scan, instant replay, programme and media info, audio options and picture size.
- **Video and Music** from a DLNA (UPnP AV) media server, with gapless music through the optional proxy.
- **DVD** with the disc's own menus, from a drive on the server running the optional proxy.
- **MPEG-2 converter:** an optional proxy for the Tvheadend server that converts MPEG-2 to H.264 for Rokus that cannot show it.

## Getting started

1. Install the app on your Roku (see [Build and install](docs/developer.md#build-and-install)).
2. On first start, enter your Tvheadend server's address, and the username and password if your server needs a login.
3. Check that the Tvheadend user has the permissions listed in [Tvheadend requirements](docs/user-guide.md#tvheadend-requirements).

## Documentation

- [User guide](docs/user-guide.md): using the app, its settings, and setting up the server (Tvheadend, the MPEG-2 converter, DLNA and DVD).
- [Developer guide](docs/developer.md): building, sideloading, versioning, publishing, configuring the home menu, and how the code is laid out.
- [Privacy policy](docs/privacy.md) and [terms of use](docs/terms.md).

## Gratitude

If you find this app useful, feel free to make a gesture of your appreciation by [buying me a coffee](https://buymeacoffee.com/riban).
