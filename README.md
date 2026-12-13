# Omarchy widgets

Custom bar widgets for [Omarchy](https://github.com/omacom-io/omarchy).

## Widgets

- **zapret** — one-click DPI bypass for YouTube and Discord (Flowseal's
  `zapret-discord-youtube-linux`), with a daily strategy update.
  See [zapret/README.md](zapret/README.md).
- **containerpet** — a tamagotchi that lives off your docker/podman
  containers: gets sick when one crashes, starves when it stays broken, and
  links straight to web services running in containers.
  See [containerpet/README.md](containerpet/README.md).

Each widget is a separate Omarchy plugin directory with `manifest.json`,
`BarWidget.qml` and, where needed, its own `system/` setup scripts.
