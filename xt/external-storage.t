use strict;
use warnings;

use RT::Test::ExternalStorage
    tests      => undef,
    playwright => 1,
    testing    => 'RT::Extension::PlayAttachmentMedia',
    config     => "Set( \$ExternalStorageDirectLink, 1 );\n";

use Digest::SHA;
use MIME::Entity;

# Disk storage offers no direct links. Give it one shaped like AmazonS3's,
# which names the object by its digest and carries no filename. Nothing
# listens on port 1, so the browser fails fast if it tries to load one.
{
    no warnings 'redefine';
    *RT::ExternalStorage::Disk::DownloadURLFor = sub {
        my ( $self, $object ) = @_;
        return 'http://127.0.0.1:1/' . $object->__Value('Content');
    };
}

my $mime = MIME::Entity->build(
    Type    => 'multipart/mixed',
    From    => 'root@localhost',
    Subject => 'Stored media',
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

my $ticket = RT::Test->create_ticket(
    Queue   => 'General',
    Subject => 'Stored media',
    MIMEObj => $mime,
);
ok( $ticket->id, 'Created ticket with media attachments' );

# Move the media to external storage the way rt-externalize-attachments does.
my $attachments = $ticket->Transactions->First->Attachments;
$attachments->Limit( FIELD => 'Filename', OPERATOR => 'IN', VALUE => [ 'clip.mp4', 'song.mp3' ] );
for my $attachment ( @{ $attachments->ItemsArrayRef } ) {
    my $name = $attachment->Filename;
    my ( $ok, $msg ) = $attachment->ShouldStoreExternally;
    ok( $ok, "$name may be stored externally" ) or diag $msg;

    my $content = $attachment->_DecodeLOB( 'application/octet-stream', $attachment->ContentEncoding,
        $attachment->_Value( 'Content', decode_utf8 => 0 ) );
    my $key;
    ( $key, $msg ) = RT->System->ExternalStorage->Store( Digest::SHA::sha256_hex($content), $content, $attachment );
    ok( $key, "Stored $name externally" ) or diag $msg;

    ( $ok, $msg ) = $attachment->__Set( Field => 'Content', Value => $key );
    ok( $ok, "Set $name content to its key" ) or diag $msg;
    ( $ok, $msg ) = $attachment->__Set( Field => 'ContentEncoding', Value => 'external' );
    ok( $ok, "Marked $name as external" ) or diag $msg;
}

my ( $url, $p ) = RT::Test->started_ok;
$p->login();
$p->get_ok( '/Ticket/Display.html?id=' . $ticket->id );

# The players are added by scripts that run as the widget and history are
# inserted, so waiting for RT's own markup is enough.
$p->find_element(q{//div[contains(@class, 'ticket-info-attachments')]//tr[@data-id]});
$p->find_element(q{//div[contains(@class, 'downloadattachment')]});

my $dom = $p->dom;

my %rows = map { $_->attr('data-name') => $_ }
    $dom->find('div.ticket-info-attachments div.attachment-list tr[data-id]')->each;

my $direct_link = qr{^http://127\.0\.0\.1:1/[0-9a-f]{64}$};

{
    my $row  = $rows{'clip.mp4'};
    my $link = $row->at('div.value a')->attr('href');
    like( $link, $direct_link, 'Widget links the video to external storage' );

    my $play = $row->find('a.playAttachmentMedia');
    is( $play->size, 1, 'Video row has one Play link' );
  SKIP: {
        skip 'no Play link', 3 unless $play->size;
        is( $play->first->attr('data-modal-href'), $link, 'Play link uses the external link' );
        is( $play->first->attr('data-modal-type'), 'video/mp4', 'Play link takes its type from the filename' );
        is( $play->first->attr('data-modal-title'), 'clip.mp4', 'Play link is titled with the filename' );
    }
}

{
    my $row  = $rows{'song.mp3'};
    my $link = $row->at('div.value a')->attr('href');
    like( $link, $direct_link, 'Widget links the audio to external storage' );

    my $audio = $row->find('audio');
    is( $audio->size, 1, 'Audio row has one audio player' );
  SKIP: {
        skip 'no audio player', 1 unless $audio->size;
        is( $audio->first->at('source')->attr('src'), $link, 'Audio player uses the external link' );
    }
}

{
    my $play = $dom->find('div.downloadattachment a.playAttachmentMedia');
    is( $play->size, 1, 'History has a Play link for the video' );
  SKIP: {
        skip 'no Play link in history', 1 unless $play->size;
        like( $play->first->attr('data-modal-href'), $direct_link, 'History Play link uses the external link' );
    }

    my $audio = $dom->find('div.downloadattachment audio');
    is( $audio->size, 1, 'History has an audio player for the audio' );
  SKIP: {
        skip 'no audio player in history', 1 unless $audio->size;
        like( $audio->first->at('source')->attr('src'), $direct_link, 'History audio player uses the external link' );
    }
}

is( $dom->find('span.play-attachment-media')->size, 0, 'History markers were all replaced' );

done_testing;
