use std::env;
use std::fs;
use std::io::{self, Read};

#[derive(Debug)]
enum QuadTree {
    Leaf(u8),
    Node(Box<QuadTree>, Box<QuadTree>, Box<QuadTree>, Box<QuadTree>),
}

fn build_tree(grid: &[Vec<u8>], r: usize, c: usize, size: usize) -> QuadTree {
    let first = grid[r][c];
    let mut uniform = true;
    'outer: for row in grid.iter().skip(r).take(size) {
        for &cell in row.iter().skip(c).take(size) {
            if cell != first {
                uniform = false;
                break 'outer;
            }
        }
    }

    if uniform || size == 1 {
        QuadTree::Leaf(first)
    } else {
        let half = size / 2;
        QuadTree::Node(
            Box::new(build_tree(grid, r, c, half)),
            Box::new(build_tree(grid, r, c + half, half)),
            Box::new(build_tree(grid, r + half, c, half)),
            Box::new(build_tree(grid, r + half, c + half, half)),
        )
    }
}

fn serialize(tree: &QuadTree) -> String {
    match tree {
        QuadTree::Leaf(v) => v.to_string(),
        QuadTree::Node(nw, ne, sw, se) => format!(
            "Q({},{},{},{})",
            serialize(nw),
            serialize(ne),
            serialize(sw),
            serialize(se)
        ),
    }
}

fn expect_char(chars: &[char], pos: &mut usize, expected: char) -> Result<(), String> {
    match chars.get(*pos) {
        Some(&ch) if ch == expected => {
            *pos += 1;
            Ok(())
        }
        other => Err(format!(
            "Ожидался символ '{}', получено {:?} на позиции {}",
            expected, other, *pos
        )),
    }
}

fn deserialize(chars: &[char], pos: &mut usize) -> Result<QuadTree, String> {
    match chars.get(*pos) {
        Some(&'0') => {
            *pos += 1;
            Ok(QuadTree::Leaf(0))
        }
        Some(&'1') => {
            *pos += 1;
            Ok(QuadTree::Leaf(1))
        }
        Some(&'Q') => {
            *pos += 1;
            expect_char(chars, pos, '(')?;
            let nw = deserialize(chars, pos)?;
            expect_char(chars, pos, ',')?;
            let ne = deserialize(chars, pos)?;
            expect_char(chars, pos, ',')?;
            let sw = deserialize(chars, pos)?;
            expect_char(chars, pos, ',')?;
            let se = deserialize(chars, pos)?;
            expect_char(chars, pos, ')')?;
            Ok(QuadTree::Node(
                Box::new(nw),
                Box::new(ne),
                Box::new(sw),
                Box::new(se),
            ))
        }
        other => Err(format!("Неожиданный токен {:?} на позиции {}", other, *pos)),
    }
}

fn reconstruct(tree: &QuadTree, grid: &mut [Vec<u8>], r: usize, c: usize, size: usize) {
    match tree {
        QuadTree::Leaf(v) => {
            for row in grid.iter_mut().skip(r).take(size) {
                for cell in row.iter_mut().skip(c).take(size) {
                    *cell = *v;
                }
            }
        }
        QuadTree::Node(nw, ne, sw, se) => {
            let half = size / 2;
            reconstruct(nw, grid, r, c, half);
            reconstruct(ne, grid, r, c + half, half);
            reconstruct(sw, grid, r + half, c, half);
            reconstruct(se, grid, r + half, c + half, half);
        }
    }
}

fn parse_input(raw: &str) -> Result<(usize, Vec<Vec<u8>>), String> {
    let mut lines = raw
        .lines()
        .map(str::trim)
        .filter(|line| !line.is_empty());

    let n_str = lines.next().ok_or("Пустой ввод: не указана размерность N")?;
    let n: usize = n_str
        .parse()
        .map_err(|_| format!("Некорректное число N: {}", n_str))?;

    if n == 0 || !n.is_power_of_two() {
        return Err(format!("Размерность N должна быть степенью двойки (получено {})", n));
    }

    let mut grid = Vec::with_capacity(n);
    for (idx, line) in lines.take(n).enumerate() {
        let mut row = Vec::with_capacity(n);
        for ch in line.chars().filter(|c| !c.is_whitespace()) {
            match ch {
                '0' => row.push(0),
                '1' => row.push(1),
                _ => return Err(format!("Недопустимый символ '{}' в строке {}", ch, idx + 1)),
            }
        }
        if row.len() != n {
            return Err(format!(
                "В строке {} ожидалось {} элементов, получено {}",
                idx + 1,
                n,
                row.len()
            ));
        }
        grid.push(row);
    }

    if grid.len() != n {
        return Err(format!("Ожидалось {} строк матрицы, получено {}", n, grid.len()));
    }

    Ok((n, grid))
}

fn print_grid(grid: &[Vec<u8>]) {
    for row in grid {
        let s: String = row.iter().map(|&v| if v == 1 { '1' } else { '0' }).collect();
        println!("{}", s);
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let raw = if args.len() > 1 {
        match fs::read_to_string(&args[1]) {
            Ok(content) => content,
            Err(e) => {
                eprintln!("Ошибка чтения файла '{}': {}", args[1], e);
                std::process::exit(1);
            }
        }
    } else {
        let mut buf = String::new();
        if let Err(e) = io::stdin().read_to_string(&mut buf) {
            eprintln!("Ошибка чтения stdin: {}", e);
            std::process::exit(1);
        }
        buf
    };

    let (n, grid) = match parse_input(&raw) {
        Ok(res) => res,
        Err(e) => {
            eprintln!("Ошибка входных данных: {}", e);
            std::process::exit(1);
        }
    };

    let tree = build_tree(&grid, 0, 0, n);
    let encoded = serialize(&tree);

    let chars: Vec<char> = encoded.chars().collect();
    let mut pos = 0;
    let decoded_tree = match deserialize(&chars, &mut pos) {
        Ok(t) if pos == chars.len() => t,
        Ok(_) => {
            eprintln!("Ошибка десериализации: лишние символы в конце строки");
            std::process::exit(1);
        }
        Err(e) => {
            eprintln!("Ошибка десериализации: {}", e);
            std::process::exit(1);
        }
    };

    let mut restored = vec![vec![0u8; n]; n];
    reconstruct(&decoded_tree, &mut restored, 0, 0, n);

    let original_size = n * n;
    let encoded_size = encoded.len();
    let ratio = original_size as f64 / encoded_size as f64;
    let exact_match = grid == restored;

    println!("Исходный размер:      {} символов ({}x{})", original_size, n, n);
    println!("Сжатое представление: {}", encoded);
    println!("Размер после сжатия:  {} символов", encoded_size);
    println!("Коэффициент сжатия:   {:.2}x", ratio);
    println!(
        "Проверка совпадения:  {}",
        if exact_match { "OK (побитовое совпадение)" } else { "ОШИБКА" }
    );
    println!("\nВосстановленная матрица:");
    print_grid(&restored);
}