(* Чтение всех токенов из ASCII PGM с пропуском комментариев '#' *)
let read_tokens path =
  let ic = open_in path in
  let rec loop acc =
    match input_line ic with
    | line ->
        let clean =
          match String.index_opt line '#' with
          | Some idx -> String.sub line 0 idx
          | None -> line
        in
        let parts =
          clean
          |> String.split_on_char ' '
          |> List.concat_map (String.split_on_char '\t')
          |> List.concat_map (String.split_on_char '\r')
          |> List.filter (fun s -> String.length s > 0)
        in
        loop (List.rev_append parts acc)
    | exception End_of_file ->
        close_in ic;
        List.rev acc
  in
  loop []

let parse_pgm path =
  let tokens = read_tokens path in
  match tokens with
  | magic :: w_s :: h_s :: max_s :: rest ->
      if magic <> "P2" then
        failwith (Printf.sprintf "Ожидался формат P2, получено '%s'" magic);
      let w = int_of_string w_s in
      let h = int_of_string h_s in
      let maxval = int_of_string max_s in
      if w < 2 || h < 2 then
        failwith "Изображение должно быть размером минимум 2x2 пикселя.";
      let expected = w * h in
      let values = Array.of_list (List.map int_of_string rest) in
      if Array.length values < expected then
        failwith
          (Printf.sprintf "Недостаточно пикселей: ожидалось %d, получено %d"
             expected (Array.length values));
      let grid =
        Array.init h (fun y -> Array.init w (fun x -> values.(y * w + x)))
      in
      (w, h, maxval, grid)
  | _ -> failwith "Некорректный заголовок PGM-файла."

(* Алгоритм марширующих квадратов (Marching Squares) для ячейки 2x2 *)
let cell_segments x y tl tr br bl threshold =
  let fx = float_of_int x in
  let fy = float_of_int y in
  (* Середины четырёх рёбер ячейки *)
  let top    = (fx +. 0.5, fy) in
  let right  = (fx +. 1.0, fy +. 0.5) in
  let bottom = (fx +. 0.5, fy +. 1.0) in
  let left   = (fx,        fy +. 0.5) in

  let bit v = if v >= threshold then 1 else 0 in
  let mask =
    (bit tl lsl 3) lor (bit tr lsl 2) lor (bit br lsl 1) lor (bit bl)
  in
  let center_avg = float_of_int (tl + tr + br + bl) /. 4.0 in
  let th_f = float_of_int threshold in

  match mask with
  | 0 | 15 -> []
  | 1 | 14 -> [ (left, bottom) ]
  | 2 | 13 -> [ (bottom, right) ]
  | 3 | 12 -> [ (left, right) ]
  | 4 | 11 -> [ (top, right) ]
  | 5 ->
      (* Седловой случай: tr и bl >= T; разрешаем по среднему значению центра *)
      if center_avg >= th_f then [ (top, left); (bottom, right) ]
      else [ (top, right); (left, bottom) ]
  | 6 | 9 -> [ (top, bottom) ]
  | 7 | 8 -> [ (top, left) ]
  | 10 ->
      (* Седловой случай: tl и br >= T; разрешаем по среднему значению центра *)
      if center_avg >= th_f then [ (top, right); (left, bottom) ]
      else [ (top, left); (bottom, right) ]
  | _ -> []

let build_contours w h grid threshold =
  let acc = ref [] in
  for y = 0 to h - 2 do
    for x = 0 to w - 2 do
      let tl = grid.(y).(x) in
      let tr = grid.(y).(x + 1) in
      let br = grid.(y + 1).(x + 1) in
      let bl = grid.(y + 1).(x) in
      let segs = cell_segments x y tl tr br bl threshold in
      acc := List.rev_append segs !acc
    done
  done;
  List.rev !acc

let write_svg path w h segments =
  let oc = open_out path in
  let vb_w = float_of_int w in
  let vb_h = float_of_int h in
  Printf.fprintf oc
    "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"-0.5 -0.5 %.1f %.1f\" width=\"400\" height=\"400\">\n"
    vb_w vb_h;
  Printf.fprintf oc
    "  <rect x=\"-0.5\" y=\"-0.5\" width=\"%.1f\" height=\"%.1f\" fill=\"#ffffff\"/>\n"
    vb_w vb_h;
  Printf.fprintf oc
    "  <g stroke=\"#1a73e8\" stroke-width=\"0.12\" stroke-linecap=\"round\">\n";
  List.iter
    (fun ((x1, y1), (x2, y2)) ->
      Printf.fprintf oc
        "    <line x1=\"%.2f\" y1=\"%.2f\" x2=\"%.2f\" y2=\"%.2f\"/>\n"
        x1 y1 x2 y2)
    segments;
  Printf.fprintf oc "  </g>\n";
  Printf.fprintf oc "</svg>\n";
  close_out oc

let () =
  let input_path = if Array.length Sys.argv > 1 then Sys.argv.(1) else "examples/shape.pgm" in
  let output_path = if Array.length Sys.argv > 2 then Sys.argv.(2) else "examples/contours.svg" in
  let threshold =
    if Array.length Sys.argv > 3 then int_of_string Sys.argv.(3) else 128
  in
  try
    let w, h, maxval, grid = parse_pgm input_path in
    if threshold < 0 || threshold > maxval then
      Printf.eprintf
        "Предупреждение: порог %d выходит за пределы диапазона [0, %d].\n"
        threshold maxval;
    let segments = build_contours w h grid threshold in
    write_svg output_path w h segments;
    Printf.printf "Входное изображение: %s (%dx%d, maxval=%d)\n" input_path w h maxval;
    Printf.printf "Порог яркости T:     %d\n" threshold;
    Printf.printf "Построено отрезков:  %d\n" (List.length segments);
    Printf.printf "SVG сохранён в:      %s\n" output_path
  with
  | Sys_error msg ->
      Printf.eprintf "Ошибка ввода-вывода: %s\n" msg;
      exit 1
  | Failure msg ->
      Printf.eprintf "Ошибка обработки PGM: %s\n" msg;
      exit 1