#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
use open ':std', ':encoding(UTF-8)';

my $input_path  = $ARGV[0] // 'examples/playlist.m3u8';
my $output_path = $ARGV[1] // 'examples/mix.cue';
my $audio_file  = $ARGV[2] // 'mix.wav';

open(my $in_fh, '<:encoding(UTF-8)', $input_path)
    or die "Ошибка открытия входного файла '$input_path': $!\n";

my @tracks;
my $has_header = 0;
my $line_no    = 0;

while (my $line = <$in_fh>) {
    $line_no++;
    $line =~ s/\r?\n$//;
    $line =~ s/^\x{FEFF}// if $line_no == 1; # Убираем UTF-8 BOM, если есть

    next if $line =~ /^\s*$/;

    if ($line =~ /^#EXTM3U\b/) {
        $has_header = 1;
        next;
    }

    if ($line =~ /^#EXTINF:\s*([0-9]+(?:\.[0-9]+)?)\s*,(.*)$/) {
        my ($duration, $meta) = ($1 + 0.0, $2);
        $meta =~ s/^\s+|\s+$//g;

        my ($performer, $title);
        if ($meta =~ /^(.*?)\s+-\s+(.*)$/) {
            ($performer, $title) = ($1, $2);
        } else {
            ($performer, $title) = ('Unknown Artist', $meta ne '' ? $meta : 'Untitled Track');
        }

        push @tracks, {
            duration  => $duration,
            performer => $performer,
            title     => $title,
        };
    }
}
close($in_fh);

warn "Предупреждение: отсутствует заголовок #EXTM3U\n" unless $has_header;
die "Ошибка: в файле '$input_path' не найдено ни одной корректной записи #EXTINF.\n"
    unless @tracks;

sub escape_cue {
    my ($str) = @_;
    $str =~ s/\\/\\\\/g;
    $str =~ s/"/\\"/g;
    return $str;
}

sub format_cd_time {
    my ($seconds) = @_;
    # Перевод в CD-фреймы (75 кадров/сек) с округлением до ближайшего фрейма
    my $total_frames = int($seconds * 75.0 + 0.5);
    my $ff           = $total_frames % 75;
    my $total_sec    = int($total_frames / 75);
    my $ss           = $total_sec % 60;
    my $mm           = int($total_sec / 60);
    return sprintf('%02d:%02d:%02d', $mm, $ss, $ff);
}

open(my $out_fh, '>:encoding(UTF-8)', $output_path)
    or die "Ошибка записи выходного файла '$output_path': $!\n";

my $safe_audio = escape_cue($audio_file);
print {$out_fh} "REM GENERATED FROM $input_path\n";
print {$out_fh} "TITLE \"Converted Mix\"\n";
print {$out_fh} "FILE \"$safe_audio\" WAVE\n";

my $cumulative_sec = 0.0;
for (my $i = 0; $i < @tracks; $i++) {
    my $num       = sprintf('%02d', $i + 1);
    my $t         = $tracks[$i];
    my $timecode  = format_cd_time($cumulative_sec);
    my $title     = escape_cue($t->{title});
    my $performer = escape_cue($t->{performer});

    print {$out_fh} "  TRACK $num AUDIO\n";
    print {$out_fh} "    TITLE \"$title\"\n";
    print {$out_fh} "    PERFORMER \"$performer\"\n";
    print {$out_fh} "    INDEX 01 $timecode\n";

    $cumulative_sec += $t->{duration};
}
close($out_fh);

printf "Конвертация завершена: %d треков, общая длительность %s.\n",
    scalar(@tracks), format_cd_time($cumulative_sec);
print "Результат сохранён в: $output_path\n";