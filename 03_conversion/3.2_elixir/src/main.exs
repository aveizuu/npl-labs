defmodule NewickToDot do
  # Лексер на сопоставлении с образцом
  def tokenize(input) do
    input
    |> String.graphemes()
    |> do_tokenize([], "")
  end

  defp do_tokenize([], acc, ""), do: Enum.reverse(acc)
  defp do_tokenize([], acc, buf), do: Enum.reverse([{:text, buf} | acc])

  defp do_tokenize([ch | rest], acc, buf) when ch in [" ", "\t", "\n", "\r"] do
    acc = flush_buf(acc, buf)
    do_tokenize(rest, acc, "")
  end

  defp do_tokenize(["(" | rest], acc, buf),
    do: do_tokenize(rest, [:lparen | flush_buf(acc, buf)], "")

  defp do_tokenize([")" | rest], acc, buf),
    do: do_tokenize(rest, [:rparen | flush_buf(acc, buf)], "")

  defp do_tokenize(["," | rest], acc, buf),
    do: do_tokenize(rest, [:comma | flush_buf(acc, buf)], "")

  defp do_tokenize([":" | rest], acc, buf),
    do: do_tokenize(rest, [:colon | flush_buf(acc, buf)], "")

  defp do_tokenize([";" | rest], acc, buf),
    do: do_tokenize(rest, [:semicolon | flush_buf(acc, buf)], "")

  defp do_tokenize([ch | rest], acc, buf),
    do: do_tokenize(rest, acc, buf <> ch)

  defp flush_buf(acc, ""), do: acc
  defp flush_buf(acc, buf), do: [{:text, buf} | acc]

  # Рекурсивный парсер скобочной записи Newick
  def parse(tokens) do
    {tree, rest} = parse_subtree(tokens)

    case rest do
      [:semicolon] -> {:ok, tree}
      [] -> {:error, "Отсутствует завершающий символ ';' в конце строки Newick."}
      other -> {:error, "Неожиданные токены после корня дерева: #{inspect(other)}"}
    end
  end

  defp parse_subtree([:lparen | rest]) do
    {children, rest} = parse_children(rest, [])
    {name, rest} = parse_opt_name(rest)
    {weight, rest} = parse_opt_weight(rest)
    {{:node, name, weight, children}, rest}
  end

  defp parse_subtree([{:text, name} | rest]) do
    {weight, rest} = parse_opt_weight(rest)
    {{:node, name, weight, []}, rest}
  end

  defp parse_subtree(tokens) do
    raise "Синтаксическая ошибка рядом с токенами: #{inspect(Enum.take(tokens, 3))}"
  end

  defp parse_children(tokens, acc) do
    {child, rest} = parse_subtree(tokens)
    acc = [child | acc]

    case rest do
      [:comma | after_comma] -> parse_children(after_comma, acc)
      [:rparen | after_rparen] -> {Enum.reverse(acc), after_rparen}
      other -> raise "Ожидалась ',' или ')', получено: #{inspect(Enum.take(other, 3))}"
    end
  end

  defp parse_opt_name([{:text, name} | rest]), do: {name, rest}
  defp parse_opt_name(rest), do: {nil, rest}

  defp parse_opt_weight([:colon, {:text, weight} | rest]), do: {weight, rest}
  defp parse_opt_weight([:colon | _]), do: raise("Ожидалась длина ветви после ':'")
  defp parse_opt_weight(rest), do: {nil, rest}

  # Генерация Graphviz DOT с автонумерацией безымянных внутренних узлов
  def to_dot(tree) do
    {_root_id, nodes, edges, _counter} = collect_dot(tree, 1)

    node_lines =
      nodes
      |> Enum.reverse()
      |> Enum.map(fn {id, is_internal} ->
        shape = if is_internal, do: "ellipse", else: "box"
        "  \"#{escape(id)}\" [label=\"#{escape(id)}\", shape=#{shape}];"
      end)

    edge_lines =
      edges
      |> Enum.reverse()
      |> Enum.map(fn
        {from, to, nil} -> "  \"#{escape(from)}\" -> \"#{escape(to)}\";"
        {from, to, w} -> "  \"#{escape(from)}\" -> \"#{escape(to)}\" [label=\"#{escape(w)}\"];"
      end)

    (["digraph G {", "  rankdir=LR;"] ++ node_lines ++ [""] ++ edge_lines ++ ["}"])
    |> Enum.join("\n")
    |> Kernel.<>("\n")
  end

  defp collect_dot({:node, name, _weight, children}, counter) do
    {id, counter} =
      case name do
        nil -> {"node_#{counter}", counter + 1}
        custom -> {custom, counter}
      end

    is_internal = children != []
    nodes = [{id, is_internal}]

    {nodes, edges, counter} =
      Enum.reduce(children, {nodes, [], counter}, fn child = {:node, _, child_weight, _},
                                                     {acc_nodes, acc_edges, c} ->
        {child_id, child_nodes, child_edges, next_c} = collect_dot(child, c)
        new_edge = {id, child_id, child_weight}
        {child_nodes ++ acc_nodes, child_edges ++ [new_edge | acc_edges], next_c}
      end)

    {id, nodes, edges, counter}
  end

  defp escape(str), do: String.replace(str, "\"", "\\\"")

  def run(args) do
    input_path = Enum.at(args, 0, "examples/tree.nwk")
    output_path = Enum.at(args, 1, "examples/tree.dot")

    case File.read(input_path) do
      {:error, reason} ->
        IO.puts(:stderr, "Ошибка чтения файла '#{input_path}': #{:file.format_error(reason)}")
        System.halt(1)

      {:ok, content} ->
        try do
          tokens = tokenize(content)

          case parse(tokens) do
            {:ok, tree} ->
              dot = to_dot(tree)
              File.write!(output_path, dot)
              IO.puts("Конвертация завершена. Результат сохранён в: #{output_path}\n")
              IO.puts(dot)

            {:error, msg} ->
              IO.puts(:stderr, "Ошибка разбора Newick: #{msg}")
              System.halt(1)
          end
        rescue
          e in RuntimeError ->
            IO.puts(:stderr, "Ошибка разбора Newick: #{e.message}")
            System.halt(1)
        end
    end
  end
end

NewickToDot.run(System.argv())