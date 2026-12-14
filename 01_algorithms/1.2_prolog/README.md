# Построение гармонической цепочки треков по Колесу Камелота на Prolog

Программа работает с базой фактов `track(Title, Key, Bpm)` в нотации Колеса Камелота (`1A-12B`) и принимает стартовый трек, длину цепочки `N` и допустимый перепад темпа в процентах. Рекурсивный поиск с возвратом находит все последовательности из `N` неповторяющихся треков, где соседние треки совместимы по тональности (одинаковый ключ, сдвиг числа на `±1` по кругу или смена лада `A↔B`) и укладываются в порог по BPM. Найденные цепочки выводятся в консоль.

## Запуск

```bash
swipl -q -s src/main.pl -g main -t halt -- "Midnight Groove" 4 6
```

Результат:

```text
Старт: Midnight Groove | Длина: 4 | Допуск BPM: 6%

Найдено цепочек: 5
1) Midnight Groove (8A, 124 BPM) -> Sunset Bass (8B, 126 BPM) -> Velvet Echo (9B, 125 BPM) -> Neon Pulse (9A, 122 BPM)
2) Midnight Groove (8A, 124 BPM) -> Sunset Bass (8B, 126 BPM) -> Velvet Echo (9B, 125 BPM) -> Solar Flare (10B, 127 BPM)
3) Midnight Groove (8A, 124 BPM) -> Neon Pulse (9A, 122 BPM) -> Velvet Echo (9B, 125 BPM) -> Sunset Bass (8B, 126 BPM)
4) Midnight Groove (8A, 124 BPM) -> Neon Pulse (9A, 122 BPM) -> Velvet Echo (9B, 125 BPM) -> Solar Flare (10B, 127 BPM)
5) Midnight Groove (8A, 124 BPM) -> Neon Pulse (9A, 122 BPM) -> Night Drive (10A, 128 BPM) -> Solar Flare (10B, 127 BPM)
```
