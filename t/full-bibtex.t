# -*- cperl -*-
use v5.24;
use strict;
use warnings;
use utf8;
no warnings 'utf8';

use Test::More;

if ($ENV{BIBER_DEV_TESTS}) {
  plan tests => 5;
}
else {
  plan skip_all => 'BIBER_DEV_TESTS not set';
}

use IPC::Run3;
use File::Temp;
use File::Compare;
use File::Which;


my $perl = which('perl');

my $tmpfile = File::Temp->new();
#my $tmpfile = File::Temp->new(UNLINK => 0);
my $bib = $tmpfile->filename;
my $stdout;
my $stderr;

run3  [ $perl, 'bin/biber', '--noconf', '--nolog', '--output-format=bibtex', "--output-file=$bib", '--output-align', 't/tdata/full-bibtex.bcf' ], \undef, \$stdout, \$stderr;
 # say $stdout;
 # say $stderr;

is($? >> 8, 0, 'Full test has zero exit status');

# Now replace the model ref for comparison with the static test file
ok(compare($bib, 't/tdata/full-bibtex_biber.bib') == 0, 'Testing non-toolmode bibtex output');


# Tool mode @preamble is recoded like the entries: with --output-safechars and when the
# output encoding can't represent it, but not otherwise
{
  my $src = File::Temp->new(SUFFIX => '.bib');
  binmode($src, ':encoding(UTF-8)');
  print $src qq|\@preamble{"\\newcommand{\\caf}{caf\x{e9}}"}\n\@book{a, title={T}}\n|;
  close $src;
  my %exp = ('--output-safechars'      => "caf\\'{e}",
             '--output-encoding=cp1251' => "caf\\'{e}",
             '--output-encoding=latin1' => "caf\xe9");
  foreach my $opt (sort keys %exp) {
    run3  [ $perl, 'bin/biber', '--noconf', '--nolog', '--tool', $opt, "--output-file=$bib", $src->filename ], \undef, \$stdout, \$stderr;
    open my $fh, '<:raw', $bib or die;
    my $out = do { local $/; <$fh> };
    is(($out =~ m/\A([^\n]*)/)[0], "\@PREAMBLE{{\\newcommand{\\caf}{$exp{$opt}}}}", "Tool mode preamble recoding: $opt");
  }
}
