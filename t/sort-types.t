# -*- cperl -*-
use strict;
use warnings;
use utf8;
no warnings 'utf8';

use Test::More tests => 3;
use Test::Differences;
unified_diff;

use Biber;
use Biber::Output::bbl;
use Log::Log4perl;
chdir("t/tdata");

# Sort column data types: labelyear etc. are numeric, and a numeric column with
# fallbacks which are not numeric sorts those values as strings

my $biber = Biber->new(noconf => 1);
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

$biber->parse_ctrlfile('sort-types.bcf');
$biber->set_output_obj(Biber::Output::bbl->new());
Biber::Config->setoption('sortlocale', 'en_GB.UTF-8');
$biber->prepare;

# \sort{\field{year}}
is_deeply($biber->datalists->get_list('yr/global//global/global/global')->get_keys,
          [qw(y3 y5 y1 y2 y4 n1 n2 n3)], 'year sorts numerically');
# \sort{\field{labelyear}}
is_deeply($biber->datalists->get_list('ly/global//global/global/global')->get_keys,
          [qw(y3 y5 y1 y2 y4 n1 n2 n3)], 'labelyear sorts numerically');
# \sort{\field{year}\field{title}}: the titles (Zeta, Alpha, Mu) sort as strings
is_deeply($biber->datalists->get_list('yt/global//global/global/global')->get_keys,
          [qw(y3 y5 y1 y2 y4 n2 n3 n1)], 'string fallbacks of a numeric column');
