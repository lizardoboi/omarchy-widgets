# Container Pet

Тамагочи в баре Omarchy, который живёт за счёт ваших контейнеров в docker и
podman. Сломался контейнер — питомец заболел. Стоит больным слишком долго —
начал голодать и прислал уведомление.

![Container Pet](screenshot.png)

- **ЛКМ** — открыть карточку питомца.
- **ПКМ** — обновить список контейнеров.
- В карточке: запуск, остановка и restart каждого контейнера, кнопка **Feed**
  (перезапускает больные контейнеры) и **Refresh**.
- Контейнеры, которые публикуют веб-порт, показываются кликабельными
  чипами — клик открывает сервис в браузере.

## Лицо

| Лицо | Что случилось |
| --- | --- |
| `(◕‿◕)` | все контейнеры запущены и здоровы |
| `(¬_¬)` | кто-то упал или перезапускается |
| `(x_x)` | кто-то голодает дольше `hungryMinutes` |
| `(－_－)` | контейнеров нет или все остановлены |
| `(×_×)` | docker/podman не установлен или демон недоступен |

## Зависимости

- Omarchy с баром Quickshell.
- `docker` или `podman` (rootless podman тоже работает).
- `jq`.
- Для docker без root: пользователь должен быть в группе `docker`; podman
  работает от пользователя.

## Установка

```bash
git clone https://github.com/lizardoboi/omarchy-widgets.git ~/.local/share/omarchy-widgets
ln -s ~/.local/share/omarchy-widgets/containerpet ~/.config/omarchy/plugins/lizardoboi.containerpet

omarchy plugin enable lizardoboi.containerpet
omarchy bar put lizardoboi.containerpet --section right
```

## Настройки

Настраиваются через `omarchy bar set` или в панели настроек бара:

```bash
omarchy bar set lizardoboi.containerpet refreshSec 5
omarchy bar set lizardoboi.containerpet hungryMinutes 10
```

- `refreshSec` — как часто опрашивать контейнеры (2–60 секунд, по умолчанию 5).
- `hungryMinutes` — через сколько минут больной контейнер считается
  голодным и питомец присылает уведомление (1–120, по умолчанию 10).

## Ссылки на сервисы

В карточку попадают только TCP-порты, которые не входят в небольшой
blocklist инфраструктурных портов (22, 53, 3306, 5432, 6379, 27017 и т.п.).
Всё остальное считается веб-сервисом: `0.0.0.0` и `::` заменяются на
`127.0.0.1`, ссылка открывается через `omarchy-launch-browser`.

## IPC

Виджет отвечает на команды:

```bash
omarchy-shell lizardoboi.containerpet toggle   # открыть/закрыть карточку
omarchy-shell lizardoboi.containerpet open     # открыть
omarchy-shell lizardoboi.containerpet refresh  # обновить сейчас
```

Удобно повесить на хоткей, например в `~/.config/hypr/bindings.conf`.

## Как это работает

`collect.sh` делает один снимок в JSON: определяет доступный рантайм,
читает `docker ps -a` или `podman ps -a` и отдаёт список контейнеров с
состоянием, статусом, рестартами и опубликованными портами. Виджет
опрашивает скрипт по таймеру и больше ничего не делает — никаких демонов и
фоновых сервисов.
