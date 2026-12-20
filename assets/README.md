# NEON FALL — подключение настоящих GLB-моделей

Папки и имена файлов должны быть ровно такими — игровой код уже ищет эти пути:

```
assets/
  models/
    player/
      cyberpunk_man.glb
    enemies/
      green_humanoid_robot.glb
      black_humanoid_robot.glb
  environment/
    storm_district.glb
```

## Персонаж игрока
Скачать [Cyberpunk Man Character (GLB, 1.7 MB)](https://mint.gg/free-3d-models/cyberpunk-man-character).
Лицензия CC0 1.0; модель содержит встроенные текстуры. Скачанный файл переименовать в `cyberpunk_man.glb` и положить в `assets/models/player/`.

## Обычные враги
Скачать [Green Humanoid Robot (GLB, 1.7 MB)](https://mint.gg/free-3d-models/green-humanoid-robot).
Лицензия CC0 1.0; встроенные текстуры. Переименовать в `green_humanoid_robot.glb` и положить в `assets/models/enemies/`.

## Усиленные враги
Скачать [Black Humanoid Robot (GLB, 2.1 MB)](https://mint.gg/free-3d-models/black-humanoid-robot).
Лицензия CC0 1.0; встроенные текстуры. Переименовать в `black_humanoid_robot.glb` и положить в `assets/models/enemies/`.

## Окружение
Скачать [Afterglow — Storm District (GLB, 24.4 MB)](https://willitblender.dev/assets/6830b7dc-86ed-414e-9ac9-7b413d7f98e1).
Лицензия CC0. Это большая статичная сцена города с PBR/emissive материалами и collision proxies. Она пока указана как целевой ассет и не включена автоматически: перед заменой процедурной арены нужно проверить её origin, масштаб и коллизии в Godot.

## Важные ограничения этих первых моделей
- Три модели персонажей Mint — статичные GLB: они не содержат скелета и клипов анимации. Код подхватывает их как реальные 3D-меши, но ходьба/атака пока не будут иметь скелетной анимации.
- Для полноценной анимации следующим шагом подключим rigged персонажа и врагов из [Quaternius Cyberpunk Game Kit](https://quaternius.com/packs/cyberpunkgamekit.html) (CC0, glTF/FBX/OBJ/Blend; анимированный персонаж и враги). Этот набор более стилизованный и low-poly, поэтому смешивать его с реалистичными Mint-моделями без визуальной переработки не стоит.
- GLB-файлы не добавлены в Git-репозиторий автоматически: внешние хранилища блокируют прямую загрузку в эту среду. После помещения файлов в указанные папки Godot импортирует их при следующем открытии проекта.
- Если GLB отсутствует или не импортируется, игра автоматически оставляет прежнюю процедурную модель, чтобы проект не перестал запускаться.
