% База фактов: track(Название, key(Число_1_12, Лад_a_или_b), BPM).
track('Midnight Groove', key(8, a), 124).
track('Sunset Bass',     key(8, b), 126).
track('Neon Pulse',      key(9, a), 122).
track('Velvet Echo',     key(9, b), 125).
track('Night Drive',     key(10, a), 128).
track('Solar Flare',     key(10, b), 127).
track('Deep Horizon',    key(7, a), 120).
track('Fast Break',      key(8, a), 140).
track('Midnight Wrap',   key(12, a), 124).
track('New Dawn',        key(1, a), 125).

% Совместимость тональностей по Колесу Камелота
compatible_key(key(N, M), key(N, M)).
compatible_key(key(N, a), key(N, b)).
compatible_key(key(N, b), key(N, a)).
compatible_key(key(N1, M), key(N2, M)) :-
    N2 is (N1 mod 12) + 1.
compatible_key(key(N1, M), key(N2, M)) :-
    N2 is ((N1 + 10) mod 12) + 1.

% Проверка относительного перепада темпа (в процентах)
compatible_bpm(Bpm1, Bpm2, MaxPct) :-
    Diff is abs(Bpm2 - Bpm1),
    Limit is Bpm1 * (MaxPct / 100.0),
    Diff =< Limit + 1e-9.

% Рекурсивный поиск цепочки длины N с возвратом (backtracking)
build_chain(_, 1, _, Visited, Chain) :-
    reverse(Visited, Chain), !.
build_chain(Current, Remaining, MaxPct, Visited, Chain) :-
    Remaining > 1,
    track(Current, Key1, Bpm1),
    track(Next, Key2, Bpm2),
    \+ member(Next, Visited),
    once(compatible_key(Key1, Key2)),
    compatible_bpm(Bpm1, Bpm2, MaxPct),
    NextRem is Remaining - 1,
    build_chain(Next, NextRem, MaxPct, [Next | Visited], Chain).

find_chain(Start, N, MaxPct, Chain) :-
    N >= 1,
    track(Start, _, _),
    build_chain(Start, N, MaxPct, [Start], Chain).

% Красивый вывод тональности и цепочек
format_key(key(N, a), Str) :- format(string(Str), '~dA', [N]).
format_key(key(N, b), Str) :- format(string(Str), '~dB', [N]).

print_track(Title) :-
    track(Title, Key, Bpm),
    format_key(Key, KeyStr),
    format('~w (~w, ~d BPM)', [Title, KeyStr, Bpm]).

print_chain([Last]) :-
    print_track(Last), nl.
print_chain([Head | Tail]) :-
    print_track(Head),
    write(' -> '),
    print_chain(Tail).

print_chains([], _) :- !.
print_chains([C | Rest], Idx) :-
    format('~d) ', [Idx]),
    print_chain(C),
    NextIdx is Idx + 1,
    print_chains(Rest, NextIdx).

run_query(Start, N, MaxPct) :-
    format('Старт: ~w | Длина: ~d | Допуск BPM: ~w%~n~n', [Start, N, MaxPct]),
    ( \+ track(Start, _, _) ->
        format('Ошибка: трек "~w" не найден в базе.~n', [Start])
    ; findall(Chain, find_chain(Start, N, MaxPct, Chain), Chains),
      ( Chains == [] ->
          writeln('Допустимых цепочек не найдено.')
      ; length(Chains, Count),
        format('Найдено цепочек: ~d~n', [Count]),
        print_chains(Chains, 1)
      )
    ).

main :-
    current_prolog_flag(argv, Argv),
    ( Argv = [Start, NAtom, PctAtom],
      atom_number(NAtom, N),
      atom_number(PctAtom, MaxPct) ->
        run_query(Start, N, MaxPct)
    ; Argv == [] ->
        writeln('Аргументы не заданы — запуск примера по умолчанию:'),
        run_query('Midnight Groove', 4, 6)
    ; writeln('Использование: swipl -q -s src/main.pl -g main -t halt -- "<Трек>" <Длина> <Допуск_BPM_%>')
    ).