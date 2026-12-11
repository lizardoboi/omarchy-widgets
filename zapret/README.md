# Zapret

Виджет для бара Omarchy: включает и выключает обход DPI на базе
[zapret-discord-youtube-linux](https://github.com/Sergeydigl3/zapret-discord-youtube-linux)
(стратегии Flowseal). Нужен для YouTube и Discord, когда VPN выключен.

- **ЛКМ** — включить / выключить.
- **ПКМ** — обновить стратегии вручную.
- Раз в сутки (около 04:00) стратегии обновляются автоматически. На время
  замены `nfqws` сервис останавливается на несколько секунд и поднимается
  обратно, если был включён.

Стратегия по умолчанию — `general_alt.bat`: она проверена на российских
провайдерах, где `general.bat` не пробивает YouTube. Поменять можно в
`~/.local/share/zapret-linux/conf.env` (`strategy=...`).

## Зависимости

- Omarchy с баром Quickshell.
- `git`, `curl`, `nftables` или `iptables`.
- `sing-box` не нужен — это отдельный виджет.

## Установка

```bash
git clone https://github.com/lizardoboi/omarchy-widgets.git ~/.local/share/omarchy-widgets
ln -s ~/.local/share/omarchy-widgets/zapret ~/.config/omarchy/plugins/lizardoboi.zapret

# 1. Пользовательская часть: адаптер Flowseal, nfqws, zapret-ctl, таймер.
~/.config/omarchy/plugins/lizardoboi.zapret/system/install-user.sh

# 2. Системная часть: systemd-юнит и узкое правило sudoers.
sudo ~/.config/omarchy/plugins/lizardoboi.zapret/system/install.sh

# 3. Добавить на бар.
omarchy bar put lizardoboi.zapret --section right
```

Первый запуск `install-user.sh` скачивает адаптер и стратегии, поэтому нужен
интернет. Если стратегия не подходит провайдеру, выбери другую:

```bash
cd ~/.local/share/zapret-linux
./service.sh config edit
```

## Что куда ставится

| Путь | Что это |
| --- | --- |
| `~/.config/omarchy/plugins/lizardoboi.zapret` | сам плагин (симлинк на репозиторий) |
| `~/.local/share/zapret-linux` | адаптер Flowseal и скачанные стратегии |
| `~/.local/bin/zapret-ctl` | помощник: status / toggle / update |
| `~/.config/systemd/user/zapret-update.timer` | ежедневное обновление стратегий |
| `/etc/systemd/system/zapret_discord_youtube.service` | сервис обхода DPI |
| `/etc/sudoers.d/zapret-widget` | разрешает виджету только start/stop/restart сервиса |

## Журналы

```bash
systemctl status zapret_discord_youtube
journalctl -u zapret_discord_youtube -n 50
tail -n 50 ~/.cache/zapret-widget/update.log
```

## Удаление

```bash
sudo ~/.config/omarchy/plugins/lizardoboi.zapret/system/uninstall.sh
systemctl --user disable --now zapret-update.timer
rm -f ~/.local/bin/zapret-ctl \
      ~/.config/systemd/user/zapret-update.service \
      ~/.config/systemd/user/zapret-update.timer
```

Данные в `~/.local/share/zapret-linux` и `~/.cache/zapret-widget` остаются,
их можно удалить вручную.
