use strict;
use warnings;
use utf8;
use Encode qw(decode encode FB_CROAK);
use Errno qw(EEXIST ENAMETOOLONG);
use Fcntl qw(O_CREAT O_EXCL O_WRONLY);
use Unicode::Normalize qw(NFC);

my $default_name = '未命名';
my $default_extension = 'txt';
my $max_name_bytes = 240;
my $max_duplicate_number = 9999;

my $dialog_script = <<'APPLESCRIPT';
on run argv
    set dialogMessage to item 1 of argv
    activate
    if (count of argv) is 1 then
        display alert "新建空白文件" message dialogMessage as warning buttons {"好"} default button "好"
        return ""
    end if
    try
        set answer to text returned of (display dialog dialogMessage with title "新建空白文件" default answer (item 2 of argv) buttons {"取消", "创建"} default button "创建" cancel button "取消")
        return "create:" & answer
    on error number -128
        return "cancel"
    end try
end run
APPLESCRIPT

sub dialog {
    my @arguments = map { encode('UTF-8', $_) } @_;
    open(my $output, '-|', '/usr/bin/osascript', '-e', $dialog_script, '--', @arguments)
        or return;
    local $/;
    my $response = <$output>;
    return unless close($output) && defined $response;
    $response =~ s/\n\z//;
    return decode('UTF-8', $response, FB_CROAK);
}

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

sub report_error {
    my ($message) = @_;
    return 0 if defined dialog($message);
    print STDERR encode('UTF-8', "$message\n");
    return 1;
}

sub create_default_file {
    my ($folder, $extension) = @_;
    return create_empty_file($folder, $default_name, $extension);
}

sub run {
    my ($mode, @selected) = @_;
    return report_error('请在 Finder 中选择一个文件夹，再使用这项快速操作。')
        unless @selected == 1 && $selected[0] =~ m{\A/} && -d $selected[0];

    my ($stem, $extension);
    if ($mode eq 'custom') {
        my $suggestion = "$default_name.$default_extension";
        my $message = '输入文件名和扩展名，例如「读书笔记.md」。';
        while (1) {
            my $response = dialog($message, $suggestion);
            unless (defined $response) {
                print STDERR encode('UTF-8', "无法打开新建文件对话框。\n");
                return 1;
            }
            return 0 if $response eq 'cancel';
            $response =~ s/\Acreate://;
            $suggestion = $response;

            my $error;
            ($stem, $extension, $error) = custom_name($suggestion);
            last unless defined $error;
            $message = $error;
        }
    }

    my $error = $mode eq 'custom'
        ? create_empty_file($selected[0], $stem, $extension)
        : create_default_file($selected[0], $mode);
    return defined $error ? report_error($error) : 0;
}

exit run(@ARGV) unless caller;
1;
