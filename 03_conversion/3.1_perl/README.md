# Конвертер плейлистов M3U8 в CUE Sheet на Perl

Программа читает файл расширенного плейлиста `.m3u8` с тегами `#EXTM3U` и `#EXTINF` и имя целевого аудиофайла. Для каждого трека извлекаются исполнитель, название и длительность, после чего рассчитываются накопленные смещения с переводом секунд в CD-фреймы (`MM:SS:FF`, 75 фреймов/сек). Результат сохраняется в валидный `.cue`-файл с блоками `TRACK`, `PERFORMER`, `TITLE` и `INDEX 01`.

## Запуск

```bash
perl src/main.pl examples/playlist.m3u8 examples/mix.cue mix.wav
```

Содержимое сгенерированного `examples/mix.cue`:

```cue
REM GENERATED FROM examples/playlist.m3u8
TITLE "Converted Mix"
FILE "mix.wav" WAVE
  TRACK 01 AUDIO
    TITLE "Latch"
    PERFORMER "Disclosure"
    INDEX 01 00:00:00
  TRACK 02 AUDIO
    TITLE "\"Around the World\""
    PERFORMER "Daft Punk"
    INDEX 01 03:35:30
  TRACK 03 AUDIO
    TITLE "10%"
    PERFORMER "Kaytranada"
    INDEX 01 06:53:45
  TRACK 04 AUDIO
    TITLE "Delilah"
    PERFORMER "Fred again.."
    INDEX 01 10:55:45
```
