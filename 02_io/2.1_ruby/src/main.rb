# frozen_string_literal: true

require 'date'

input_path  = ARGV[0] || 'examples/workouts.txt'
output_path = ARGV[1] || 'examples/report.txt'

unless File.exist?(input_path)
  warn "Ошибка: входной файл '#{input_path}' не найден."
  exit 1
end

records = []
warnings = []

File.readlines(input_path, encoding: 'UTF-8').each_with_index do |raw_line, idx|
  line_no = idx + 1
  line = raw_line.strip
  next if line.empty? || line.start_with?('#')

  parts = line.split(';')
  if parts.length != 5
    warnings << "Строка #{line_no}: ожидалось 5 полей, получено #{parts.length} ('#{line}')"
    next
  end

  date_str, exercise, sets_str, reps_str, weight_str = parts.map(&:strip)

  begin
    date = Date.strptime(date_str, '%Y-%m-%d')
  rescue ArgumentError
    warnings << "Строка #{line_no}: некорректная дата '#{date_str}'"
    next
  end

  unless sets_str.match?(/\A\d+\z/) && reps_str.match?(/\A\d+\z/) && weight_str.match?(/\A\d+(\.\d+)?\z/)
    warnings << "Строка #{line_no}: некорректные числовые параметры ('#{line}')"
    next
  end

  sets   = sets_str.to_i
  reps   = reps_str.to_i
  weight = weight_str.to_f

  if sets <= 0 || reps <= 0 || weight <= 0 || exercise.empty?
    warnings << "Строка #{line_no}: значения должны быть положительными ('#{line}')"
    next
  end

  tonnage = sets * reps * weight
  one_rm  = weight * (1.0 + reps / 30.0) # Формула Эпли

  records << {
    date: date,
    exercise: exercise,
    sets: sets,
    reps: reps,
    weight: weight,
    tonnage: tonnage,
    one_rm: one_rm
  }
end

unless warnings.empty?
  puts 'Предупреждения при разборе файла:'
  warnings.each { |w| puts "  - #{w}" }
  puts
end

if records.empty?
  warn 'Ошибка: во входном файле нет корректных записей.'
  exit 1
end

exercises = records.map { |r| r[:exercise] }.uniq.sort
puts 'Доступные упражнения в дневнике:'
exercises.each_with_index { |ex, i| puts "  #{i + 1}. #{ex}" }

print "\nВведите название упражнения (или его номер): "
$stdout.flush
choice = $stdin.gets&.strip.to_s

selected_exercise =
  if choice.match?(/\A\d+\z/) && choice.to_i.between?(1, exercises.length)
    exercises[choice.to_i - 1]
  else
    exercises.find { |ex| ex.downcase == choice.downcase }
  end

if selected_exercise.nil?
  warn "Ошибка: упражнение '#{choice}' не найдено в дневнике."
  exit 1
end

filtered = records.select { |r| r[:exercise] == selected_exercise }
by_date = filtered.group_by { |r| r[:date] }.sort.map do |date, items|
  {
    date: date.strftime('%Y-%m-%d'),
    total_tonnage: items.sum { |x| x[:tonnage] },
    best_one_rm: items.map { |x| x[:one_rm] }.max,
    max_weight: items.map { |x| x[:weight] }.max
  }
end

max_rm = by_date.map { |d| d[:best_one_rm] }.max
bar_max_width = 30

lines = []
lines << "Отчёт по упражнению: #{selected_exercise}"
lines << "Всего тренировочных дней: #{by_date.length}"
lines << "Общий тоннаж за период:   #{format('%.1f', by_date.sum { |d| d[:total_tonnage] })} кг"
lines << "Лучший расчётный 1ПМ:     #{format('%.2f', max_rm)} кг (формула Эпли)"
lines << ''
lines << format('%-12s | %-10s | %-10s | %s', 'Дата', 'Тоннаж, кг', '1ПМ, кг', 'Динамика 1ПМ')
lines << '-' * 72

by_date.each do |d|
  bar_len = max_rm > 0 ? ((d[:best_one_rm] / max_rm) * bar_max_width).round : 0
  bar = '#' * [bar_len, 1].max
  lines << format(
    '%-12s | %10.1f | %10.2f | %s',
    d[:date], d[:total_tonnage], d[:best_one_rm], bar
  )
end

unless warnings.empty?
  lines << ''
  lines << "Пропущено некорректных строк: #{warnings.length}"
  warnings.each { |w| lines << "  - #{w}" }
end

report_text = lines.join("\n") + "\n"
puts "\n#{report_text}"

File.write(output_path, report_text, encoding: 'UTF-8')
puts "Итоговый отчёт сохранён в: #{output_path}"