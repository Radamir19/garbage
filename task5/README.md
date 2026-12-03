# Домашнее задание 5. Тестирование веб-интерфейса SBTS

Три теста на TypeScript и Playwright проверяют сессии, карту и торговлю. Условия воспроизведения и фактические результаты приведены в [отчёте](REPORT.md).

## Запуск

Понадобится Node.js 20 или новее. Распакуйте архив, откройте терминал в папке `task5` рядом с `package.json` и выполните команды. По умолчанию тесты обращаются к [учебному серверу](https://ruswizard.ddns.net:8091/).

```sh
npm ci
npx playwright install chromium
npm test
```

Для чистой установки Linux команда `npx playwright install --with-deps chromium` устанавливает также системные библиотеки браузера.

На проверенной версии приложения итог — **3 failed**. Ожидаемые причины падений приведены в отчёте. Один сценарий можно посмотреть в открытом окне браузера.

```sh
npx playwright test tests/trade.spec.ts --headed
```

После падения Playwright сохраняет трассу в `test-results/` и печатает команду `npx playwright show-trace` с путём к ней. В трассе доступны действия, снимки интерфейса и результат проверки.

## Локальный сервер

Для работы с выданным JAR запустите в отдельном терминале из его папки следующую команду. Вариант из Dockerfile использует Java 21.

```sh
java -jar tradingboatmodel-0.2.2-SNAPSHOT.jar
```

Когда приложение откроется по адресу `http://localhost:8091`, запустите тесты из папки проекта с переменной `BASE_URL`.

**PowerShell**

```powershell
$env:BASE_URL = "http://localhost:8091"
npm test
```

**Linux или macOS**

```sh
BASE_URL=http://localhost:8091 npm test
```
