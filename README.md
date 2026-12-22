# CDNsun CDN API client for Perl

A Perl client for the CDNsun CDN API.

## Requirements

Perl 5.40.5 or later with `JSON::PP`, `Net::Curl` 0.60 or later and libcurl 7.88.1 or later with HTTPS support.

## Installation

Copy `lib/CDNsun/CdnApiClient.pm` into your application's `lib/CDNsun/` directory.

## Authentication

Set `CDNSUN_USERNAME` and `CDNSUN_PASSWORD` to your [CDN API credentials](https://cdnsun.com/knowledgebase/api/creating-and-accessing-a-cdn-api), not your dashboard login.

## Usage

Call `get`, `post`, `put` or `delete` with a relative path and optional data. Each call returns the complete decoded JSON response.

### Get CDN service reports

```perl
use v5.40.5;
use FindBin;
use lib "$FindBin::Bin/lib";
use CDNsun::CdnApiClient;
use JSON::PP qw(encode_json);

my $client = CDNsun::CdnApiClient->new($ENV{CDNSUN_USERNAME}, $ENV{CDNSUN_PASSWORD});
my $report = $client->get('cdns/123/reports', { type => 'GB', period => '24h' });
say encode_json($report);
```

Replace `123` with your CDN service ID.

### Purge CDN service content

Use the same client to remove files from the CDN cache:

```perl
my $response = $client->post('cdns/123/purge', {
    purge_paths => ['/images/image1.jpg', '/images/image2.jpg']
});
```

## Error handling

The client throws an exception if the request fails. API errors include the error message, HTTP status code and decoded JSON response body, if available.

```perl
try {
    my $cdn = $client->get('cdns/123');
    say encode_json($cdn);
} catch ($error) {
    if ($error isa CDNsun::ApiError) {
        warn "HTTP $error->{status}: $error->{message}\n";
    } else {
        warn "$error\n";
    }
}
```

## API documentation

[CDNsun CDN API documentation](https://cdnsun.com/knowledgebase/api/documentation)
