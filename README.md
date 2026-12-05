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
