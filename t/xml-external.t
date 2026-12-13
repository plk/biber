# -*- cperl -*-
use strict;
use warnings;
use utf8;
no warnings 'utf8';

use Test::More tests => 5;

use Biber;
use Biber::Output::bbl;
use Log::Log4perl;

# biber must not load external DTDs or external entities from XML which
# comes with a document (here a biblatexml datasource), as XML::LibXML
# did by default before 2.0202. Otherwise a crafted datasource could
# read local files or make network requests during the parse.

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

# Run biber on a single biblatexml datasource, returning the section or
# undef if it died
sub run_biber {
  my $datasource = shift;
  my $biber = Biber->new(noconf => 1);
  $biber->parse_ctrlfile('biblatexml.bcf');
  $biber->set_output_obj(Biber::Output::bbl->new());
  Biber::Config->setoption('sortlocale', 'en_GB.UTF-8');
  Biber::Config->setoption('bcf', 'biblatexml.bcf');
  # Only the datasource is under test, not the maps for biblatexml.bltxml
  Biber::Config->setoption('sourcemap', []);
  my $section = $biber->sections->get_section(0);
  $section->set_datasources([{type     => 'file',
                              name     => $datasource,
                              datatype => 'biblatexml',
                              encoding => 'UTF-8'}]);
  eval {$biber->prepare; 1} or do {diag($@); return undef};
  return $section;
}

sub title {
  my ($section, $key) = @_;
  return '' unless $section;
  my $entry = $section->bibentries->entry($key) or return '';
  return $entry->get_field('title') // '';
}

# The external entity refers to a local file
my $section = run_biber('xml-external-entity.bltxml');
ok(defined($section), 'External entity - parsed');
unlike(title($section, 'xxe1'), qr/XXE_MARKER/, 'External entity - not expanded');
like(title($section, 'xxe1'), qr/^Title/, 'External entity - rest of field kept');

# The external DTD is not well-formed, so loading it would make biber die
$section = run_biber('xml-external-dtd.bltxml');
ok(defined($section), 'External DTD - not loaded');
is(title($section, 'xxe2'), 'Title', 'External DTD - entry parsed');
