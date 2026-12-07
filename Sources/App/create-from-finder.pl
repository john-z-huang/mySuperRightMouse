use strict;
use warnings;
use utf8;
use Encode qw(decode encode FB_CROAK);

my ($rules, $mode, $folder, $input) = @ARGV;
require $rules;

sub fail {
    my ($status, $message) = @_;
    print STDERR encode('UTF-8', "$message\n");
    exit $status;
}

fail(1, '当前 Finder 位置不是可用的文件夹。') unless defined $folder && $folder =~ m{\A/} && -d $folder;
if ($mode eq 'custom') {
    my ($name, $extension, $input_error) = custom_name(decode('UTF-8', $input, FB_CROAK));
    fail(2, $input_error) if defined $input_error;
    my $write_error = create_empty_file($folder, $name, $extension);
    fail(1, $write_error) if defined $write_error;
    exit 0;
}

fail(1, '此文件格式不可用。') unless $mode =~ /\A(?:txt|md|csv|json|yaml)\z/;
my $write_error = create_default_file($folder, $mode);
fail(1, $write_error) if defined $write_error;
exit 0;
