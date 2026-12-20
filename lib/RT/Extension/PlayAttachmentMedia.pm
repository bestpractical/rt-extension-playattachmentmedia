use strict;
use warnings;

package RT::Extension::PlayAttachmentMedia;

our $VERSION = '1.01';

RT->AddJavaScript('rt-extension-playattachmentmedia.js');
RT->AddStyleSheets('rt-extension-playattachmentmedia.css');

=head1 NAME

RT-Extension-PlayAttachmentMedia - Allow playback of audio/video ticket attachments

=head1 DESCRIPTION

This extension allows RT to play audio or video ticket attachments directly in
the browser without having to download them.

Players appear in the ticket's Attachments widget and history. The
Attachments widget plays only the newest version of each file; to play an
older version listed under "Show Older", find it in the ticket history.

The following media format file extensions are allowed by default:

=over

=item flac: 'audio/flac'

=item mp3 : 'audio/mpeg'

=item mp4 : 'video/mp4'

=item ogg : 'audio/ogg'

=item oga : 'audio/ogg'

=item ogv : 'video/ogg'

=item ogx : 'application/ogg'

=item spx : 'audio/ogg'

=item opus: 'audio/ogg'

=item wav : 'audio/wav'

=item wave: 'audio/wav'

=item webm: 'video/webm'

=back

Files ending in .ogg play in the audio player. An .ogg file that holds
video plays only its audio; rename it to .ogv to watch it.

If you want to allow only some of these formats see the
C<$PlayAttachmentMediaAllowed> config option below.

=head1 RT VERSION

Works with RT 6.0.4 and later.

For RT 6.0.0 through 6.0.3, use version 1.00.

=head1 INSTALLATION

=over

=item C<perl Makefile.PL>

=item C<make>

=item C<make install>

May need root permissions

=item Edit your F</opt/rt6/etc/RT_SiteConfig.pm>

Add this line:

    Plugin('RT::Extension::PlayAttachmentMedia');

=item Clear your mason cache

    rm -rf /opt/rt6/var/mason_data/obj

=item Restart your webserver

=back

=head1 CONFIGURATION

=head2 C<@PlayAttachmentMediaAllowed>

Control what media formats are allowed:

    Set( @PlayAttachmentMediaAllowed, ( qw( mp3 mp4 ) ) );

include only the file extensions for formats you want to allow.

=head1 TESTING

The tests use RT's test libraries, so point C<prove> at the F<lib>
directory of an RT install. Run them from the extension's top directory:

    prove -l -I/opt/rt6/lib xt/

The tests drive a browser with Playwright. Without the Playwright Perl
module and Node.js they are skipped.

=head1 AUTHOR

Best Practical Solutions, LLC E<lt>modules@bestpractical.comE<gt>

=head1 LICENSE AND COPYRIGHT

This software is Copyright (c) 2025 by BPS

This is free software, licensed under:

  The GNU General Public License, Version 2, June 1991

=cut

1;
