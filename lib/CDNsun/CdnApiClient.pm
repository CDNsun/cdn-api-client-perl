package CDNsun::CdnApiClient;

use v5.40.5;
use builtin qw(created_as_number created_as_string);
no warnings 'experimental::builtin';
use Encode ();
use JSON::PP ();
use Net::Curl::Easy 0.60 qw(:constants);

our $VERSION = '2.0.0';

my $json = JSON::PP->new->allow_nonref;

my sub utf8_bytes ($text) {
    return Encode::encode('UTF-8', $text, Encode::FB_CROAK);
}

sub new ($class, $username, $password) {
    die "invalid CDNsun API credentials\n"
        unless created_as_string($username) && length($username) && $username !~ /[:\0]/
            && created_as_string($password) && length($password) && $password !~ /\0/;

    my $curl = Net::Curl::Easy->new;
    $curl->setopt(CURLOPT_USERPWD, utf8_bytes("$username:$password"));
    $curl->setopt(CURLOPT_HTTPHEADER, ['Accept: application/json', 'Content-Type: application/json']);
    $curl->setopt(CURLOPT_TIMEOUT, 30);
    $curl->setopt(CURLOPT_SSL_VERIFYPEER, 1);
    $curl->setopt(CURLOPT_SSL_VERIFYHOST, 2);
    $curl->setopt(CURLOPT_FOLLOWLOCATION, 0);
    return bless { curl => $curl }, $class;
}

my sub query ($curl, $data) {
    die "invalid CDNsun query parameters\n" unless ref($data) eq 'HASH';
    my @pairs;
    for my $key (sort keys %$data) {
        my $value = $data->{$key};
        my $array = ref($value) eq 'ARRAY';
        my $name = $curl->escape(utf8_bytes($array ? $key . '[]' : $key));
        for my $item ($array ? @$value : ($value)) {
            my $text = JSON::PP::is_bool($item) ? ($item ? 'true' : 'false') : $item;
            die "invalid CDNsun query parameters\n" if !defined($text) || ref($text);
            push @pairs, $name . '=' . $curl->escape(utf8_bytes($text));
        }
    }
    return @pairs ? '?' . join('&', @pairs) : '';
}

my sub request ($self, $method, $path, $data) {
    die "invalid CDNsun API resource\n"
        unless created_as_string($path) && $path !~ /[:\\#?%\s\p{Cc}]/
            && $path !~ m{(?:\A|/)\.{0,2}(?:/|\z)};

    my $curl = $self->{curl};
    my $url = 'https://cdnsun.com/api/' . utf8_bytes($path);
    if ($method eq 'GET' || !defined($data)) {
        $url .= query($curl, $data) if defined $data;
        # Reset the previous upload without changing the verb sent on the wire.
        $curl->setopt(CURLOPT_HTTPGET, 1);
    } else {
        my $body = eval {
            my $text = $json->encode($data);
            # JSON::PP can emit non-finite numbers as bare tokens.
            $json->decode($text) if $text =~ /Inf|NaN/;
            utf8_bytes($text);
        };
        die "invalid CDNsun request data\n" if $@;
        $curl->setopt(CURLOPT_COPYPOSTFIELDS, $body);
    }

    my $response = '';
    $curl->setopt(CURLOPT_CUSTOMREQUEST, $method);
    $curl->setopt(CURLOPT_URL, $url);
    $curl->setopt(CURLOPT_WRITEDATA, \$response);
    $curl->perform;

    my $status = $curl->getinfo(CURLINFO_RESPONSE_CODE);
    return undef if $status == 204;
    my $body = eval { $json->decode(Encode::decode('UTF-8', $response, Encode::FB_CROAK)) };
    my $http_error = $status < 200 || $status >= 300;
    die "invalid JSON in CDNsun response\n" if $@ && !$http_error;

    my $fields = ref($body) eq 'HASH' ? $body : {};
    my $code = $fields->{response_code};
    if ($http_error || ($fields->{status} // '') eq 'error' || (created_as_number($code) && $code >= 400)) {
        my $message = $fields->{message};
        die bless {
            message => created_as_string($message) ? $message : 'CDNsun API error',
            status  => $status,
            body    => $body,
        }, 'CDNsun::ApiError';
    }
    return $body;
}

sub get    ($self, $path, $data = undef) { return request($self, 'GET',    $path, $data) }
sub post   ($self, $path, $data = undef) { return request($self, 'POST',   $path, $data) }
sub put    ($self, $path, $data = undef) { return request($self, 'PUT',    $path, $data) }
sub delete ($self, $path, $data = undef) { return request($self, 'DELETE', $path, $data) }

package CDNsun::ApiError;

use overload '""' => sub { $_[0]->{message} }, bool => sub { 1 }, fallback => 1;

1;
