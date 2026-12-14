struct Point
    id::Int
    x::Float64
    y::Float64
end

const EPS = 1e-12

function cross_product(o::Point, a::Point, b::Point)::Float64
    return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
end

# Итеративное построение выпуклой оболочки алгоритмом Эндрю (monotone chain)
function convex_hull(pts::Vector{Point})::Vector{Point}
    n = length(pts)
    if n <= 2
        return copy(pts)
    end

    sorted = sort(pts, by = p -> (p.x, p.y))

    # Проверка, не лежат ли все оставшиеся точки на одной прямой
    all_collinear = true
    for p in sorted
        if abs(cross_product(sorted[1], sorted[end], p)) > EPS
            all_collinear = false
            break
        end
    end
    if all_collinear
        return sorted
    end

    # Нижняя оболочка (сохраняем коллинеарные точки на границе: < -EPS)
    lower = Point[]
    for p in sorted
        while length(lower) >= 2 && cross_product(lower[end - 1], lower[end], p) < -EPS
            pop!(lower)
        end
        push!(lower, p)
    end

    # Верхняя оболочка
    upper = Point[]
    for p in Iterators.reverse(sorted)
        while length(upper) >= 2 && cross_product(upper[end - 1], upper[end], p) < -EPS
            pop!(upper)
        end
        push!(upper, p)
    end

    # Объединение без дублирования крайних точек
    hull = Point[]
    seen = Set{Int}()
    for p in vcat(lower, upper)
        if !(p.id in seen)
            push!(hull, p)
            push!(seen, p.id)
        end
    end
    return hull
end

function onion_peeling(points::Vector{Point})
    remaining = copy(points)
    layers = Vector{Vector{Point}}()
    depth = Dict{Int, Int}()
    layer_idx = 0

    while !isempty(remaining)
        layer_idx += 1
        hull = convex_hull(remaining)
        push!(layers, hull)

        hull_ids = Set(p.id for p in hull)
        for p in hull
            depth[p.id] = layer_idx
        end

        remaining = filter(p -> !(p.id in hull_ids), remaining)
    end

    return layers, depth
end

function read_points(io::IO)::Vector{Point}
    pts = Point[]
    idx = 0
    for raw_line in eachline(io)
        line = strip(raw_line)
        if isempty(line) || startswith(line, "#")
            continue
        end
        parts = split(line)
        if length(parts) != 2
            error("Некорректная строка (ожидалось 2 числа): '$line'")
        end
        x = parse(Float64, parts[1])
        y = parse(Float64, parts[2])
        idx += 1
        push!(pts, Point(idx, x, y))
    end
    return pts
end

function main()
    points = if length(ARGS) >= 1
        open(read_points, ARGS[1], "r")
    else
        read_points(stdin)
    end

    if isempty(points)
        println("Точки не заданы.")
        return
    end

    layers, depth = onion_peeling(points)

    println("Всего точек: $(length(points)), слоёв: $(length(layers))\n")
    println("=== Вложенные выпуклые слои ===")
    for (i, layer) in enumerate(layers)
        coords = join(["($(p.x), $(p.y))" for p in layer], " -> ")
        println("Слой $i ($(length(layer)) шт.): $coords")
    end

    println("\n=== Глубина исходных точек ===")
    for p in points
        println("Точка #$(p.id) ($(p.x), $(p.y)) -> глубина $(depth[p.id])")
    end
end

main()