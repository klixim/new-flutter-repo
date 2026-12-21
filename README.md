# Студенты (Flutter Web + Mobile + GetX + Firebase)

Учебное приложение на **Flutter** (Web, Android, iOS) с управлением состоянием на **GetX (`.obs` / `Obx`)**, **HTTP-запросами** к REST API Firebase и поддержкой **Firebase Realtime Database** / **Firebase Auth** (GitHub, Google, анонимный гость).

---

## 1. Структура репозитория

- `mobile/` — единое Flutter-приложение (Web, Android, iOS):
  - `lib/controllers/students_controller.dart` — `StudentsController` (`GetxController`) с реактивными переменными `.obs` и HTTP GET/POST-запросами (`package:http`) к REST API Firebase;
  - `lib/main.dart` — интерфейс на `GetMaterialApp`, `GetView<StudentsController>` и `Obx`;
  - `web/` — конфигурация Flutter Web (`index.html`, `manifest.json`, иконки);
  - `android/`, `ios/` — нативные проекты;
  - `test/widget_test.dart` — тесты GetX UI и HTTP REST-клиента.
- `setup/database.rules.json` — правила безопасности для Firebase Realtime Database.
- `.github/workflows/build_and_publish.yml` — GitHub Actions: сборка и публикация **Flutter Web** на GitHub Pages, а также сборка Android APK.

---

## 2. Запуск Flutter Web и мобильного приложения

### Локальный запуск (при установленном Flutter SDK)
```powershell
cd mobile
flutter pub get
flutter run -d chrome
```

Для запуска на Android-устройстве или эмуляторе:
```powershell
cd mobile
flutter run
```

### Публикация на GitHub Pages (через GitHub Actions)
Веб-версия собирается автоматически командой `flutter build web --release --base-href "/new-flutter-repo/"` при каждом push в ветку `main`.

Чтобы GitHub Pages отображал сборку из Actions:
1. Откройте репозиторий на GitHub: **Settings → Pages**.
2. В разделе **Build and deployment → Source** выберите **GitHub Actions**.
3. После завершения workflow `Flutter Web Deploy & Android Build` сайт откроется по адресу:
   **[https://klixim.github.io/new-flutter-repo/](https://klixim.github.io/new-flutter-repo/)**

---

## 3. Режимы работы с базой данных (GetX `.obs` + HTTP / Realtime)

| Вариант | Чтение | Добавление | Что происходит при записи из другой вкладки |
| --- | --- | --- | --- |
| **Firebase · без Realtime (HTTP)** | `http.get()` к `lab_students.json` | `http.post()` к `lab_students.json` | Список обновляется вручную кнопкой «Обновить список (HTTP GET)» |
| **Firebase · с Realtime** | `latest.onValue.listen()` | `students.push().set()` | Мгновенная синхронизация во всех открытых вкладках и устройствах |

---

## 4. Настройка Firebase для проекта `students-reg-90638`

1. В [Firebase Console](https://console.firebase.google.com/) откройте **Build → Realtime Database → Rules**, вставьте содержимое `setup/database.rules.json` и нажмите **Publish**.
2. В **Build → Authentication → Sign-in method** включите:
   - **Anonymous** (гостевой вход в один клик);
   - **Google**;
   - **GitHub** (указав Client ID и Client Secret OAuth-приложения GitHub с callback `https://students-reg-90638.firebaseapp.com/__/auth/handler`).
3. В **Build → Authentication → Settings → Authorized domains** добавьте домен GitHub Pages:
   ```text
   klixim.github.io
   ```
4. Для сборки Android с Google Sign-In поместите `google-services.json` в `mobile/android/app/`.

## 5. Веб-пуши и проверка в фоне

1. В настройках проекта Firebase откройте **Cloud Messaging → Web Push certificates**. Скопируйте публичный VAPID-ключ. Для GitHub Pages задайте переменную репозитория **Settings → Secrets and variables → Actions → Variables** с именем `FIREBASE_WEB_VAPID_KEY`. Для локальной проверки запустите из `mobile/`:

   ```powershell
   flutter run -d chrome --web-port=8080 --dart-define=FIREBASE_WEB_VAPID_KEY=<публичный-ключ>
   ```

2. Для записи меток добавьте ветку `web_push_diagnostics` из `setup/database.rules.json` в правила существующей Realtime Database и опубликуйте их. В приложении войдите в Firebase, например как гость. Правила дают пользователю доступ только к меткам под его UID.
3. В блоке «Уведомления и навигация» нажмите «Включить веб-пуши», разрешите уведомления и скопируйте FCM-токен. Если браузер тихо блокирует запрос или сохраняет предыдущий отказ, откройте значок настроек слева от адреса сайта, измените разрешение для «Уведомлений» или сбросьте его и нажмите кнопку снова.
4. В Firebase Console откройте **Messaging** (раздел **DevOps & Engagement** или **Engage**). Создайте черновик уведомления с заголовком и текстом, нажмите **Send test message**, добавьте скопированный токен и нажмите **Test**. При активной вкладке текст появится в приложении. Для фонового теста закройте другие вкладки приложения и сверните окно или переключитесь на вкладку Firebase Console перед отправкой. [Руководство Firebase](https://firebase.google.com/codelabs/firebase-fcm-flutter)
5. В Realtime Database проверьте `web_push_diagnostics/<UID>/lastBackgroundPushAt`. Worker обновляет эту серверную метку при обработке фонового сообщения. Повторите тест после остановки worker браузером, оставив приложение в фоне.
6. Для проверки `setInterval` нажмите «Проверить таймер worker», затем сверните окно. Worker сразу запишет `lastIntervalAt` и попробует обновлять метку каждые 5 секунд в течение минуты. Закройте инспектор worker перед проверкой. Браузер может остановить worker в простое, и таймер остановится вместе с ним. Для проверки пробуждения отправьте ещё один тестовый пуш и проверьте `lastBackgroundPushAt`. [Жизненный цикл service worker](https://developer.mozilla.org/en-US/docs/Web/API/ServiceWorkerGlobalScope)
