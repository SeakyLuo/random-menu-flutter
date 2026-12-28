import 'dart:convert';
import 'dart:io';

Future<({String province, String city, String county})?>
lookupIpRegion() async {
  final uri = Uri.https('api.sjreet.com', '/service/geoLocation/ip/get');
  final client = HttpClient();
  Future<String> request() async {
    final post = await client.postUrl(uri);
    post.headers.contentType = ContentType.json;
    post.write('{}');
    final response = await post.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('IP 定位 HTTP ${response.statusCode}', uri: uri);
    }
    return utf8.decoder.bind(response).join();
  }

  try {
    final body = await request().timeout(const Duration(milliseconds: 1500));
    final result = jsonDecode(body) as Map<String, dynamic>;
    if (result['code'] != 200) {
      throw HttpException('IP 定位业务码 ${result['code']}', uri: uri);
    }
    final data = result['data'] as Map<String, dynamic>?;
    if (data == null) return null;
    return (
      province: data['province'] as String,
      city: data['city'] as String? ?? '',
      county: data['district'] as String? ?? '',
    );
  } finally {
    client.close(force: true);
  }
}
