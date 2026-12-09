# Зеркало на Community git (I2P)

Официальный GitHub-репозиторий: https://github.com/MetanoicArmor/gui-i2pd  

Зеркало в сети I2P: http://git.community.i2p/Metanoic_Armor/gui-i2pd

## Требования

- Работающий **i2pd** (или другой I2P-доступ к `git.community.i2p`)
- HTTP-прокси к скрытому сервису (часто порт **4444** на `127.0.0.1`)

## Безопасная отправка

**Не** сохраняйте логин и пароль в URL remote, в `git config` репозитория и не коммитьте их в файлы.

### bash / zsh

```bash
chmod +x scripts/sync-community-i2p-git.sh
I2P_HTTP_PROXY=http://127.0.0.1:4444 \
I2P_GIT_USER='ваш_логин' \
I2P_GIT_PASSWORD='ваш_пароль' \
./scripts/sync-community-i2p-git.sh
```

### PowerShell (встроенный терминал Cursor на macOS)

Синтаксис `VAR=value` в PowerShell **не работает**. Так:

```powershell
cd /Users/vade/GitHub/gui-i2pd
$env:I2P_HTTP_PROXY = "http://127.0.0.1:4444"
$env:I2P_GIT_USER = "ваш_логин"
$env:I2P_GIT_PASSWORD = "ваш_пароль"
bash ./scripts/sync-community-i2p-git.sh
```

Или обёртка (пароль можно ввести интерактивно):

```powershell
$env:I2P_GIT_USER = "ваш_логин"
.\scripts\sync-community-i2p-git.ps1
```

Скрипт добавит remote `community-i2p` без учётных данных, проверит дерево на типичные паттерны секретов и выполнит `git push` ветки `main` и тегов.

## Проверка без push

```bash
I2P_HTTP_PROXY=http://127.0.0.1:4444 git ls-remote http://git.community.i2p/Metanoic_Armor/gui-i2pd.git
```

Пустой вывод — пустой репозиторий на сервере, готов к первому push.