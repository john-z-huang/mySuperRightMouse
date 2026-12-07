use strict;
use warnings;
use utf8;
use Encode qw(encode);
use Errno qw(EEXIST ENAMETOOLONG);
use Fcntl qw(O_CREAT O_EXCL O_WRONLY);
use Unicode::Normalize qw(NFC);

my $default_name = '未命名';
my $max_name_bytes = 240;
my $max_duplicate_number = 9999;

sub custom_name {
    my ($suggestion) = @_;
    $suggestion = NFC($suggestion);
    $suggestion =~ s/\A\s+|\s+\z//g;

    return (undef, undef, '请输入带扩展名的文件名，例如「读书笔记.md」。扩展名使用 1–16 个英文字母或数字。')
        unless $suggestion =~ /\A(.+)\.([A-Za-z0-9]{1,16})\z/s;
    my ($stem, $extension) = ($1, lc($2));
    $stem =~ s/\s+\z//;

    return (undef, undef, '文件名不能以点开头或结尾，也不能包含控制字符或 / \\ : * ? " < > |。')
        if $stem =~ /\A\.|\.\z|[\/\\:*?"<>|\p{Cc}\p{Zl}\p{Zp}]/;
    return (undef, undef, '文件名（含扩展名）最多可占用 240 个 UTF-8 字节。请缩短文件名。')
        if length(encode('UTF-8', "$stem.$extension")) > $max_name_bytes;
    return ($stem, $extension, undef);
}

sub create_empty_file {
    my ($folder, $stem, $extension) = @_;
    for my $number (1 .. $max_duplicate_number) {
        my $suffix = $number == 1 ? '' : " ($number)";
        my $filename = encode('UTF-8', "$stem$suffix.$extension");
        my $path = "$folder/$filename";
        if (sysopen(my $file, $path, O_WRONLY | O_CREAT | O_EXCL, 0666)) {
            close($file) or return '文件已创建，但系统报告了关闭文件时的错误。';
            return;
        }
        next if $! == EEXIST;
        return '所选位置不接受这么长的文件名。请缩短文件名后重试。' if $! == ENAMETOOLONG;
        return '无法在所选文件夹中创建文件。请检查目录是否可写。';
    }
    return '同名文件过多。请使用自定义入口换一个文件名。';
}

sub create_default_file {
    my ($folder, $extension) = @_;
    return create_empty_file($folder, $default_name, $extension);
}

1;
