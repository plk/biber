# -*- cperl -*-
use strict;
use warnings;
use utf8;
no warnings 'utf8';

use Test::More tests => 11;

use Biber;
use Biber::Output::bbl;
use Log::Log4perl;

# Special cases of literal fields in biblatexml datasources

chdir("t/tdata");

my $LEVEL = 'ERROR';
my $l4pconf = qq|
    log4perl.category.main                             = $LEVEL, Screen
    log4perl.category.screen                           = $LEVEL, Screen
    log4perl.appender.Screen                           = Log::Log4perl::Appender::Screen
    log4perl.appender.Screen.utf8                      = 1
    log4perl.appender.Screen.Threshold                 = $LEVEL
    log4perl.appender.Screen.stderr                    = 0
    log4perl.appender.Screen.layout                    = Log::Log4perl::Layout::SimpleLayout
|;
Log::Log4perl->init(\$l4pconf);

# Run biber on biblatexml-literal.bltxml with the given options, returning
# the section or undef if it died
sub run_biber {
  my %opts = @_;
  my $biber = Biber->new(noconf => 1);
  $biber->parse_ctrlfile('biblatexml.bcf');
  $biber->set_output_obj(Biber::Output::bbl->new());
  Biber::Config->setoption('sortlocale', 'en_GB.UTF-8');
  Biber::Config->setoption('bcf', 'biblatexml.bcf');
  Biber::Config->setoption('sourcemap', []);
  Biber::Config->setoption($_, $opts{$_}) foreach keys %opts;
  my $section = $biber->sections->get_section(0);
  $section->set_datasources([{type     => 'file',
                              name     => 'biblatexml-literal.bltxml',
                              datatype => 'biblatexml',
                              encoding => 'UTF-8'}]);
  eval {$biber->prepare; 1} or do {diag($@); return undef};
  return $section;
}

sub field {
  my ($section, $key, $field) = @_;
  return undef unless $section;
  my $entry = $section->bibentries->entry($key) or return undef;
  return $entry->get_field($field);
}

# Invalid ISBNs are kept as they are when an ISBN format is forced
my $section = run_biber(isbn13 => 1);
ok(defined($section), 'ISBN-13 forced - no error');
is(field($section, 'isbninvalid', 'isbn'), '123', 'ISBN-13 forced - invalid ISBN kept');
is(field($section, 'isbn10', 'isbn'), '9780306406157', 'ISBN-13 forced - ISBN-10 converted');

# 979 ISBNs have no ISBN-10 form
$section = run_biber(isbn10 => 1);
ok(defined($section), 'ISBN-10 forced - no error');
is(field($section, 'isbninvalid', 'isbn'), '123', 'ISBN-10 forced - invalid ISBN kept');
is(field($section, 'isbn979', 'isbn'), '979-10-90636-07-1', 'ISBN-10 forced - 979 ISBN kept');
is(field($section, 'isbn10', 'isbn'), '0306406152', 'ISBN-10 forced - ISBN-10 kept');

# BCP47 langids are changed to babel/polyglossia names, which are kept
$section = run_biber();
is(field($section, 'langidbcp47', 'langid'), 'english', 'langid - BCP47 tag mapped');
is(field($section, 'langidbabel', 'langid'), 'german', 'langid - babel name kept');
is(Biber::Config->get_mslang('langidbcp47'), 'en-us', 'langid - mslang from BCP47 tag');
is(Biber::Config->get_mslang('langidmixedcase'), 'en-us', 'langid - mslang from mixed case babel name');
