# Конвертер деревьев Newick в Graphviz DOT на Elixir

Программа читает текстовый файл с деревом в скобочной нотации Newick с именами листьев и необязательными длинами ветвей. Собственный лексер и рекурсивный парсер на сопоставлении с образцом разбирают структуру дерева и автоматически нумеруют безымянные внутренние узлы (`node_1`, `node_2`, ...). На выходе формируется `.dot`-файл с описанием взвешенного ориентированного графа `digraph G`.

## Запуск

```bash
elixir src/main.exs examples/tree.nwk examples/tree.dot
```

Содержимое сгенерированного `examples/tree.dot`:

```dot
digraph G {
  rankdir=LR;
  "node_1" [label="node_1", shape=ellipse];
  "node_2" [label="node_2", shape=ellipse];
  "Human" [label="Human", shape=box];
  "Chimp" [label="Chimp", shape=box];
  "Rodents" [label="Rodents", shape=ellipse];
  "Mouse" [label="Mouse", shape=box];
  "Rat" [label="Rat", shape=box];
  "Zebrafish" [label="Zebrafish", shape=box];

  "node_1" -> "node_2" [label="0.15"];
  "node_2" -> "Human" [label="0.12"];
  "node_2" -> "Chimp" [label="0.10"];
  "node_1" -> "Rodents" [label="0.20"];
  "Rodents" -> "Mouse" [label="0.35"];
  "Rodents" -> "Rat" [label="0.32"];
  "node_1" -> "Zebrafish";
}
```