# Конвертер библиографии BibTeX в RIS на Scala

Программа читает `.bib`-файл с записями типов `@article`, `@book` и `@inproceedings`. Ручной парсер разбирает поля с учётом вложенных фигурных скобок `{...}` и кавычек `"..."`, разбивает список авторов по `and` на отдельные теги `AU  -` и разделяет диапазоны страниц на `SP` и `EP`. Результат записывается в файл формата `.ris` со стандартными тегами и закрывающим `ER  -`.

## Запуск

```bash
scalac src/main.scala
scala Main examples/refs.bib examples/refs.ris
```

Содержимое сгенерированного `examples/refs.ris`:

```text
TY  - JOUR
ID  - knuth1984
AU  - Knuth, Donald E.
AU  - van Rossum, Guido
TI  - Literate Programming in TeX
PY  - 1984
JO  - The Computer Journal
VL  - 27
SP  - 97
EP  - 111
ER  - 

TY  - BOOK
ID  - cormen2009
AU  - Cormen, Thomas H.
AU  - Leiserson, Charles E.
AU  - Rivest, Ronald L.
TI  - Introduction to Algorithms
PY  - 2009
PB  - MIT Press
SP  - 1
EP  - 1292
ER  - 

TY  - CONF
ID  - vaswani2017
AU  - Vaswani, Ashish
AU  - Shazeer, Noam
TI  - Attention Is All You Need
PY  - 2017
JO  - Advances in Neural Information Processing Systems
VL  - 30
SP  - 5998
EP  - 6008
ER  - 
```