#!/usr/bin/env perl
# SPDX-License-Identifier: GPL-2.0-only
# Audit tracked source in the independent rrpk checkouts, without building
# or modifying them. Invoke: perl scripts/audit-duplication.pl
use strict;
use warnings;
use Digest::SHA qw(sha256_hex);
use FindBin qw($Bin);
use File::Spec;
use Getopt::Long qw(GetOptions);

my $root = File::Spec->rel2abs("$Bin/..");
my $strict = 0;
GetOptions('root=s' => \$root, 'strict' => \$strict)
    or die "Usage: $0 [--root RRPK] [--strict]\n";
$root = File::Spec->rel2abs($root);
open my $manifest, '<', "$root/.modules" or die "Cannot read .modules: $!\n";
my @repos;
while (<$manifest>) {
    if (/^(?:BUILD|OPTIONAL_BUILD)="([^"]+)"/) {
        push @repos, split /\s+/, $1;
    }
}
close $manifest;
die "No source packages in .modules\n" unless @repos;

my (%groups, %count, %source_paths);
my @missing;
for my $repo (@repos) {
    die "Invalid module name: $repo\n" unless $repo =~ /\A[a-zA-Z0-9_.+-]+\z/ && $repo ne '..';
    my $dir = "$root/src/$repo";
    if (!-e "$dir/.git") {
        push @missing, $repo;
        next;
    }
    open my $git, '-|', 'git', '-C', $dir, 'ls-files', '-z'
        or die "Cannot run git in $dir: $!\n";
    {
        local $/ = "\0";
        while (my $path = <$git>) {
            chomp $path;
            next unless $path =~ /\.(?:c|h|inc)\z/;
            my $full = "$dir/$path";
            next unless -f $full && !-l $full;
            open my $fh, '<:raw', $full or die "$full: $!\n";
            my $hash = Digest::SHA->new(256)->addfile($fh)->hexdigest;
            close $fh;
            my $record = { repo => $repo, path => $path, bytes => -s $full };
            push @{$groups{$hash}}, $record;
            push @{$source_paths{$path}}, $record;
            $count{$repo}++;
        }
    }
    close $git or die "git ls-files failed for $repo\n";
}

my ($duplicates, $bytes) = (0, 0);
print "Exact cross-repository C/header duplicates (working-tree contents):\n";
for my $hash (sort keys %groups) {
    my @files = sort { $a->{repo} cmp $b->{repo} || $a->{path} cmp $b->{path} } @{$groups{$hash}};
    my %owners = map { $_->{repo} => 1 } @files;
    next unless keys(%owners) > 1;
    $duplicates++;
    $bytes += (@files - 1) * $files[0]{bytes};
    printf "\n%s (%d bytes each)\n", $hash, $files[0]{bytes};
    printf "  %s/%s\n", $_->{repo}, $_->{path} for @files;
}

print "\nSame-path files with divergent contents (review before extraction):\n";
for my $path (sort keys %source_paths) {
    my @files = @{$source_paths{$path}};
    next unless @files > 1;
    my %hashes;
    for my $f (@files) {
        open my $fh, '<:raw', "$root/src/$f->{repo}/$path" or die "$path: $!\n";
        my $hash = Digest::SHA->new(256)->addfile($fh)->hexdigest;
        close $fh;
        push @{$hashes{$hash}}, $f->{repo};
    }
    next unless keys(%hashes) > 1;
    print "  $path\n";
    for my $hash (sort keys %hashes) {
        print "    $hash  ", join(', ', sort @{$hashes{$hash}}), "\n";
    }
}
print "\nTracked files scanned:\n";
printf "  %-28s %d\n", $_, $count{$_} for sort keys %count;
print "\nExact duplicate groups: $duplicates; redundant source bytes: $bytes\n";
print "These are source-size measurements, not linked binary or build-time savings.\n";
if (@missing) {
    print "Missing checkouts (audit incomplete): ", join(', ', @missing), "\n";
}
exit($strict && ($duplicates || @missing) ? 1 : 0);
