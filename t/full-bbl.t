# -*- cperl -*-
use v5.24;
use strict;
use warnings;
use utf8;
no warnings 'utf8';

use Test::More;

if ($ENV{BIBER_DEV_TESTS}) {
  plan tests => 9;
}
else {
  plan skip_all => 'BIBER_DEV_TESTS not set';
}

use IPC::Run3;
use File::Temp;
use File::Compare;
use File::Copy ();
use File::Which;


my $perl = which('perl');

my $tmpfile = File::Temp->new();
# my $tmpfile = File::Temp->new(UNLINK => 0);
my $bbl = $tmpfile->filename;
my $stdout;
my $stderr;

run3  [ $perl, 'bin/biber', '--noconf', '--nolog', "--output-file=$bbl", 't/tdata/full-bbl.bcf' ], \undef, \$stdout, \$stderr;
# say $stdout;
# say $stderr;

is($? >> 8, 0, 'Full test has zero exit status');
ok(compare($bbl, 't/tdata/full-bbl.bbl') == 0, 'Testing lossort case and sortinit for macros');
like($stdout, qr|WARN - Duplicate entry key: 'F1' in file 't/tdata/full-bbl\.bib', skipping \.\.\.|ms, 'Testing duplicate/case key warnings - 1');
like($stdout, qr|WARN - Possible typo \(case mismatch\) between datasource keys: 'f1' and 'F1' in file 't/tdata/full-bbl\.bib'|ms, 'Testing duplicate/case key warnings - 2');
like($stdout, qr|WARN - Possible typo \(case mismatch\) between citation and datasource keys: 'C1' and 'c1' in file 't/tdata/full-bbl\.bib'|ms, 'Testing duplicate/case key warnings - 3');

# An unknown output encoding is an error before the .bbl is opened (it used to crash)
run3  [ $perl, 'bin/biber', '--noconf', '--nolog', '--output-encoding=nosuchencoding', "--output-file=$bbl", 't/tdata/full-bbl.bcf' ], \undef, \$stdout, \$stderr;
is($? >> 8, 2, 'Unknown output encoding - 1');
like($stdout, qr|ERROR - Unknown encoding 'nosuchencoding' for option 'output_encoding'|, 'Unknown output encoding - 2');

# Each data list using an undefined sorting template is warned about, not only the
# first one (the locale lookup autovivified the template)
{
  my $dir = File::Temp->newdir();
  open my $in, '<', 't/tdata/crossrefs.bcf' or die;
  open my $out, '>', "$dir/nosort.bcf" or die;
  while (<$in>) { s/sortingtemplatename="nty"/sortingtemplatename="nosuch"/; print $out $_ }
  close $out;
  File::Copy::copy('t/tdata/crossrefs.bib', "$dir/crossrefs.bib") or die;
  foreach my $opts ([], ['--sortlocale=en_US']) {
    run3  [ $perl, 'bin/biber', '--noconf', '--nolog', $opts->@*, "--output-file=$bbl", "$dir/nosort.bcf" ], \undef, \$stdout, \$stderr;
    is(scalar(() = $stdout =~ m/uses the sorting template 'nosuch', which is not defined/g), 2,
       'Undefined sorting template warning for each list ' . join(' ', $opts->@*));
  }
}
