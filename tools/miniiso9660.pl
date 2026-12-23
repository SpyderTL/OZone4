#!/usr/bin/env perl
# Build a small ISO 9660 image with volume label CIDATA from all files in a
# directory (used as a cloud-init NoCloud seed).
use strict; use warnings;
my ($dir, $out) = @ARGV;
opendir my $dh, $dir or die "$dir: $!";
my @files = sort grep { !/^\./ && -f "$dir/$_" } readdir $dh;
closedir $dh;
my %data; my $lba = 21; my @order;
for my $f (@files) {
  open my $fh, '<:raw', "$dir/$f" or die "$f: $!"; local $/; $data{$f} = <$fh>; close $fh;
  push @order, [$f, $lba, length($data{$f})];
  $lba += int((length($data{$f}) + 2047) / 2048);
}
my $volsectors = $lba;
sub le16 { pack('v', $_[0]) }
sub be16 { pack('n', $_[0]) }
sub le32 { pack('V', $_[0]) }
sub be32 { pack('N', $_[0]) }
sub both16 { le16($_[0]) . be16($_[0]) }
sub both32 { le32($_[0]) . be32($_[0]) }
sub pad2048 { my $s = shift; $s . ("\0" x (2048 - length($s))) }
sub date7 { my @t = gmtime(); return pack('C7', $t[5], $t[4]+1, $t[3], $t[2], $t[1], $t[0], 0); }
sub date17 { my @t = gmtime(); return sprintf("%04d%02d%02d%02d%02d%02d00", $t[5]+1900, $t[4]+1, $t[3], $t[2], $t[1], $t[0]) . "\0"; }
sub dirrec {
  my ($name, $extent, $size, $flags) = @_;
  my $namelen = length($name);
  my $len = 33 + $namelen + ($namelen % 2 == 0 ? 1 : 0);
  my $r = pack('C', $len) . "\0" . both32($extent) . both32($size) . date7() . pack('C', $flags) . "\0\0" . both16(1) . pack('C', $namelen) . $name;
  $r .= "\0" if $namelen % 2 == 0;
  return $r;
}
my $pvd = '';
$pvd .= pack('C', 1) . "CD001" . pack('C', 1) . "\0";
$pvd .= " " x 32; # system id
$pvd .= sprintf("%-32s", "CIDATA"); # volume id
$pvd .= "\0" x 8;
$pvd .= both32($volsectors);
$pvd .= "\0" x 32;
$pvd .= both16(1);
$pvd .= both16(1);
$pvd .= both16(2048);
$pvd .= both32(10);
$pvd .= le32(18) . le32(0) . be32(19) . be32(0);
$pvd .= dirrec("\0", 20, 2048, 0x02);
$pvd .= " " x 128; # volume set
$pvd .= " " x 128; # publisher
$pvd .= " " x 128; # preparer
$pvd .= " " x 128; # application
$pvd .= " " x 37 . " " x 37 . " " x 37 . " " x 37;
$pvd .= date17() . date17() . ("0" x 16) . ("0" x 16) . ("0" x 16);
$pvd .= pack('C', 1) . "\0";
$pvd .= "\0" x (2048 - length($pvd));
die "pvd len ".length($pvd) unless length($pvd) == 2048;
my $term = pack('C', 255) . "CD001" . pack('C', 1) . ("\0" x (2048 - 7));
my $lpath = pad2048(pack('C', 1) . pack('C', 0) . le32(20) . le16(1) . pack('C', 0) . pack('C', 0));
my $mpath = pad2048(pack('C', 1) . pack('C', 0) . be32(20) . be16(1) . pack('C', 0) . pack('C', 0));
my $root = dirrec("\0", 20, 2048, 0x02) . dirrec("\1", 20, 2048, 0x02);
for my $e (@order) { my ($f, $l, $sz) = @$e; my $nm = uc($f) . ";1"; $root .= dirrec($nm, $l, $sz, 0); }
die "root too big" if length($root) > 2048;
$root = pad2048($root);
open my $o, '>:raw', $out or die $!;
print $o "\0" x (16 * 2048);
print $o $pvd, $term, $lpath, $mpath, $root;
for my $e (@order) { my ($f) = @$e; my $d = $data{$f}; print $o $d; my $pad = (2048 - (length($d) % 2048)) % 2048; print $o "\0" x $pad if $pad; }
close $o;
print "wrote $out sectors=$volsectors\n";
