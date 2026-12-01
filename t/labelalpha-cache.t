# -*- cperl -*-
use strict;
use warnings;
use utf8;
no warnings 'utf8';

use Test::More tests => 6;
use Test::Differences;
unified_diff;

use Biber;
use Biber::Output::bbl;
use Log::Log4perl;
chdir("t/tdata");

# The varwidth label disambiguation caches depend on the data list (its labelalpha
# name template) and on the width options of the label part, not only on the field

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

$biber->parse_ctrlfile('labelalpha-cache.bcf');
$biber->set_output_obj(Biber::Output::bbl->new());
Biber::Config->setoption('sortlocale', 'en_GB.UTF-8');
$biber->prepare;

# Template: varwidth labelname, "-", varwidth labelname with strwidthmax=1, year
my $family = $biber->datalists->get_list('anyt/global//global/global/global');
my $given = $biber->datalists->get_list('anyt/global//global/given/global');

eq_or_diff($family->get_labelalphadata_for_key('lac1'), 'Smi-S00', 'varwidth cache - family 1');
eq_or_diff($family->get_labelalphadata_for_key('lac2'), 'Smy-S01', 'varwidth cache - family 2');
eq_or_diff($family->get_labelalphadata_for_key('lac3'), 'J-J02', 'varwidth cache - family 3');
eq_or_diff($given->get_labelalphadata_for_key('lac1'), 'Jo-J00', 'varwidth cache - given 1');
eq_or_diff($given->get_labelalphadata_for_key('lac2'), 'Jan-J01', 'varwidth cache - given 2');
eq_or_diff($given->get_labelalphadata_for_key('lac3'), 'Jac-J02', 'varwidth cache - given 3');
