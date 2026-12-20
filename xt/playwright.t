use strict;
use warnings;

use RT::Test
    tests      => undef,
    playwright => 1,
    testing    => 'RT::Extension::PlayAttachmentMedia';

use MIME::Entity;

# RT keeps quotes and angle brackets in filenames; the players must not
# parse them as HTML.
my $evil_audio = q{evil"><img class="injected" src="x">.mp3};
my $evil_video = q{evil"><img class="injected" src="x">.mp4};

my $mime = MIME::Entity->build(
    Type    => 'multipart/mixed',
    From    => 'root@localhost',
    Subject => 'Media attachments',
);
$mime->attach( Type => 'text/plain', Data => 'Some media' );
$mime->attach(
    Type     => 'video/mp4',
    Filename => 'clip.mp4',
    Data     => 'fake video',
    Encoding => 'base64',
);
$mime->attach(
    Type     => 'audio/mpeg',
    Filename => 'song.mp3',
    Data     => 'fake audio',
    Encoding => 'base64',
);
$mime->attach(
    Type     => 'application/ogg',
    Filename => 'vorbis.ogg',
    Data     => 'fake ogg audio',
    Encoding => 'base64',
);
$mime->attach(
    Type     => 'audio/mpeg',
    Filename => $evil_audio,
    Data     => 'fake audio',
    Encoding => 'base64',
);
$mime->attach(
    Type     => 'video/mp4',
    Filename => $evil_video,
    Data     => 'fake video',
    Encoding => 'base64',
);
$mime->attach(
    Type     => 'text/plain',
    Filename => 'notes.txt',
    Data     => 'not media',
);

my $ticket = RT::Test->create_ticket(
    Queue   => 'General',
    Subject => 'Media attachments',
    MIMEObj => $mime,
);
ok( $ticket->id, 'Created ticket with media attachments' );

my ( $url, $p ) = RT::Test->started_ok;
$p->login();
$p->get_ok( '/Ticket/Display.html?id=' . $ticket->id );

my $widget = q{//div[contains(@class, 'ticket-info-attachments')]};
$p->find_element(qq{$widget//a[contains(\@class, 'playAttachmentMedia')]/*[local-name() = 'svg']});
$p->find_element(qq{$widget//audio});
$p->find_element(q{//div[contains(@class, 'downloadattachment')]/a[contains(@class, 'playAttachmentMedia')]});

my $dom = $p->dom;

my %rows = map { $_->attr('data-name') => $_ }
    $dom->find('div.ticket-info-attachments div.attachment-list tr[data-id]')->each;
is_deeply(
    [ sort keys %rows ],
    [ sort 'clip.mp4', 'notes.txt', 'song.mp3', 'vorbis.ogg', $evil_audio, $evil_video ],
    'Attachments widget lists every attachment'
);

{
    my $row  = $rows{'clip.mp4'};
    my $play = $row->find('a.playAttachmentMedia');
    is( $play->size, 1, 'Video row has one Play link' );
    ok( $play->first->ancestors('td')->first->at('a[href*="AlwaysDownloadAttachments=1"]'),
        'Play link is in the download column' );
    like( $play->first->attr('data-modal-href'), qr{/Ticket/Attachment/\d+/\d+/clip\.mp4$}, 'Play link points at the video' );
    is( $play->first->attr('data-modal-type'), 'video/mp4', 'Play link has the video type' );
    ok( $play->first->at('svg'), 'Play link shows the play icon' );
    is( $row->find('audio')->size, 0, 'Video row has no audio player' );
}

{
    my $row   = $rows{'song.mp3'};
    my $audio = $row->find('audio');
    is( $audio->size, 1, 'Audio row has one audio player' );
    like( $audio->first->at('source')->attr('src'), qr{/Ticket/Attachment/\d+/\d+/song\.mp3$}, 'Audio player points at the file' );
    is( $row->find('a.playAttachmentMedia')->size, 0, 'Audio row has no Play link' );
}

{
    # Firefox rejects video/ogg and skips the source, so .ogg must play as audio.
    my $row   = $rows{'vorbis.ogg'};
    my $audio = $row->find('audio');
    is( $audio->size, 1, 'Ogg row has one audio player' );
    is( $audio->first->at('source')->attr('type'), 'audio/ogg', 'Ogg audio player has the audio/ogg type' );
    is( $row->find('a.playAttachmentMedia')->size, 0, 'Ogg row has no Play link' );
}

{
    my $row = $rows{'notes.txt'};
    is( $row->find('a.playAttachmentMedia, audio')->size, 0, 'Non-media row has no player' );
}

{
    my $row   = $rows{$evil_audio};
    my $audio = $row->find('audio');
    is( $audio->size, 1, 'Audio row with HTML in its filename has one audio player' );
    like( $audio->first->at('source')->attr('src'), qr{/Ticket/Attachment/\d+/\d+/\Q$evil_audio\E$},
        'Audio player keeps the filename in its source' );
}

{
    my $row  = $rows{$evil_video};
    my $play = $row->find('a.playAttachmentMedia');
    is( $play->size, 1, 'Video row with HTML in its filename has one Play link' );
    like( $play->first->attr('data-modal-href'), qr{/Ticket/Attachment/\d+/\d+/\Q$evil_video\E$},
        'Play link keeps the filename in its href' );
    is( $play->first->attr('data-modal-title'), $evil_video, 'Play link keeps the filename in its title' );
}

is( $dom->find('img.injected')->size, 0, 'No filename was parsed as HTML' );

is( $dom->find('div.downloadattachment a.playAttachmentMedia')->size, 2, 'History has a Play link for each video' );
is( $dom->find('div.downloadattachment audio')->size, 3, 'History has an audio player for each audio file' );

done_testing;
